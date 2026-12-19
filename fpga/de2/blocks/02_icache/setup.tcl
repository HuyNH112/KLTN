package require ::quartus::project
cd "C:/KLTN/work/fpga/de2/blocks/02_icache"
project_new -overwrite proj_02_icache
set_global_assignment -name FAMILY "Cyclone II"
set_global_assignment -name DEVICE EP2C35F672C6
set_global_assignment -name TOP_LEVEL_ENTITY icache_top
set_global_assignment -name SDC_FILE ip_50mhz.sdc
set_global_assignment -name VERILOG_FILE icache_top_sv2v.v
set_location_assignment PIN_N2 -to clk_i
set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to clk_i
set_instance_assignment -name VIRTUAL_PIN ON -to *
set_instance_assignment -name VIRTUAL_PIN OFF -to clk_i
export_assignments
project_close