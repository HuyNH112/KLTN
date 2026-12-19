# =============================================================================
# setup_proj_nocache.tcl
# Generates Quartus Prime Lite 18.1 project for cv32e40p_nocache (DE10-Standard)
# =============================================================================

package require ::quartus::project

set proj_dir "C:/KLTN/work/fpga/proj_nocache"
file mkdir $proj_dir
cd $proj_dir

project_new -overwrite proj_nocache

set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CSXFC6D6F31C6
set_global_assignment -name TOP_LEVEL_ENTITY cv32e40p_nocache
set_global_assignment -name ORIGINAL_QUARTUS_VERSION 18.1.0
set_global_assignment -name VERILOG_INPUT_VERSION SYSTEMVERILOG_2005
set_global_assignment -name VERILOG_SHOW_LMF_MAPPING_MESSAGES OFF
set_global_assignment -name SEARCH_PATH "C:/KLTN/work/rtl/cv32e40p/include"

# Timing constraint
set_global_assignment -name SDC_FILE "C:/KLTN/work/fpga/common/de10_soc.sdc"

# 1. CV32E40P Packages
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_pkg.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_apu_core_pkg.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/rtl_q18_compat/cv32e40p_fpu_pkg.sv"

# 2. FPGA Clock Gate (replaces simulation-only cv32e40p_sim_clock_gate.sv)
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/common/cv32e40p_fpga_clock_gate.sv"

# 3. CV32E40P Core RTL (FF Register File)
set core_files [list \
    "cv32e40p_aligner.sv" \
    "cv32e40p_alu.sv" \
    "cv32e40p_alu_div.sv" \
    "cv32e40p_apu_disp.sv" \
    "cv32e40p_compressed_decoder.sv" \
    "cv32e40p_controller.sv" \
    "cv32e40p_cs_registers.sv" \
    "cv32e40p_decoder.sv" \
    "cv32e40p_ex_stage.sv" \
    "cv32e40p_ff_one.sv" \
    "cv32e40p_fifo.sv" \
    "cv32e40p_hwloop_regs.sv" \
    "cv32e40p_id_stage.sv" \
    "cv32e40p_if_stage.sv" \
    "cv32e40p_int_controller.sv" \
    "cv32e40p_load_store_unit.sv" \
    "cv32e40p_mult.sv" \
    "cv32e40p_obi_interface.sv" \
    "cv32e40p_popcnt.sv" \
    "cv32e40p_prefetch_buffer.sv" \
    "cv32e40p_prefetch_controller.sv" \
    "cv32e40p_register_file_ff.sv" \
    "cv32e40p_sleep_unit.sv" \
    "cv32e40p_core.sv" \
]

set q18_compat [list \
    "cv32e40p_apu_disp.sv" \
    "cv32e40p_cs_registers.sv" \
    "cv32e40p_decoder.sv" \
    "cv32e40p_ex_stage.sv" \
    "cv32e40p_hwloop_regs.sv" \
    "cv32e40p_id_stage.sv" \
    "cv32e40p_register_file_ff.sv" \
]

foreach f $core_files {
    if {[lsearch -exact $q18_compat $f] >= 0} {
        set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/rtl_q18_compat/$f"
    } else {
        set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/rtl/cv32e40p/$f"
    }
}

# 4. No-Cache Bridge & Top-Level (Q18-compat top without top-level input defaults)
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/rtl/nocache/obi_to_axi4_lite64_bridge.sv"
set_global_assignment -name SYSTEMVERILOG_FILE "C:/KLTN/work/fpga/rtl_q18_compat/cv32e40p_nocache.sv"

# 5. Virtual Pins for Standalone Core+Bridge Synthesis (keep clk_i as real clock pin)
set vpins [list \
    rst_ni boot_addr_i fetch_enable_i core_sleep_o \
    debug_req_i debug_havereset_o debug_running_o debug_halted_o \
    axi_arvalid_o axi_arready_i axi_araddr_o axi_arlen_o axi_arsize_o axi_arburst_o axi_arid_o \
    axi_rvalid_i axi_rready_o axi_rdata_i axi_rresp_i axi_rlast_i axi_rid_i \
    axi_awvalid_o axi_awready_i axi_awaddr_o axi_awlen_o axi_awsize_o axi_awburst_o axi_awid_o \
    axi_wvalid_o axi_wready_i axi_wdata_o axi_wstrb_o axi_wlast_o \
    axi_bvalid_i axi_bready_o axi_bresp_i axi_bid_i \
    axi_arlock_o axi_arcache_o axi_arprot_o axi_arqos_o axi_arregion_o \
    axi_awlock_o axi_awcache_o axi_awprot_o axi_awqos_o axi_awregion_o \
    pulp_clock_en_i scan_cg_en_i mtvec_addr_i dm_halt_addr_i dm_exception_addr_i \
    hart_id_i irq_i irq_ack_o irq_id_o instr_err_o data_err_o \
]
foreach vp $vpins {
    set_instance_assignment -name VIRTUAL_PIN ON -to $vp
}
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL

export_assignments
project_close
puts "Created Quartus 18.1 project: C:/KLTN/work/fpga/proj_nocache/proj_nocache.qpf"
