package require ::quartus::project
cd "C:/KLTN/work/fpga/de2/blocks/05_cv32e40p_nocache"
project_new -overwrite proj_05_nocache
set_global_assignment -name FAMILY "Cyclone II"
set_global_assignment -name DEVICE EP2C35F672C6
set_global_assignment -name TOP_LEVEL_ENTITY de2_b5_nocache_top
set_global_assignment -name SDC_FILE ip_50mhz.sdc
set_global_assignment -name VERILOG_FILE de2_b5_nocache_full_sv2v.v
set_location_assignment PIN_N2 -to CLOCK_50
set_location_assignment PIN_G26 -to KEY0
set_location_assignment PIN_N25 -to SW0
set_location_assignment PIN_AE23 -to LEDR0
export_assignments
project_close