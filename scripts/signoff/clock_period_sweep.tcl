
# =====================================================
# Project : ASIC_Development
# Utility : Automatic clock period sweep
# Purpose : Determine maximum passing frequency
# =====================================================

proc clock_period_sweep {
    clock_name
    start_period
    step_period
    min_period
    report_dir
} {

    # Check arguments
    if {$start_period < $min_period ||
        $min_period <= 0 ||
        $step_period <= 0} {
        error "Invalid clock sweep parameters"
    }

    if {[llength [get_clocks $clock_name]] != 1} {
        error "Expected exactly one matching clock"
    }

    file mkdir $report_dir

    set rpt_file $report_dir/clock_period_sweep.rpt
    set csv_file $report_dir/clock_period_sweep.csv

    set rpt [open $rpt_file w]
    set csv [open $csv_file w]

    puts $csv "Iteration,Period_ns,Frequency_MHz,Slack_ns,Status"

    set header [format "%-8s %12s %15s %12s %8s" \
        "Iter" "Period(ns)" "Freq(MHz)" "Slack(ns)" "Status"]

    puts $rpt $header
    puts $rpt [string repeat "-" 65]

    puts $header
    puts [string repeat "-" 65]

    set last_pass_period -1
    set last_pass_slack 0.0
    set first_fail_period -1
    set first_fail_slack 0.0

    set iteration 0

    # Use integer picoseconds to avoid rounding drift
    set start_ps [expr {round($start_period * 1000)}]
    set step_ps  [expr {round($step_period * 1000)}]
    set min_ps   [expr {round($min_period * 1000)}]

    if {$step_ps < 1 || $min_ps < 1} {
        error "Minimum supported sweep resolution is 1 ps"
    }

    set period_ps $start_ps

    while {1} {

        incr iteration

        set period [expr {$period_ps / 1000.0}]
        set frequency [expr {1000.0 / $period}]
        set half_period [expr {$period / 2.0}]

        # Redefine primary clock
        create_clock \
            -name $clock_name \
            -period $period \
            -waveform [list 0.0 $half_period] \
            [get_ports $clock_name]

        # Reapply clock-dependent constraints
        set_clock_uncertainty -setup 0.200 \
            [get_clocks $clock_name]

        set_clock_uncertainty -hold 0.100 \
            [get_clocks $clock_name]

        set_clock_transition 0.100 \
            [get_clocks $clock_name]

        # Preserve original IO timing budgets
        set_input_delay -clock [get_clocks $clock_name] \
            -max 2.000 [get_ports {rst_n en}]

        set_input_delay -clock [get_clocks $clock_name] \
            -min 0.200 [get_ports {rst_n en}]

        set_output_delay -clock [get_clocks $clock_name] \
            -max 2.000 [all_outputs]

        set_output_delay -clock [get_clocks $clock_name] \
            -min -0.200 [all_outputs]

        # Retrieve worst setup paths
        set paths [find_timing_paths \
            -path_delay max \
            -group_path_count 1 \
            -endpoint_path_count 1 \
            -sort_by_slack]

        if {[llength $paths] == 0} {
            close $rpt
            close $csv
            error "No constrained timing paths found"
        }

        # Obtain worst setup slack
        set slack 1.0e30

        foreach path $paths {
            set path_slack [get_property $path slack]

            if {$path_slack < $slack} {
                set slack $path_slack
            }
        }

        # Determine pass/fail status
        if {$slack >= 0.0} {
            set status "PASS"
            set last_pass_period $period
            set last_pass_slack $slack
        } else {
            set status "FAIL"
            set first_fail_period $period
            set first_fail_slack $slack
        }

        # Print results
        set line [format "%-8d %12.3f %15.3f %12.6f %8s" \
            $iteration $period $frequency $slack $status]

        puts $line
        puts $rpt $line

        puts $csv [format "%d,%.3f,%.3f,%.6f,%s" \
            $iteration $period $frequency $slack $status]

        flush $rpt
        flush $csv

        # Stop at first timing violation
        if {$status eq "FAIL"} {
            break
        }

        # Stop at minimum allowed period
        if {$period_ps <= $min_ps} {
            break
        }

        # Reduce clock period
        set period_ps \
            [expr {max($min_ps, $period_ps - $step_ps)}]
    }

    # =================================================
    # Generate summary
    # =================================================

    puts $rpt ""
    puts $rpt "===== CLOCK SWEEP SUMMARY ====="

    if {$last_pass_period > 0} {

        set fmax [expr {1000.0 / $last_pass_period}]

        puts $rpt [format \
            "Last passing period : %.3f ns" \
            $last_pass_period]

        puts $rpt [format \
            "Last passing slack  : %.6f ns" \
            $last_pass_slack]

        puts $rpt [format \
            "Highest passing freq: %.3f MHz" $fmax]

        puts [format \
            "Highest passing frequency = %.3f MHz" $fmax]

    } else {
        puts $rpt "No passing clock period found."
    }

    if {$first_fail_period > 0} {

        puts $rpt [format \
            "First failing period: %.3f ns" \
            $first_fail_period]

        puts $rpt [format \
            "First failing slack : %.6f ns" \
            $first_fail_slack]

        # Save failing critical path
        report_checks \
            -path_delay max \
            -group_path_count 10 \
            -format full_clock_expanded \
            -fields {slew cap fanout net} \
            -digits 4 \
            > $report_dir/clock_sweep_fail_paths.rpt

    } else {
        puts $rpt "No failure within the tested range."
    }

    close $rpt
    close $csv

    puts "Clock period sweep completed."
}
