package require ::quartus::project
cd "C:/KLTN/work/fpga/de2/blocks/04_adapters_arbiter"
project_new -overwrite proj_04_adapters
set_global_assignment -name FAMILY "Cyclone II"
set_global_assignment -name DEVICE EP2C35F672C6
set_global_assignment -name TOP_LEVEL_ENTITY de2_b4_adapters_top
set_global_assignment -name SDC_FILE ip_50mhz.sdc
set_global_assignment -name VERILOG_FILE l2_axi_arbiter_sv2v.v
set_global_assignment -name VERILOG_FILE de2_b4_adapters_top.v
set_location_assignment PIN_N2 -to CLOCK_50
set_location_assignment PIN_G26 -to KEY0
set_location_assignment PIN_N25 -to SW0
set_location_assignment PIN_AE23 -to LEDR0
export_assignments
project_close