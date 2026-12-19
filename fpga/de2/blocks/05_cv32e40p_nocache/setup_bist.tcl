package require ::quartus::project
cd "C:/KLTN/work/fpga/de2/blocks/05_cv32e40p_nocache"
project_new -overwrite proj_05_nocache_bist
set_global_assignment -name FAMILY "Cyclone II"
set_global_assignment -name DEVICE EP2C35F672C6
set_global_assignment -name TOP_LEVEL_ENTITY de2_b5_nocache_bist_top
set_global_assignment -name SDC_FILE bist.sdc
set_global_assignment -name VERILOG_FILE de2_b5_nocache_bist_sv2v.v
source "C:/KLTN/work/fpga/de2/de2_ep2c35_pins.tcl"
export_assignments
project_close