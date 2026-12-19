# =============================================================================
# setup_de2_115_with_cache.tcl
# Isolated Quartus II 13.1 Project for Terasic DE2-115 (Cyclone IV E EP4CE115F29C7)
# Uses Area-Optimized Domino Prefetcher (domino_prefetcher_optimize)
# =============================================================================

package require ::quartus::project

set proj_dir "C:/KLTN/work/fpga/de2/proj_de2_115_with_cache"
file mkdir $proj_dir
cd $proj_dir

project_new -overwrite proj_de2_115_with_cache

set_global_assignment -name FAMILY "Cyclone IV E"
set_global_assignment -name DEVICE EP4CE115F29C7
set_global_assignment -name TOP_LEVEL_ENTITY de2_with_cache_top
set_global_assignment -name ORIGINAL_QUARTUS_VERSION 13.1
set_global_assignment -name VERILOG_INPUT_VERSION SYSTEMVERILOG_2005
set_global_assignment -name VERILOG_SHOW_LMF_MAPPING_MESSAGES OFF
set_global_assignment -name SEARCH_PATH "C:/KLTN/work/fpga/de2/proj_de2_115_with_cache"
set_global_assignment -name SDC_FILE "C:/KLTN/work/fpga/de2/proj_de2_115_with_cache/de2_board.sdc"

# 1. Area-Optimized cv32e40p_with_cache (sv2v Verilog-2001 + domino_prefetcher_optimize)
set_global_assignment -name VERILOG_FILE "C:/KLTN/work/fpga/de2/rtl_de2/cv32e40p_with_cache_opt_sv2v.v"

# 2. Isolated DE2 128 KB M9K L2 BRAM + SoC Wrapper
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/de2/rtl_de2/axi4_bram_l2_slave_de2.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/de2/rtl_de2/de2_soc_top.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/de2/rtl_de2/de2_with_cache_top.sv"

# 3. Official DE2-115 Physical Pins (67 pins, 0 Virtual Pins)
source "C:/KLTN/work/fpga/de2/de2_115_pins.tcl"
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL

export_assignments
project_close
puts "Created isolated DE2-115 project: C:/KLTN/work/fpga/de2/proj_de2_115_with_cache/proj_de2_115_with_cache.qpf"
