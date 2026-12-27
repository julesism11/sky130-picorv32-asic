# =====================================================
# Project    : ASIC_Development
# Design     : picorv32
# Technology : SKY130HD
# Stage      : Physical Cell Insertion
# =====================================================

set tap_master sky130_fd_sc_hd__tapvpwrvgnd_1
set endcap_master sky130_fd_sc_hd__decap_3

set tap_distance 14.0

# 1. Verify physical cell masters exist

set db [ord::get_db]

foreach master_name [list $tap_master $endcap_master] {

    set master [$db findMaster $master_name]

    if {$master eq "NULL"} {
        error "Missing physical cell: $master_name"
    }

    puts "Found physical cell: $master_name"
}

# 2. Insert endcap and tap cells

puts "===== Physical Cell Insertion ====="

tapcell \
    -distance $tap_distance \
    -tapcell_master $tap_master \
    -endcap_master $endcap_master \
    -tap_prefix TAP_ \
    -endcap_prefix ENDCAP_

# 3. Report physical cells

set block [ord::get_db_block]
set dbu [$block getDbUnitsPerMicron]

set tap_count 0
set endcap_count 0

set tap_area 0.0
set endcap_area 0.0

foreach inst [$block getInsts] {

    set name [$inst getName]
    set master [$inst getMaster]

    set width [expr {double([$master getWidth]) / $dbu}]
    set height [expr {double([$master getHeight]) / $dbu}]
    set area [expr {$width * $height}]

    if {[string match "TAP_*" $name]} {
        incr tap_count
        set tap_area [expr {$tap_area + $area}]
    }

    if {[string match "ENDCAP_*" $name]} {
        incr endcap_count
        set endcap_area [expr {$endcap_area + $area}]
    }
}

set row_count [llength [$block getRows]]

# 4. Generate report

set fp [open $output_dir/physical_cells.rpt w]

puts $fp "===== Physical Cell Summary ====="
puts $fp "Placement rows : $row_count"
puts $fp "Tap distance   : $tap_distance um"
puts $fp "Tap master     : $tap_master"
puts $fp "Endcap master  : $endcap_master"
puts $fp "Tap count      : $tap_count"
puts $fp "Endcap count   : $endcap_count"
puts $fp "Tap area       : $tap_area um2"
puts $fp "Endcap area    : $endcap_area um2"

puts $fp "Total physical cell area : \
    [expr {$tap_area + $endcap_area}] um2"

close $fp

puts "Tap cells inserted    : $tap_count"
puts "Endcap cells inserted : $endcap_count"

if {$tap_count == 0 || $endcap_count == 0} {
    error "Physical cell insertion incomplete"
}

puts "===== Physical Cell Insertion Completed ====="
