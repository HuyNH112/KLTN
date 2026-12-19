# =============================================================================
# setup_de10_nocache.tcl
# Board-Ready Quartus Prime Lite 18.1 Project for DE10-Standard (No-Cache SoC)
# Generates runnable proj_de10_nocache.sof with 67 physical pins (0 Virtual Pins)
# =============================================================================

package require ::quartus::project

set proj_dir "C:/KLTN/work/fpga/proj_de10_nocache"
file mkdir $proj_dir
cd $proj_dir

# Copy .mif initialization files into project directory so Quartus finds them
foreach b {0 1 2 3 4 5 6 7} {
    file copy -force "C:/KLTN/work/fpga/soc_de10/test_int_suite_b${b}.mif" "$proj_dir/test_int_suite_b${b}.mif"
}

project_new -overwrite proj_de10_nocache

set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CSXFC6D6F31C6
set_global_assignment -name TOP_LEVEL_ENTITY de10_nocache_top
set_global_assignment -name ORIGINAL_QUARTUS_VERSION 18.1.0
set_global_assignment -name VERILOG_INPUT_VERSION SYSTEMVERILOG_2005
set_global_assignment -name VERILOG_SHOW_LMF_MAPPING_MESSAGES OFF
set_global_assignment -name SEARCH_PATH "C:/KLTN/work/rtl/cv32e40p/include"
set_global_assignment -name SEARCH_PATH "C:/KLTN/work/fpga/soc_de10"
set_global_assignment -name SDC_FILE "C:/KLTN/work/fpga/soc_de10/de10_board.sdc"

# 1. CV32E40P Packages & FPGA Clock Gate
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_pkg.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_apu_core_pkg.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/rtl_q18_compat/cv32e40p_fpu_pkg.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/common/cv32e40p_fpga_clock_gate.sv"

# 2. CV32E40P Core RTL
set core_files [list \
    cv32e40p_aligner.sv cv32e40p_alu.sv cv32e40p_alu_div.sv cv32e40p_apu_disp.sv \
    cv32e40p_compressed_decoder.sv cv32e40p_controller.sv cv32e40p_cs_registers.sv \
    cv32e40p_decoder.sv cv32e40p_ex_stage.sv cv32e40p_ff_one.sv cv32e40p_fifo.sv \
    cv32e40p_hwloop_regs.sv cv32e40p_id_stage.sv cv32e40p_if_stage.sv \
    cv32e40p_int_controller.sv cv32e40p_load_store_unit.sv cv32e40p_mult.sv \
    cv32e40p_obi_interface.sv cv32e40p_popcnt.sv cv32e40p_prefetch_buffer.sv \
    cv32e40p_prefetch_controller.sv cv32e40p_register_file_ff.sv \
    cv32e40p_sleep_unit.sv cv32e40p_core.sv \
]
set q18_compat [list \
    cv32e40p_apu_disp.sv cv32e40p_cs_registers.sv cv32e40p_decoder.sv \
    cv32e40p_ex_stage.sv cv32e40p_hwloop_regs.sv cv32e40p_id_stage.sv \
    cv32e40p_register_file_ff.sv \
]
foreach f $core_files {
    if {[lsearch -exact $q18_compat $f] >= 0} {
        set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/rtl_q18_compat/$f"
    } else {
        set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/rtl/cv32e40p/$f"
    }
}

# 3. No-Cache Bridge & Core Top
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/rtl/nocache/obi_to_axi4_lite64_bridge.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/rtl_q18_compat/cv32e40p_nocache.sv"

# 4. DE10-Standard L2 BRAM + SoC Wrapper
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/soc_de10/axi4_bram_l2_slave.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/soc_de10/de10_soc_top.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/soc_de10/de10_nocache_top.sv"

# 5. Official DE10-Standard Physical Pins (0 Virtual Pins)
source "C:/KLTN/work/fpga/soc_de10/de10_standard_pins.tcl"
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL

export_assignments
project_close
puts "Created board-ready project: C:/KLTN/work/fpga/proj_de10_nocache/proj_de10_nocache.qpf"
