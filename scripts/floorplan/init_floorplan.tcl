
# =====================================================
# Project : ASIC_Development
# Design  : PicoRV32
# Stage   : Floorplan Initialization
# =====================================================

set result_dir /output/results/sky130hd/picorv32/base
set platform_dir /OpenROAD-flow-scripts/flow/platforms/sky130hd
set output_dir /output/floorplan/top_io

file mkdir $output_dir

# 1. Read timing library
read_liberty \
    $platform_dir/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

# 2. Read DFT-stitched database
read_db $result_dir/1_dft_stitched.odb

# 3. Read timing constraints
read_sdc /project/constraints/picorv32.sdc

# 4. Floorplan parameters
set utilization 50
set aspect_ratio 1.0
set core_margin 5

# 5. Initialize floorplan
puts "===== INITIALIZING FLOORPLAN ====="

initialize_floorplan \
    -utilization $utilization \
    -aspect_ratio $aspect_ratio \
    -core_space $core_margin \
    -site unithd

# 6. Create routing tracks
puts "===== CREATING ROUTING TRACKS ====="

make_tracks

# Report available routing layers

set tech [ord::get_db_tech]
set block [ord::get_db_block]
set dbu [$block getDbUnitsPerMicron]

set fp [open $output_dir/routing_layers.rpt w]

puts $fp [format "%-10s %-12s %10s %10s %10s" \
    "Layer" "Direction" "Width(um)" "PitchX(um)" "PitchY(um)"]

foreach layer [$tech getLayers] {

    if {[$layer getRoutingLevel] == 0} {
        continue
    }

    puts $fp [format "%-10s %-12s %10.3f %10.3f %10.3f" \
        [$layer getName] \
        [$layer getDirection] \
        [expr {double([$layer getWidth]) / $dbu}] \
        [expr {double([$layer getPitchX]) / $dbu}] \
        [expr {double([$layer getPitchY]) / $dbu}]]
}

close $fp

# 7. Place IO pins
puts "===== PLACING IO PINS ====="

#place_pins \
#    -hor_layers met3 \
#    -ver_layers met2

# Constrained IO placement
source /project/scripts/floorplan/io_constraints.tcl

write_pin_placement $output_dir/io_pin_placement.tcl

# Physical cell insertion
source /project/scripts/floorplan/physical_cells.tcl

# 8. Report design area
tee -file $output_dir/floorplan_area.rpt {
    report_design_area
}

# 9. Save floorplan outputs
write_db $output_dir/2_floorplan.odb

write_def $output_dir/2_floorplan.def

puts "===== FLOORPLAN COMPLETED ====="

# Power planning
source /project/scripts/floorplan/power_plan.tcl

exit
