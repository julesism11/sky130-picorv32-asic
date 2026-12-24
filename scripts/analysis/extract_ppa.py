#!/usr/bin/env python3
"""Extract PicoRV32 SKY130HD clock-sweep reports into one CSV.

Usage:
    python3 extract_ppa.py artifacts/ -o synthesis_results.csv
    python3 extract_ppa.py sky130hd-picorv32-*.zip -o synthesis_results.csv

Accepts ZIP artifacts, extracted artifact directories, or directories containing
multiple artifacts. Uses only Python's standard library. Does not extract ZIP
files. Reports are required; failed validation stops CSV generation.
"""
import argparse
import csv
import hashlib
import json
import math
import re
import sys
from collections import defaultdict
from pathlib import Path, PurePosixPath
from zipfile import ZipFile

NUM = r"[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?"
MARKER = "clock_period_ns.txt"
BASE = "sky130hd/picorv32/base"
REPORTS = f"reports/{BASE}"
LOGS = f"logs/{BASE}"
RESULTS = f"results/{BASE}"


def ignored(path):
    return any(part == "__MACOSX" or part.startswith("._")
               for part in PurePosixPath(str(path)).parts)


def match(pattern, text, label):
    found = re.search(pattern, text, flags=re.MULTILINE)
    if not found:
        raise ValueError(f"Could not parse {label}")
    return found


def same(a, b, label, tolerance=0.00001):
    if not math.isclose(a, b, rel_tol=0, abs_tol=tolerance):
        raise ValueError(f"{label} mismatch: {a} versus {b}")


def parse_run(read_bytes, source):
    def read(name):
        return read_bytes(name).decode("utf-8")

    def report(name):
        return read(f"{REPORTS}/post_synth_{name}.rpt")

    period = float(read(MARKER).strip())
    if not math.isfinite(period) or period <= 0:
        raise ValueError(f"Invalid clock period: {period}")

    # Confirm the period in the input, Yosys-stage and exported SDCs.
    for sdc_path in (
        "picorv32.sdc",
        f"{RESULTS}/1_2_yosys.sdc",
        f"{RESULTS}/1_synth.sdc",
    ):
        sdc_period = float(match(
            rf"^\s*create_clock\s+[^\n]*?-name\s+\{{?CLK\}}?\s+"
            rf"[^\n]*?-period\s+({NUM})(?=\s|$)",
            read(sdc_path), sdc_path
        ).group(1))
        same(period, sdc_period, sdc_path, tolerance=0.0001)

    actual = float(match(
        rf"^\s*CLK\s+({NUM})\s+", report("clock"), "reported clock period"
    ).group(1))
    # The clock report prints two decimal places.
    same(period, actual, "STA clock period", tolerance=0.00501)

    timing = report("summary")

    def timing_value(label):
        return float(match(
            rf"^\s*{label}\s+({NUM})\s*$", timing, label
        ).group(1))

    setup_ws = timing_value("worst slack max")
    setup_tns = timing_value("tns max")
    hold_ws = timing_value("worst slack min")
    hold_tns = timing_value("tns min")

    # Detailed cell report has more precision than report_design_area.
    cell_total = match(
        rf"^\s*TOTAL\s+(\d+)\s+({NUM})\s*$",
        report("cell_area"), "cell count and total area"
    )
    cell_count = int(cell_total.group(1))
    area = float(cell_total.group(2))
    rounded_area = float(match(
        rf"Design area\s+({NUM})\s+um\^2",
        report("area"), "design area"
    ).group(1))
    same(area, rounded_area, "area report", tolerance=1.0)

    metrics = json.loads(read(f"{LOGS}/1_synth.json"))
    same(cell_count, int(metrics["synth__design__instance__count"]),
         "ORFS instance count", tolerance=0)
    same(area, float(metrics["synth__design__instance__area"]),
         "ORFS instance area", tolerance=1.0)
    net_count = int(metrics["synth__design__nets"])

    # report_power Total row is in Watts. Convert all four to mW.
    power = report("power")
    if "Power (Watts)" not in power:
        raise ValueError("Unexpected power unit; expected Watts")
    power_total = match(
        rf"^\s*Total\s+({NUM})\s+({NUM})\s+({NUM})\s+({NUM})(?=\s|$)",
        power, "power Total row"
    )
    internal, switching, leakage, total = [
        float(f'{float(value) * 1000.0:.12g}') for value in power_total.groups()
    ]
    power_warning = "STA-2402" in power or "did not converge" in power.lower()

    yosys_log = read(f"{LOGS}/1_2_yosys.log")
    abc_script = re.search(r"Using ABC\s+(\S+)\s+script\.", yosys_log)
    abc_command = re.search(r"^\s*abc\s+[^\n]+", yosys_log, flags=re.MULTILINE)
    abc_target = None
    if abc_command:
        abc_target = re.search(
            rf"(?:^|\s)-D\s+({NUM})(?=\s|$)", abc_command.group(0)
        )

    netlist_hash = hashlib.sha256(
        read_bytes(f"{RESULTS}/1_2_yosys.v")
    ).hexdigest()

    env = read("environment.log")
    yosys_version = match(r"^Yosys\s+([^\n]+)", env, "Yosys version").group(1).strip()
    openroad_version = match(
        r"^OpenROAD\s+([^\n]+)", read(f"{LOGS}/1_synth.log"), "OpenROAD version"
    ).group(1).strip()
    image = json.loads(read("docker_image.json"))[0]

    # All metrics use explicit units; blank ABC target means not observed.
    return {
        "source": source,
        "clock_period_ns": period,
        "reported_clock_period_ns": actual,
        "frequency_mhz": round(1000.0 / period, 6),
        "setup_worst_slack_ns": setup_ws,
        "setup_tns_ns": setup_tns,
        "hold_worst_slack_ns": hold_ws,
        "hold_tns_ns": hold_tns,
        "cell_area_um2": area,
        "cell_count": cell_count,
        "net_count": net_count,
        "internal_power_mw": internal,
        "switching_power_mw": switching,
        "leakage_power_mw": leakage,
        "total_power_mw": total,
        "power_nonconvergence_warning": power_warning,
        "abc_strategy": abc_script.group(1) if abc_script else "",
        "abc_delay_target_ps": float(abc_target.group(1)) if abc_target else "",
        "netlist_sha256": netlist_hash,
        "design_commit": read("design_commit.txt").strip(),
        "docker_image_id": image["Id"],
        "yosys_version": yosys_version,
        "openroad_version": openroad_version,
    }


def parse_zip(path):
    rows = []
    with ZipFile(path) as z:
        markers = [
            n for n in z.namelist()
            if PurePosixPath(n).name == MARKER and not ignored(n)
        ]
        if not markers:
            raise ValueError(f"No {MARKER} in {path}")
        for marker in markers:
            prefix = marker[:-len(MARKER)]
            source = f"{path.name}::{prefix or '/'}"
            try:
                rows.append(parse_run(lambda n: z.read(prefix + n), source))
            except (ValueError, KeyError, OSError, UnicodeError) as exc:
                raise ValueError(f"{source}: {exc}") from exc
    return rows


def parse_dir(path):
    try:
        return parse_run(lambda n: (path / n).read_bytes(), path.name)
    except (ValueError, KeyError, OSError, UnicodeError) as exc:
        raise ValueError(f"{path}: {exc}") from exc


def collect_inputs(inputs):
    # A direct artifact directory needs no recursive search.
    artifacts = set()
    for path in inputs:
        if path.is_file() and path.suffix.lower() == ".zip":
            artifacts.add(path.resolve())
        elif path.is_dir():
            if (path / MARKER).is_file():
                artifacts.add(path.resolve())
            else:
                artifacts.update(
                    p.parent.resolve() for p in path.rglob(MARKER)
                    if p.is_file() and not ignored(p.relative_to(path))
                )
                artifacts.update(
                    p.resolve() for p in path.rglob("*.zip")
                    if p.is_file() and not ignored(p.relative_to(path))
                )
        else:
            raise ValueError(f"Not a ZIP file or directory: {path}")
    if not artifacts:
        raise ValueError("No clock-sweep artifacts found")
    return sorted(artifacts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("inputs", nargs="+", type=Path)
    parser.add_argument("-o", "--output", type=Path,
                        default=Path("synthesis_results.csv"))
    args = parser.parse_args()

    try:
        rows = []
        for artifact in collect_inputs(args.inputs):
            rows.extend(parse_zip(artifact) if artifact.is_file()
                        else [parse_dir(artifact)])
        rows.sort(key=lambda row: (-row["clock_period_ns"], row["source"]))

        # Validate every input before writing the CSV.
        args.output.parent.mkdir(parents=True, exist_ok=True)
        with args.output.open("w", newline="", encoding="utf-8") as f:
            writer = csv.DictWriter(f, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)

        print(f"Saved {len(rows)} run(s) to {args.output}")
        print("Period(ns)  Setup WS(ns)   Area(um2)   Cells  Power(mW)")
        for row in rows:
            print(f'{row["clock_period_ns"]:10.2f}'
                  f'{row["setup_worst_slack_ns"]:14.3f}'
                  f'{row["cell_area_um2"]:12.3f}'
                  f'{row["cell_count"]:8d}'
                  f'{row["total_power_mw"]:11.6g}')
            if row["power_nonconvergence_warning"]:
                print("  WARNING: Power activity did not converge.")
            if row["abc_delay_target_ps"] == "":
                print("  NOTE: No explicit ABC -D target found in log.")

        groups = defaultdict(list)
        for row in rows:
            groups[row["netlist_sha256"]].append(row["clock_period_ns"])
        print(f"Unique mapped netlists: {len(groups)} of {len(rows)} runs")
        for periods in groups.values():
            if len(periods) > 1:
                print(f"  Identical netlist bytes at periods: {periods}")

        for key in ("design_commit", "docker_image_id"):
            if len({row[key] for row in rows}) > 1:
                print(f"  WARNING: Mixed {key}; compare runs cautiously.")

    except (ValueError, KeyError, OSError, UnicodeError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
