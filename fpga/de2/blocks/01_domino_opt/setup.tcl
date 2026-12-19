package require ::quartus::project
cd "C:/KLTN/work/fpga/de2/blocks/01_domino_opt"
project_new -overwrite proj_01_domino_opt
set_global_assignment -name FAMILY "Cyclone II"
set_global_assignment -name DEVICE EP2C35F672C6
set_global_assignment -name TOP_LEVEL_ENTITY de2_domino_bist_top
set_global_assignment -name SDC_FILE de2_domino.sdc
set_global_assignment -name VERILOG_FILE domino_opt_sv2v.v
set_global_assignment -name VERILOG_FILE de2_domino_bist_top.v
source "C:/KLTN/work/fpga/de2/de2_ep2c35_pins.tcl"
export_assignments
project_close