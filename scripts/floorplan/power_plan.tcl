# =====================================================
# Project    : ASIC_Development
# Design     : picorv32
# Technology : SKY130HD
# Stage      : Power Planning
# =====================================================

puts "===== Power Planning Started ====="

# 1. Global power connections

add_global_connection \
    -net VDD \
    -inst_pattern {.*} \
    -pin_pattern {^VPWR$} \
    -power

add_global_connection \
    -net VDD \
    -inst_pattern {.*} \
    -pin_pattern {^VPB$}

add_global_connection \
    -net VSS \
    -inst_pattern {.*} \
    -pin_pattern {^VGND$} \
    -ground

add_global_connection \
    -net VSS \
    -inst_pattern {.*} \
    -pin_pattern {^VNB$}

global_connect

# 2. Define voltage domain

set_voltage_domain \
    -name CORE \
    -power VDD \
    -ground VSS

# 3. Define PG grid

define_pdn_grid \
    -name core_grid \
    -voltage_domains {CORE} \
    -pins {met5}

# 4. Standard-cell power rails

add_pdn_stripe \
    -grid core_grid \
    -layer met1 \
    -width 0.48 \
    -pitch 5.44 \
    -offset 0 \
    -followpins

# 5. Vertical power straps

add_pdn_stripe \
    -grid core_grid \
    -layer met4 \
    -width 1.60 \
    -pitch 27.14 \
    -offset 13.57

# 6. Horizontal power straps

add_pdn_stripe \
    -grid core_grid \
    -layer met5 \
    -width 1.60 \
    -pitch 27.20 \
    -offset 13.60

# 7. Define via stack connections

add_pdn_connect \
    -grid core_grid \
    -layers {met1 met4}

add_pdn_connect \
    -grid core_grid \
    -layers {met4 met5}

# 8. Generate PG mesh

pdngen -failed_via_report \
    $output_dir/pdn_failed_vias.rpt

puts "===== PG Mesh Generated ====="

# 9. Save database

write_db $output_dir/2_floorplan_pdn.odb
write_def $output_dir/2_floorplan_pdn.def

# 10. Verify PG connectivity

tee -file $output_dir/pdn_vdd_check.rpt {
    check_power_grid -net VDD -floorplanning
}

tee -file $output_dir/pdn_vss_check.rpt {
    check_power_grid -net VSS -floorplanning
}

puts "===== Power Planning Completed ====="
