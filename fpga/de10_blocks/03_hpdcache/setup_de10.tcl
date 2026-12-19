package require ::quartus::project
cd "C:/KLTN/work/fpga/de10_blocks/03_hpdcache"
project_new -overwrite proj_de10_03_hpdcache
set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CSXFC6D6F31C6
set_global_assignment -name TOP_LEVEL_ENTITY de2_b3_hpdcache_bist_top
set_global_assignment -name SDC_FILE de10_bist.sdc
set_global_assignment -name VERILOG_FILE de10_b3_hpdcache_bist_sv2v.v
source "C:/KLTN/work/fpga/soc_de10/de10_standard_pins.tcl"
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL
export_assignments
project_close