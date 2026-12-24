
# =====================================================
# Project : ASIC_Development
# Design  : picorv32
# Stage   : Post-synthesis STA
# =====================================================

set result_dir /output/results/sky130hd/picorv32/base
set report_dir /output/reports/sky130hd/picorv32/base
set platform_dir /OpenROAD-flow-scripts/flow/platforms/sky130hd

file mkdir $report_dir

# 1. Read timing library
read_liberty $platform_dir/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

# 2. Read synthesized database
read_db $result_dir/1_synth.odb

# 3. Read timing constraints
read_sdc /project/constraints/picorv32.sdc

# 4. Check timing constraints
check_setup -verbose > $report_dir/post_synth_check_setup.rpt

# 5. Generate setup timing report
report_checks \
    -path_delay max \
    -group_path_count 50 \
    -format full_clock_expanded \
    -fields {slew cap fanout net} \
    -digits 3 \
    > $report_dir/post_synth_setup.rpt

# 6. Generate hold timing report
report_checks \
    -path_delay min \
    -group_path_count 50 \
    -format full_clock_expanded \
    -fields {slew cap fanout net} \
    -digits 3 \
    > $report_dir/post_synth_hold.rpt

# 7. Generate timing summary
report_worst_slack -max -digits 3 \
    > $report_dir/post_synth_summary.rpt

report_tns -max -digits 3 \
    >> $report_dir/post_synth_summary.rpt

report_worst_slack -min -digits 3 \
    >> $report_dir/post_synth_summary.rpt

report_tns -min -digits 3 \
    >> $report_dir/post_synth_summary.rpt

# 8. Design rule violations
report_check_types \
    -max_slew \
    -max_capacitance \
    -max_fanout \
    -violators \
    > $report_dir/post_synth_drv.rpt

# 9. Clock properties
report_clock_properties [all_clocks] \
    > $report_dir/post_synth_clock.rpt

#10. Design area
tee -file $report_dir/post_synth_area.rpt {
    report_design_area
    }

#11. Power Report
set_power_activity -input -activity 0.1 -duty 0.5

set_power_activity \
    -input_ports [get_ports resetn] \
    -activity 0.0 \
    -duty 1.0

report_power \
    > $report_dir/post_synth_power.rpt



# 13. Detailed standard cell distribution

set block [ord::get_db_block]
set dbu [$block getDbUnitsPerMicron]

set total_area 0.0
set total_count 0

array set cell_count {}
array set cell_area {}

foreach inst [$block getInsts] {
    set master [$inst getMaster]
    set name [$master getName]

    set width  [expr {double([$master getWidth]) / $dbu}]
    set height [expr {double([$master getHeight]) / $dbu}]
    set area   [expr {$width * $height}]

    incr cell_count($name)

    if {![info exists cell_area($name)]} {
        set cell_area($name) 0.0
    }

    set cell_area($name) \
        [expr {$cell_area($name) + $area}]

    incr total_count
    set total_area [expr {$total_area + $area}]
}

set fp [open $report_dir/post_synth_cell_area.rpt w]

puts $fp [format "%-45s %8s %15s" \
    "Cell Type" "Count" "Area (um2)"]

puts $fp [string repeat "-" 72]

foreach name [lsort [array names cell_count]] {
    puts $fp [format "%-45s %8d %15.3f" \
        $name $cell_count($name) $cell_area($name)]
}

puts $fp [string repeat "-" 72]

puts $fp [format "%-45s %8d %15.3f" \
    "TOTAL" $total_count $total_area]

close $fp

puts "Post-synthesis STA completed."


# =====================================================
# Automatic clock period sweep
# =====================================================

#source /project/scripts/signoff/clock_period_sweep.tcl

#clock_period_sweep \
#    clk \
#   10.000 \
#    0.100 \
#    0.500 \
#    $report_dir

# Restore original timing constraints
#read_sdc /project/constraints/picorv32.sdc

puts "Disable clock sweep analysis"
#puts "Clock sweep analysis completed."

# =====================================================
# Check OpenROAD logic optimization capabilities
# =====================================================

puts "\n===== OpenROAD Optimization Capabilities ====="

foreach cmd {
    restructure
    resynth
    resynth_annealing
    resynth_genetic
    repair_timing
    repair_design
} {
    if {[llength [info commands $cmd]] > 0} {
        puts "$cmd : AVAILABLE"
    } else {
        puts "$cmd : NOT AVAILABLE"
    }
}

puts "\n===== Restructure Command Options ====="

if {[llength [info commands restructure]] > 0} {
    help restructure
}

puts "===== Capability Check Completed ====="


# =====================================================
# Experiment: Timing-driven local resynthesis
# =====================================================

puts "\n===== BEFORE RESYNTHESIS ====="

report_worst_slack -max -digits 3
report_tns -max -digits 3
report_design_area

# Report internal register-to-register timing
report_checks \
    -from [all_registers] \
    -to [all_registers] \
    -path_delay max \
    -group_path_count 10 \
    -format full_clock_expanded \
    -fields {slew cap fanout net} \
    -digits 3 \
    > $report_dir/post_synth_reg2reg.rpt

# Create writable working directory
set resynth_dir $report_dir/resynth_work
file mkdir $resynth_dir

set original_dir [pwd]
cd $resynth_dir

# 1. Execute timing-driven resynthesis
puts "\n===== RUNNING RESYNTHESIS ====="

# Restrict clock cells during optimization
set_dont_use {sky130_fd_sc_hd__*clk*}

report_dont_use

resynth

cd $original_dir

# 2. Report optimized design
puts "\n===== AFTER RESYNTHESIS ====="

report_worst_slack -max -digits 3
report_tns -max -digits 3
report_design_area

# 3. Generate timing summary
report_worst_slack -max -digits 3 \
    > $report_dir/post_resynth_summary.rpt

report_tns -max -digits 3 \
    >> $report_dir/post_resynth_summary.rpt

report_worst_slack -min -digits 3 \
    >> $report_dir/post_resynth_summary.rpt

report_tns -min -digits 3 \
    >> $report_dir/post_resynth_summary.rpt

# 4. Generate detailed setup timing report
report_checks \
    -path_delay max \
    -group_path_count 50 \
    -format full_clock_expanded \
    -fields {slew cap fanout net} \
    -digits 3 \
    > $report_dir/post_resynth_setup.rpt

# 5. Generate area report
tee -file $report_dir/post_resynth_area.rpt {
    report_design_area
}

# 6. Report cell count
set block [ord::get_db_block]
set new_cell_count [llength [$block getInsts]]

puts "Resynthesized cell count: $new_cell_count"

# 7. Save optimized database and netlist
write_db $result_dir/1_resynth.odb
write_verilog $result_dir/1_resynth.v

# =====================================================
# Electrical design rule optimization
# =====================================================

puts "===== RUNNING REPAIR DESIGN ====="

set_dont_use {sky130_fd_sc_hd__*clk*}

repair_design -pre_placement -verbose


# =====================================================
# Register instance naming standardization
# =====================================================

puts "===== REGISTER RENAMING ====="

set block [ord::get_db_block]
set renamed 0

set fp [open $report_dir/register_name_mapping.rpt w]

foreach inst [$block getInsts] {

    set old_name [$inst getName]

    # Normalize escaped characters for name conversion
    set name [string map [list "\\" ""] $old_name]

    # Identify Yosys-generated DFF instance names
    if {![regexp {^(.+)\$_S?DFF[A-Za-z0-9_]*_$} \
        $name -> stem]} {
        continue
    }

    # Replace special characters with underscores
    regsub -all {[^A-Za-z0-9_]+} $stem "_" stem

    # Create standardized register name
    set new_name "[string trimright $stem _]_reg"

    # Rename instance and check for name collision
    if {![$inst rename $new_name]} {
        close $fp
        error "Register rename failed: $new_name"
    }

    puts $fp "$old_name -> $new_name"

    incr renamed
}

close $fp

puts "Total registers renamed: $renamed"


report_worst_slack -max -digits 3
report_tns -max -digits 3
report_design_area

report_checks \
    -path_delay max \
    -group_path_count 50 \
    -format full_clock_expanded \
    -fields {slew cap fanout net} \
    -digits 3 \
    > $report_dir/post_repair_design_setup.rpt

report_check_types \
    -max_slew \
    -max_capacitance \
    -max_fanout \
    -violators \
    > $report_dir/post_repair_design_drv.rpt

write_db $result_dir/1_repair_design.odb
write_verilog $result_dir/1_repair_design.v

puts "\n===== RESYNTHESIS COMPLETED ====="


exit
