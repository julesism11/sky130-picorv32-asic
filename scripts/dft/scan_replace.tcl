
# =====================================================
# Project : ASIC_Development
# Design  : PicoRV32
# Stage   : DFT Scan Replacement
# =====================================================

set result_dir /output/results/sky130hd/picorv32/base
set report_dir /output/reports/sky130hd/picorv32/base
set platform_dir /OpenROAD-flow-scripts/flow/platforms/sky130hd

file mkdir $report_dir

# 1. Read library and optimized synthesis database
read_liberty $platform_dir/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

read_db $result_dir/1_repair_design.odb

read_sdc /project/constraints/picorv32.sdc

# 2. Check DFT capabilities
foreach cmd {
    set_dft_config
    report_dft_config
    scan_replace
    report_dft_plan
    execute_dft_plan
} {
    if {[llength [info commands $cmd]] == 0} {
        error "DFT command unavailable: $cmd"
    }
    puts "$cmd : AVAILABLE"
}

# 3. Cell distribution reporting procedure
proc report_cell_count {filename} {
    set block [ord::get_db_block]
    array set counts {}

    foreach inst [$block getInsts] {
        set master [$inst getMaster]
        set name [$master getName]
        incr counts($name)
    }

    set fp [open $filename w]

    foreach name [lsort [array names counts]] {
        puts $fp [format "%-45s %8d" \
            $name $counts($name)]
    }

    close $fp
}

# 4. Before DFT insertion
puts "===== BEFORE SCAN REPLACEMENT ====="

report_design_area

report_cell_count \
    $report_dir/pre_dft_cell_count.rpt

# 5. Configure DFT
set_dft_config \
    -max_length 400 \
    -clock_mixing no_mix \
    -scan_enable_name_pattern scan_enable \
    -scan_in_name_pattern {scan_in_{}} \
    -scan_out_name_pattern {scan_out_{}}

report_dft_config

# 6. Replace functional flops
puts "===== RUNNING SCAN REPLACEMENT ====="

scan_replace

# 7. After DFT insertion
puts "===== AFTER SCAN REPLACEMENT ====="

report_design_area

report_cell_count \
    $report_dir/post_dft_cell_count.rpt

# 8. Save scan-replaced database
write_db $result_dir/1_scan_replace.odb

write_verilog $result_dir/1_scan_replace.v

puts "===== SCAN REPLACEMENT COMPLETED ====="

# 9. Scan chain planning
puts "===== SCAN CHAIN PLAN ====="

tee -file $report_dir/scan_chain_plan.rpt {
    report_dft_plan -verbose
}

# 10. Scan chain stitching
puts "===== RUNNING SCAN STITCHING ====="

execute_dft_plan

report_worst_slack -max -digits 3
report_tns -max -digits 3
report_design_area

report_worst_slack -max -digits 3 \
    > $report_dir/1_dft_stitched_summary.rpt

report_tns -max -digits 3 \
    >> $report_dir/1_dft_stitched_summary.rpt

report_worst_slack -min -digits 3 \
    >> $report_dir/1_dft_stitched_summary.rpt

report_tns -min -digits 3 \
    >> $report_dir/1_dft_stitched_summary.rpt

tee -file $report_dir/1_dft_stitched_area.rpt {
    report_design_area
    }

#11. Power Report
set_power_activity -input -activity 0.1 -duty 0.5

set_power_activity \
    -input_ports [get_ports resetn] \
    -activity 0.0 \
    -duty 1.0

report_power \
    > $report_dir/1_dft_stitched_power.rpt


report_checks \
    -path_delay max \
    -group_path_count 50 \
    -format full_clock_expanded \
    -fields {slew cap fanout net} \
    -digits 3 \
    > $report_dir/1_dft_stitched_setup.rpt

report_check_types \
    -max_slew \
    -max_capacitance \
    -max_fanout \
    -violators \
    > $report_dir/1_dft_stitched_drv.rpt

# 11. Save scan-inserted design
write_db $result_dir/1_dft_stitched.odb
write_verilog $result_dir/1_dft_stitched.v


puts "===== DFT INSERTION COMPLETED ====="

exit
