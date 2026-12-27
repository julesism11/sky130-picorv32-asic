# =====================================================
# Design : PicoRV32
# Stage  : Deterministic IO Placement
# =====================================================

set pin_pitch 0.92
set top_y 494.45

# 1. Generate ordered bus pin names

proc bus_pins {bus width} {
    set pins {}

    for {set i 0} {$i < $width} {incr i} {
        lappend pins [format {%s[%d]} $bus $i]
    }

    return $pins
}

# 2. Place a group of pins

proc place_pin_group {pins start_x} {

    global pin_pitch top_y

    set x $start_x

    foreach pin $pins {

        place_pin \
            -pin_name $pin \
            -layer met2 \
            -location [list $x $top_y] \
            -pin_size {0.14 1.0} \
            -force_to_die_boundary

        incr_pin_counter

        set x [expr {$x + $pin_pitch}]
    }

    puts "Placed group: [lindex $pins 0]"
    puts "Number of pins: [llength $pins]"

    # Additional spacing between groups
    return [expr {$x + $pin_pitch}]
}

set pin_count 0

proc incr_pin_counter {} {
    global pin_count
    incr pin_count
}

# 3. Left bank

set x 43.01

foreach {bus width} {
    mem_addr       32
    mem_wdata      32
    mem_wstrb       4
    mem_rdata      32
    mem_la_addr    32
    mem_la_wdata   32
    mem_la_wstrb    4
    irq            32
} {
    set x [place_pin_group \
        [bus_pins $bus $width] $x]
}

set x [place_pin_group {
    mem_instr
    mem_valid
    mem_ready
    mem_la_read
    mem_la_write
    resetn
} $x]

# 4. Right bank

set x 253.69

foreach {bus width} {
    pcpi_insn      32
    pcpi_rd        32
    pcpi_rs1       32
    pcpi_rs2       32
    trace_data     36
    eoi            32
} {
    set x [place_pin_group \
        [bus_pins $bus $width] $x]
}

set x [place_pin_group {
    pcpi_ready
    pcpi_valid
    pcpi_wait
    pcpi_wr
    trace_valid
    trap
} $x]

# 5. DFT pins

set x [place_pin_group {
    scan_enable
    scan_in_0
    scan_in_1
    scan_in_2
    scan_in_3
    scan_out_0
    scan_out_1
    scan_out_2
    scan_out_3
} $x]

# 6. Dedicated clock pin

place_pin \
    -pin_name clk \
    -layer met2 \
    -location [list 247.25 $top_y] \
    -pin_size {0.42 1.0} \
    -force_to_die_boundary

incr pin_count

puts "========================================="
puts "Total pins placed: $pin_count"
puts "IO placement completed"
puts "========================================="

if {$pin_count != 418} {
    error "Unexpected number of IO pins"
}
