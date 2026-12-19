# Clock definition
create_clock -name CLK -period 50.0 [get_ports clk]

# Clock uncertainty
set_clock_uncertainty -setup 0.5 [get_clocks CLK]
set_clock_uncertainty -hold 0.1 [get_clocks CLK]

# Input delay
set_input_delay -clock CLK -max 5.0 \
    [remove_from_collection [all_inputs] [get_ports {clk resetn}]]

# Output delay
set_output_delay -clock CLK -max 5.0 [all_outputs]
