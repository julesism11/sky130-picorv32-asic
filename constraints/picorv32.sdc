# ==================================================
# Design     : PicoRV32
# Technology : SKY130HD
# Frequency  : 1GHz
# ==================================================

# 1. Clock definition
create_clock -name CLK -period 1.0 [get_ports clk]

# 2. Clock uncertainty
set_clock_uncertainty -setup 0.150 [get_clocks CLK]
set_clock_uncertainty -hold  0.000 [get_clocks CLK]

# 3. Identify non-clock input ports
set non_clock_inputs [lsearch -inline -all -not \
    -exact [all_inputs] [get_ports clk]]

# 4. Input constraints
set_input_delay -clock CLK -max 0.6 $non_clock_inputs
set_input_delay -clock CLK -min 0.0 $non_clock_inputs

# 5. Output constraints
set_output_delay -clock CLK -max 0.6 [all_outputs]
set_output_delay -clock CLK -min 0.0 [all_outputs]

# Temporary first
set_case_analysis 1 [get_ports resetn]
