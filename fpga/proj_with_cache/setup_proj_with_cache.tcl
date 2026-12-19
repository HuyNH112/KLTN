# =============================================================================
# setup_proj_with_cache.tcl
# Generates Quartus Prime Lite 18.1 project for cv32e40p_with_cache (DE10-Standard)
# Uses sv2v-converted Verilog-2005 netlist from frozen integration_fpga_rtl.f
# (preserves full hierarchy & FPGA M10K BRAM inference; zero manual RTL edits)
# =============================================================================

package require ::quartus::project

set proj_dir "C:/KLTN/work/fpga/proj_with_cache"
file mkdir $proj_dir
cd $proj_dir

project_new -overwrite proj_with_cache

set_global_assignment -name FAMILY "Cyclone V"
set_global_assignment -name DEVICE 5CSXFC6D6F31C6
set_global_assignment -name TOP_LEVEL_ENTITY cv32e40p_with_cache
set_global_assignment -name ORIGINAL_QUARTUS_VERSION 18.1.0
set_global_assignment -name VERILOG_INPUT_VERSION VERILOG_2001
set_global_assignment -name VERILOG_SHOW_LMF_MAPPING_MESSAGES OFF

# Timing constraint (50 MHz DE10-Standard — identical to proj_nocache)
set_global_assignment -name SDC_FILE "C:/KLTN/work/fpga/common/de10_soc.sdc"

# Frozen RTL converted cleanly via sv2v (--define=SYNTHESIS --top=cv32e40p_with_cache)
set_global_assignment -name VERILOG_FILE "C:/KLTN/work/fpga/proj_with_cache/cv32e40p_with_cache_sv2v.v"

# Virtual Pins for standalone Core+L1-Cache synthesis (keep clk_i as real clock pin)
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
    hart_id_i irq_i irq_ack_o irq_id_o \
    ic_flush_req_i ic_flush_ack_o ic_instr_err_o dc_data_err_o \
    dc_wbuf_flush_i dc_wbuf_empty_o \
    cfg_prefetch_en_i cfg_prefetch_base_i cfg_prefetch_limit_i \
    cfg_default_wb_i ext_uncacheable_i \
    evt_ic_hit_o evt_ic_miss_o evt_dc_read_miss_o evt_dc_write_miss_o \
    evt_dc_uncached_req_o evt_dc_prefetch_req_o evt_domino_fire_o \
]
foreach vp $vpins {
    set_instance_assignment -name VIRTUAL_PIN ON -to $vp
}
set_global_assignment -name NUM_PARALLEL_PROCESSORS ALL

export_assignments
project_close
puts "Created Quartus 18.1 project: C:/KLTN/work/fpga/proj_with_cache/proj_with_cache.qpf"
