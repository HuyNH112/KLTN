# =============================================================================
# de10_board.sdc
# Board-Ready Timing Constraints for Terasic DE10-Standard (5CSXFC6D6F31C6)
# =============================================================================

# Primary 50 MHz on-board oscillator (PIN_AF14)
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty

# Asynchronous human-interface I/O (synchronized/debounced inside de10_soc_top)
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to   [get_ports {LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]
