# =============================================================================
# de10_soc.sdc
# Timing Constraints for Cyclone V (DE10-Standard 5CSXFC6D6F31C6, 50 MHz base)
# =============================================================================

create_clock -name clk_i -period 20.000 [get_ports {clk_i}]
derive_clock_uncertainty
