# =============================================================================
# setup_de10_with_cache.tcl
# Board-Ready Quartus Prime Lite 18.1 Project for DE10-Standard (With-Cache SoC)
# Generates runnable proj_de10_with_cache.sof with 67 physical pins (0 Virtual Pins)
# =============================================================================

package require ::quartus::project

set proj_dir "C:/KLTN/work/fpga/proj_de10_with_cache"
file mkdir $proj_dir
cd $proj_dir

# Copy .mif initialization files into project directory so Quartus finds them
foreach b {0 1 2 3 4 5 6 7} {
    file copy -force "C:/KLTN/work/fpga/soc_de10/test_int_suite_b${b}.mif" "$proj_dir/test_int_suite_b${b}.mif"
}

project_new -overwrite proj_de10_with_cache

set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CSXFC6D6F31C6
set_global_assignment -name TOP_LEVEL_ENTITY de10_with_cache_top
set_global_assignment -name ORIGINAL_QUARTUS_VERSION 18.1.0
set_global_assignment -name VERILOG_INPUT_VERSION SYSTEMVERILOG_2005
set_global_assignment -name VERILOG_SHOW_LMF_MAPPING_MESSAGES OFF
set_global_assignment -name SEARCH_PATH "C:/KLTN/work/fpga/soc_de10"
set_global_assignment -name SDC_FILE "C:/KLTN/work/fpga/soc_de10/de10_board.sdc"

# 1. Frozen cv32e40p_with_cache (sv2v-converted Verilog-2001 with M10K BRAM inference)
set_global_assignment -name VERILOG_FILE "C:/KLTN/work/fpga/proj_with_cache/cv32e40p_with_cache_sv2v.v"

# 2. DE10-Standard L2 BRAM + SoC Wrapper
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/soc_de10/axi4_bram_l2_slave.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/soc_de10/de10_soc_top.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/soc_de10/de10_with_cache_top.sv"

# 3. Official DE10-Standard Physical Pins (0 Virtual Pins)
source "C:/KLTN/work/fpga/soc_de10/de10_standard_pins.tcl"
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL

export_assignments
project_close
puts "Created board-ready project: C:/KLTN/work/fpga/proj_de10_with_cache/proj_de10_with_cache.qpf"
