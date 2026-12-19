
# =====================================================
# Project     : ASIC_Development
# Design      : counter
# Technology  : SKY130HD
# Description : Initial timing constraints
# =====================================================

# 1. Units
set_units -time ns -capacitance pF

# 2. Primary clock
create_clock -name clk \
    -period 10.000 \
    -waveform {0.000 5.000} \
    [get_ports clk]

# 3. Clock uncertainty
set_clock_uncertainty -setup 0.200 [get_clocks clk]
set_clock_uncertainty -hold  0.100 [get_clocks clk]

# 4. Clock transition
set_clock_transition 0.100 [get_clocks clk]

# 5. Input delay
set_input_delay -clock [get_clocks clk] \
    -max 2.000 [get_ports {rst_n en}]

set_input_delay -clock [get_clocks clk] \
    -min 0.200 [get_ports {rst_n en}]

# 6. Output delay
set_output_delay -clock [get_clocks clk] \
    -max 2.000 [all_outputs]

set_output_delay -clock [get_clocks clk] \
    -min -0.200 [all_outputs]

# 7. Input transition
set_input_transition 0.100 [get_ports {rst_n en}]

# 8. Output capacitive load
set_load 0.050 [all_outputs]

# 9. Design rule constraints
set_max_transition 1.000 [current_design]
set_max_fanout 16 [current_design]

# =====================================================
# End of SDC
# =====================================================
