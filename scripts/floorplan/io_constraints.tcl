
# =====================================================
# PicoRV32 - IO placement constraints
# =====================================================

set left_region  top:40-242.25
set right_region top:252.25-454.45

# 1. Procedure to group and order bus pins
proc constrain_bus {bus_name width region} {

    set pins {}

    for {set i 0} {$i < $width} {incr i} {
        lappend pins [format {%s[%d]} $bus_name $i]
    }

    set_io_pin_constraint \
        -pin_names $pins \
        -region $region \
        -group \
        -order
}

# 2. Left bank - memory and IRQ
foreach {bus width} {
    mem_addr      32
    mem_wdata     32
    mem_wstrb      4
    mem_rdata     32
    mem_la_addr   32
    mem_la_wdata  32
    mem_la_wstrb   4
    irq           32
} {
    constrain_bus $bus $width $left_region
}

set_io_pin_constraint \
    -pin_names {
        mem_instr
        mem_valid
        mem_ready
        mem_la_read
        mem_la_write
        resetn
    } \
    -region $left_region \
    -group -order

# 3. Right bank - PCPI, trace and EOI
foreach {bus width} {
    pcpi_insn    32
    pcpi_rd      32
    pcpi_rs1     32
    pcpi_rs2     32
    trace_data   36
    eoi          32
} {
    constrain_bus $bus $width $right_region
}

set_io_pin_constraint \
    -pin_names {
        pcpi_ready
        pcpi_valid
        pcpi_wait
        pcpi_wr
        trace_valid
        trap
    } \
    -region $right_region \
    -group -order

# 4. Group DFT pins
set_io_pin_constraint \
    -pin_names {
        scan_enable
        scan_in_0
        scan_in_1
        scan_in_2
        scan_in_3
        scan_out_0
        scan_out_1
        scan_out_2
        scan_out_3
    } \
    -region $right_region \
    -group -order

# 5. Manually place clock port
place_pin \
    -pin_name clk \
    -layer met2 \
    -location {247.25 494.45} \
    -pin_size {0.42 1.0} \
    -force_to_die_boundary

# 6. Place remaining signal pins
place_pins \
    -hor_layers met3 \
    -ver_layers met2 \
    -min_distance 2 \
    -min_distance_in_tracks \
    -exclude bottom:* \
    -exclude left:* \
    -exclude right:* \
    -exclude top:242.25-252.25

puts "===== CONSTRAINED IO PLACEMENT COMPLETED ====="
