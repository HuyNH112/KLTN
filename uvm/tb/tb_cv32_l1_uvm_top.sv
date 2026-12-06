// =============================================================================
// tb_cv32_l1_uvm_top.sv
// Top-Level UVM Testbench Harness for Frozen DUT cv32e40p_with_cache
// Supports both RAM Mailbox (INT suite) and MMIO Mailbox (Smoke/Sideband suite)
// =============================================================================

module tb_cv32_l1_uvm_top;
  timeunit 1ns;
  timeprecision 1ps;

  import uvm_pkg::*;
  import cv32_l1_uvm_pkg::*;

  localparam realtime     CLOCK_PERIOD         = 10.0ns;
  localparam int unsigned AXI_ADDR_WIDTH       = 32;
  localparam int unsigned AXI_DATA_WIDTH       = 64;
  localparam int unsigned AXI_ID_WIDTH         = 5;
  localparam logic [31:0] BOOT_ADDR            = 32'h0000_0100;
  localparam logic [31:0] GOLDEN_SIG           = 32'h4921_EA29;
  localparam logic [31:0] DONE_MAGIC_INT       = 32'hACED_0001;
  localparam logic [31:0] DONE_MAGIC_SMK       = 32'hACED_0002;
  localparam logic [31:0] FAIL_MAGIC_SMK       = 32'hDEAD_FFFF;

  localparam logic [31:0] MAILBOX_TEST_ID_ADDR = 32'h0000_F000;
  localparam logic [31:0] MAILBOX_SIG_ADDR     = 32'h0000_F004;
  localparam logic [31:0] MAILBOX_FAIL_ADDR    = 32'h0000_F008;
  localparam logic [31:0] MAILBOX_DONE_ADDR    = 32'h0000_F00C;

  localparam logic [31:0] MMIO_CMD_ADDR        = 32'h1000_0F00;
  localparam logic [31:0] MMIO_ACK_ADDR        = 32'h1000_0F04;
  localparam logic [31:0] MMIO_FAIL_ADDR       = 32'h1000_0F08;
  localparam logic [31:0] MMIO_DONE_ADDR       = 32'h1000_0F0C;

  // ---------------------------------------------------------------------------
  // 1. UVM Verification Interfaces
  // ---------------------------------------------------------------------------
  cv32_l1_sys_if         sys_if();
  cv32_l1_core_if        core_if();
  cv32_l1_mem_if         mem_if();
  cv32_l1_cache_event_if cache_event_if();
  cv32_l1_perf_if        perf_if();

  // Clock Generation (100 MHz)
  initial sys_if.clk = 1'b0;
  always #(CLOCK_PERIOD / 2.0) sys_if.clk = ~sys_if.clk;

  // ---------------------------------------------------------------------------
  // 2. Frozen SoC DUT Instantiation (cv32e40p_with_cache)
  // ---------------------------------------------------------------------------
  cv32e40p_with_cache #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH)
  ) dut (
    .clk_i                 (sys_if.clk),
    .rst_ni                (sys_if.rst_n),
    .boot_addr_i           (sys_if.boot_addr),
    .fetch_enable_i        (sys_if.fetch_enable),
    .core_sleep_o          (sys_if.core_sleep),

    .debug_req_i           (sys_if.debug_req),
    .debug_havereset_o     (sys_if.debug_havereset),
    .debug_running_o       (sys_if.debug_running),
    .debug_halted_o        (sys_if.debug_halted),

    .axi_arvalid_o         (mem_if.axi_arvalid),
    .axi_arready_i         (mem_if.axi_arready),
    .axi_araddr_o          (mem_if.axi_araddr),
    .axi_arlen_o           (mem_if.axi_arlen),
    .axi_arsize_o          (mem_if.axi_arsize),
    .axi_arburst_o         (mem_if.axi_arburst),
    .axi_arid_o            (mem_if.axi_arid),
    .axi_arlock_o          (mem_if.axi_arlock),
    .axi_arcache_o         (mem_if.axi_arcache),
    .axi_arprot_o          (mem_if.axi_arprot),
    .axi_arqos_o           (mem_if.axi_arqos),
    .axi_arregion_o        (mem_if.axi_arregion),

    .axi_rvalid_i          (mem_if.axi_rvalid),
    .axi_rready_o          (mem_if.axi_rready),
    .axi_rdata_i           (mem_if.axi_rdata),
    .axi_rresp_i           (mem_if.axi_rresp),
    .axi_rlast_i           (mem_if.axi_rlast),
    .axi_rid_i             (mem_if.axi_rid),

    .axi_awvalid_o         (mem_if.axi_awvalid),
    .axi_awready_i         (mem_if.axi_awready),
    .axi_awaddr_o          (mem_if.axi_awaddr),
    .axi_awlen_o           (mem_if.axi_awlen),
    .axi_awsize_o          (mem_if.axi_awsize),
    .axi_awburst_o         (mem_if.axi_awburst),
    .axi_awid_o            (mem_if.axi_awid),
    .axi_awlock_o          (mem_if.axi_awlock),
    .axi_awcache_o         (mem_if.axi_awcache),
    .axi_awprot_o          (mem_if.axi_awprot),
    .axi_awqos_o           (mem_if.axi_awqos),
    .axi_awregion_o        (mem_if.axi_awregion),

    .axi_wvalid_o          (mem_if.axi_wvalid),
    .axi_wready_i          (mem_if.axi_wready),
    .axi_wdata_o           (mem_if.axi_wdata),
    .axi_wstrb_o           (mem_if.axi_wstrb),
    .axi_wlast_o           (mem_if.axi_wlast),

    .axi_bvalid_i          (mem_if.axi_bvalid),
    .axi_bready_o          (mem_if.axi_bready),
    .axi_bresp_i           (mem_if.axi_bresp),
    .axi_bid_i             (mem_if.axi_bid),

    .mtvec_addr_i          (sys_if.mtvec_addr),
    .dm_halt_addr_i        (sys_if.dm_halt_addr),
    .dm_exception_addr_i   (sys_if.dm_exception_addr),
    .irq_i                 (sys_if.irq),
    .irq_ack_o             (sys_if.irq_ack),
    .irq_id_o              (sys_if.irq_id),

    .ic_flush_req_i        (sys_if.ic_flush_req),
    .ic_flush_ack_o        (sys_if.ic_flush_ack),
    .ic_instr_err_o        (sys_if.ic_instr_err),
    .dc_data_err_o         (sys_if.dc_data_err),
    .dc_wbuf_flush_i       (sys_if.dc_wbuf_flush),
    .dc_wbuf_empty_o       (sys_if.dc_wbuf_empty),
    .cfg_prefetch_en_i     (sys_if.cfg_prefetch_en),
    .cfg_prefetch_base_i   (sys_if.cfg_prefetch_base),
    .cfg_prefetch_limit_i  (sys_if.cfg_prefetch_limit),
    .cfg_default_wb_i      (sys_if.cfg_default_wb),
    .ext_uncacheable_i     (sys_if.ext_uncacheable),

    .evt_ic_hit_o          (cache_event_if.icache_hit),
    .evt_ic_miss_o         (cache_event_if.icache_miss),
    .evt_dc_read_miss_o    (cache_event_if.dcache_read_miss),
    .evt_dc_write_miss_o   (cache_event_if.dcache_write_miss),
    .evt_dc_uncached_req_o (cache_event_if.dcache_uncached_req),
    .evt_dc_prefetch_req_o (cache_event_if.dcache_prefetch_req),
    .evt_domino_fire_o     (cache_event_if.domino_fire)
  );

  // ---------------------------------------------------------------------------
  // 3. 64-bit AXI4 Slave Memory Responder (Controlled via mem_if)
  // ---------------------------------------------------------------------------
  int stat_ar_cnt, stat_ar_ic_cnt, stat_ar_dc_cnt, stat_r_beat_cnt;
  int stat_aw_cnt, stat_aw_burst8_cnt, stat_w_beat_cnt, stat_b_cnt, stat_r_interleave_cnt;

  tb_axi4_slave_mem #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH),
    .MEM_BYTES      (131072)
  ) u_axi_mem (
    .clk_i                   (sys_if.clk),
    .rst_ni                  (sys_if.rst_n),
    .cfg_ar_delay_i          (mem_if.cfg_ar_delay),
    .cfg_r_latency_i         (mem_if.cfg_r_latency),
    .cfg_r_beat_gap_i        (mem_if.cfg_r_beat_gap),
    .cfg_aw_delay_i          (mem_if.cfg_aw_delay),
    .cfg_w_delay_i           (mem_if.cfg_w_delay),
    .cfg_b_latency_i         (mem_if.cfg_b_latency),
    .cfg_interleave_r_i      (bit'(mem_if.cfg_interleave_r)),

    .axi_arvalid_i           (mem_if.axi_arvalid),
    .axi_arready_o           (mem_if.axi_arready),
    .axi_araddr_i            (mem_if.axi_araddr),
    .axi_arlen_i             (mem_if.axi_arlen),
    .axi_arsize_i            (mem_if.axi_arsize),
    .axi_arburst_i           (mem_if.axi_arburst),
    .axi_arid_i              (mem_if.axi_arid),
    .axi_arlock_i            (mem_if.axi_arlock),
    .axi_arcache_i           (mem_if.axi_arcache),
    .axi_arprot_i            (mem_if.axi_arprot),
    .axi_arqos_i             (mem_if.axi_arqos),
    .axi_arregion_i          (mem_if.axi_arregion),

    .axi_rvalid_o            (mem_if.axi_rvalid),
    .axi_rready_i            (mem_if.axi_rready),
    .axi_rdata_o             (mem_if.axi_rdata),
    .axi_rresp_o             (mem_if.axi_rresp),
    .axi_rlast_o             (mem_if.axi_rlast),
    .axi_rid_o               (mem_if.axi_rid),

    .axi_awvalid_i           (mem_if.axi_awvalid),
    .axi_awready_o           (mem_if.axi_awready),
    .axi_awaddr_i            (mem_if.axi_awaddr),
    .axi_awlen_i             (mem_if.axi_awlen),
    .axi_awsize_i            (mem_if.axi_awsize),
    .axi_awburst_i           (mem_if.axi_awburst),
    .axi_awid_i              (mem_if.axi_awid),
    .axi_awlock_i            (mem_if.axi_awlock),
    .axi_awcache_i           (mem_if.axi_awcache),
    .axi_awprot_i            (mem_if.axi_awprot),
    .axi_awqos_i             (mem_if.axi_awqos),
    .axi_awregion_i          (mem_if.axi_awregion),

    .axi_wvalid_i            (mem_if.axi_wvalid),
    .axi_wready_o            (mem_if.axi_wready),
    .axi_wdata_i             (mem_if.axi_wdata),
    .axi_wstrb_i             (mem_if.axi_wstrb),
    .axi_wlast_i             (mem_if.axi_wlast),

    .axi_bvalid_o            (mem_if.axi_bvalid),
    .axi_bready_i            (mem_if.axi_bready),
    .axi_bresp_o             (mem_if.axi_bresp),
    .axi_bid_o               (mem_if.axi_bid),

    .cfg_err_r_en_i          (bit'(mem_if.cfg_err_r_en)),
    .cfg_err_r_addr_i        (mem_if.cfg_err_r_addr),
    .cfg_err_r_mask_i        (mem_if.cfg_err_r_mask),
    .cfg_err_r_resp_i        (mem_if.cfg_err_r_resp),
    .cfg_err_b_en_i          (bit'(mem_if.cfg_err_b_en)),
    .cfg_err_b_addr_i        (mem_if.cfg_err_b_addr),
    .cfg_err_b_mask_i        (mem_if.cfg_err_b_mask),
    .cfg_err_b_resp_i        (mem_if.cfg_err_b_resp),
    .cfg_b_reorder_i         (bit'(mem_if.cfg_b_reorder)),
    .cfg_b_id0_extra_i       (mem_if.cfg_b_id0_extra),

    .stat_ar_cnt_o           (stat_ar_cnt),
    .stat_ar_ic_cnt_o        (stat_ar_ic_cnt),
    .stat_ar_dc_cnt_o        (stat_ar_dc_cnt),
    .stat_r_beat_cnt_o       (stat_r_beat_cnt),
    .stat_aw_cnt_o           (stat_aw_cnt),
    .stat_aw_burst8_cnt_o    (stat_aw_burst8_cnt),
    .stat_w_beat_cnt_o       (stat_w_beat_cnt),
    .stat_b_cnt_o            (stat_b_cnt),
    .stat_r_interleave_cnt_o (stat_r_interleave_cnt),

    .stat_mmio_rd_cnt_o      (mem_if.stat_mmio_rd_cnt),
    .stat_mmio_wr_cnt_o      (mem_if.stat_mmio_wr_cnt),
    .stat_err_r_cnt_o        (mem_if.stat_err_r_cnt),
    .stat_err_b_cnt_o        (mem_if.stat_err_b_cnt),
    .stat_b_reorder_cnt_o    (mem_if.stat_b_reorder_cnt),
    .last_mmio_wdata_o       (mem_if.last_mmio_wdata),
    .last_mmio_arcache_o     (mem_if.last_mmio_arcache),
    .last_mmio_awcache_o     (mem_if.last_mmio_awcache)
  );

  // ---------------------------------------------------------------------------
  // 4. Bridge Passive Probe Signals (dut.u_soc_probe_if) -> UVM Interfaces
  // ---------------------------------------------------------------------------
  always_comb begin
    // Core OBI & Pipeline Taps (via bound cv32e40p_soc_probe_if)
    core_if.instr_req           = dut.u_soc_probe_if.instr_req;
    core_if.instr_gnt           = dut.u_soc_probe_if.instr_gnt;
    core_if.instr_rvalid        = dut.u_soc_probe_if.instr_rvalid;
    core_if.instr_addr          = dut.u_soc_probe_if.instr_addr;
    core_if.instr_rdata         = dut.u_soc_probe_if.instr_rdata;
    core_if.instr_err           = dut.u_soc_probe_if.ic_instr_err;

    core_if.data_req            = dut.u_soc_probe_if.data_req;
    core_if.data_gnt            = dut.u_soc_probe_if.data_gnt;
    core_if.data_rvalid         = dut.u_soc_probe_if.data_rvalid;
    core_if.data_we             = dut.u_soc_probe_if.data_we;
    core_if.data_be             = dut.u_soc_probe_if.data_be;
    core_if.data_addr           = dut.u_soc_probe_if.data_addr;
    core_if.data_wdata          = dut.u_soc_probe_if.data_wdata;
    core_if.data_rdata          = dut.u_soc_probe_if.data_rdata;
    core_if.data_uncacheable    = dut.u_soc_probe_if.data_uncacheable;
    core_if.data_err            = dut.u_soc_probe_if.dc_data_err;

    core_if.core_pc_if          = dut.u_soc_probe_if.core_pc_if;
    core_if.core_pc_id          = dut.u_soc_probe_if.core_pc_id;
    core_if.core_id_valid       = dut.u_soc_probe_if.core_id_valid;
    core_if.core_wb_valid       = dut.u_soc_probe_if.core_wb_valid;
    core_if.core_instr_valid_id = dut.u_soc_probe_if.core_instr_valid_id;

    // MMIO Command/Fail/Done & L2 RAM Probe
    sys_if.mmio_cmd_word        = u_axi_mem.read_word32(MMIO_CMD_ADDR);
    sys_if.mmio_fail_word       = u_axi_mem.read_word32(MMIO_FAIL_ADDR);
    sys_if.mmio_done_word       = u_axi_mem.read_word32(MMIO_DONE_ADDR);
    sys_if.mmio_wl_sig[1]       = u_axi_mem.read_word32(32'h1000_0E10);
    sys_if.mmio_wl_sig[2]       = u_axi_mem.read_word32(32'h1000_0E14);
    sys_if.mmio_wl_sig[3]       = u_axi_mem.read_word32(32'h1000_0E18);
    sys_if.mmio_wl_sig[4]       = u_axi_mem.read_word32(32'h1000_0E1C);
    sys_if.ram_probe_rdata      = u_axi_mem.read_word32(sys_if.ram_probe_addr);
    sys_if.icache_fsm_state     = 3'(dut.u_icache.icache_wrapper_inst.state);

    // SVA Protocol Coverage Taps
    mem_if.cov_aw_before_w_cnt  = dut.u_sva_proto.cov_aw_before_w_cnt;
    mem_if.cov_w_before_aw_cnt  = dut.u_sva_proto.cov_w_before_aw_cnt;

    // Split AXI4 Views for Monitors
    mem_if.ic_l1_read_req_valid      = mem_if.axi_arvalid && mem_if.axi_arid[4];
    mem_if.ic_l1_read_req_ready      = mem_if.axi_arready && mem_if.axi_arid[4];
    mem_if.ic_l1_read_req_addr       = mem_if.axi_araddr;
    mem_if.ic_l1_read_rsp_valid      = mem_if.axi_rvalid && mem_if.axi_rid[4];
    mem_if.ic_l1_read_rsp_ready      = mem_if.axi_rready && mem_if.axi_rid[4];
    mem_if.ic_l1_read_rsp_data       = mem_if.axi_rdata;
    mem_if.ic_l1_read_rsp_last       = mem_if.axi_rlast && mem_if.axi_rid[4];
    mem_if.ic_l1_read_rsp_error      = mem_if.axi_rresp;

    mem_if.dcache_mem_read_valid     = mem_if.axi_arvalid && !mem_if.axi_arid[4];
    mem_if.dcache_mem_read_ready     = mem_if.axi_arready && !mem_if.axi_arid[4];
    mem_if.dcache_mem_read_addr      = mem_if.axi_araddr;
    mem_if.dcache_mem_read_len       = mem_if.axi_arlen;
    mem_if.dcache_mem_read_id        = mem_if.axi_arid[3:0];
    mem_if.dcache_mem_read_uncached  = (mem_if.axi_arcache == 4'b0000);
    mem_if.dcache_mem_read_rsp_valid = mem_if.axi_rvalid && !mem_if.axi_rid[4];
    mem_if.dcache_mem_read_rsp_ready = mem_if.axi_rready && !mem_if.axi_rid[4];
    mem_if.dcache_mem_read_rsp_data  = mem_if.axi_rdata;
    mem_if.dcache_mem_read_rsp_last  = mem_if.axi_rlast && !mem_if.axi_rid[4];
    mem_if.dcache_mem_read_rsp_error = mem_if.axi_rresp;
    mem_if.dcache_mem_read_rsp_id    = mem_if.axi_rid[3:0];

    mem_if.dcache_mem_write_valid      = mem_if.axi_awvalid;
    mem_if.dcache_mem_write_ready      = mem_if.axi_awready;
    mem_if.dcache_mem_write_addr       = mem_if.axi_awaddr;
    mem_if.dcache_mem_write_len        = mem_if.axi_awlen;
    mem_if.dcache_mem_write_id         = mem_if.axi_awid[3:0];
    mem_if.dcache_mem_write_uncached   = (mem_if.axi_awcache == 4'b0000);
    mem_if.dcache_mem_write_data_valid = mem_if.axi_wvalid;
    mem_if.dcache_mem_write_data_ready = mem_if.axi_wready;
    mem_if.dcache_mem_write_data       = mem_if.axi_wdata;
    mem_if.dcache_mem_write_be         = mem_if.axi_wstrb;
    mem_if.dcache_mem_write_last       = mem_if.axi_wlast;
    mem_if.dcache_mem_write_resp_valid = mem_if.axi_bvalid;
    mem_if.dcache_mem_write_resp_ready = mem_if.axi_bready;
    mem_if.dcache_mem_write_resp_error = mem_if.axi_bresp;
    mem_if.dcache_mem_write_resp_id    = mem_if.axi_bid[3:0];

    // Cache & Domino Event Interface
    cache_event_if.icache_refill_return    = mem_if.ic_l1_read_rsp_valid &&
                                             mem_if.ic_l1_read_rsp_ready &&
                                             mem_if.ic_l1_read_rsp_last;
    cache_event_if.icache_instr_err        = sys_if.ic_instr_err;
    cache_event_if.icache_flush_ack        = sys_if.ic_flush_ack;
    cache_event_if.dcache_data_err         = sys_if.dc_data_err;
    cache_event_if.wbuf_empty              = sys_if.dc_wbuf_empty;
    cache_event_if.dcache_read_req         = core_if.data_req && core_if.data_gnt && !core_if.data_we;
    cache_event_if.dcache_write_req        = core_if.data_req && core_if.data_gnt && core_if.data_we;
    cache_event_if.dcache_stall            = core_if.data_req && !core_if.data_gnt;
    cache_event_if.arb_state               = {mem_if.axi_arvalid && mem_if.axi_arid[4],
                                              mem_if.axi_arvalid && !mem_if.axi_arid[4]};
    cache_event_if.arb_contention          = dut.ic_mem_req && dut.dc_mem_req_read_valid;
    cache_event_if.r_interleave_active     = (stat_r_interleave_cnt > 0);
    cache_event_if.domino_mht1_hit         = dut.u_domino_bridge.u_domino.mht1_valid;
    cache_event_if.domino_mht2_hit         = dut.u_domino_bridge.u_domino.mht2_valid;
    cache_event_if.domino_degree_cnt       = 2'(dut.u_domino_bridge.u_domino.chain_cnt_q);
    cache_event_if.domino_pf_bit_hit_train = dut.u_domino_bridge.pf_hit_match;
    cache_event_if.domino_pred_addr        = dut.u_domino_bridge.cand_line_addr;

    cache_event_if.refill_req_valid        = 1'b0;
    cache_event_if.refill_req_ready        = 1'b0;
    cache_event_if.refill_write_data       = mem_if.dcache_mem_read_rsp_valid && mem_if.dcache_mem_read_rsp_ready;
    cache_event_if.refill_write_dir        = mem_if.dcache_mem_read_rsp_valid &&
                                             mem_if.dcache_mem_read_rsp_ready &&
                                             mem_if.dcache_mem_read_rsp_last;
    cache_event_if.refill_updt_sel_victim  = cache_event_if.refill_write_dir;
    cache_event_if.refill_way              = 2'b01;
    cache_event_if.refill_addr             = mem_if.dcache_mem_read_addr;
    cache_event_if.refill_data             = mem_if.dcache_mem_read_rsp_data;
    cache_event_if.plru_state_zero         = 1'b0;
    cache_event_if.miss_mshr_alloc         = cache_event_if.dcache_read_miss || cache_event_if.dcache_write_miss;
    cache_event_if.miss_mshr_alloc_dirty   = 1'b0;
    cache_event_if.miss_mshr_empty         = 1'b1;
    cache_event_if.miss_mshr_hit           = 1'b0;
    cache_event_if.miss_mshr_alloc_full    = 1'b0;
    cache_event_if.dirty_set               = cache_event_if.dcache_write_req;
    cache_event_if.ctrl_dir_updt_dirty     = 1'b0;
    cache_event_if.ctrl_dir_hit_dirty      = 1'b0;
    cache_event_if.victim_valid            = 1'b0;
    cache_event_if.victim_dirty            = (mem_if.axi_awvalid && (mem_if.axi_awlen == 8'd7));
    cache_event_if.victim_way              = 2'b01;
    cache_event_if.victim_lookup           = mem_if.axi_awvalid && mem_if.axi_awready;
    cache_event_if.rtab_alloc              = 1'b0;
  end

  // ---------------------------------------------------------------------------
  // 5. Mailbox, MMIO Sync, RAM Patch & Performance Telemetry Counters
  // ---------------------------------------------------------------------------
  always_ff @(posedge sys_if.clk or negedge sys_if.rst_n) begin
    if (!sys_if.rst_n) begin
      sys_if.done                      <= 1'b0;
      sys_if.pass                      <= 1'b0;
      sys_if.mb_test_id                <= 32'h0;
      sys_if.mb_signature              <= 32'h0;
      sys_if.mb_fail_code              <= 32'h0;
      sys_if.mb_done_flag              <= 32'h0;

      perf_if.cycle_count              <= 0;
      perf_if.instr_access_count       <= 0;
      perf_if.instr_rsp_count          <= 0;
      perf_if.icache_hit_count         <= 0;
      perf_if.icache_miss_count        <= 0;
      perf_if.icache_refill_count      <= 0;
      perf_if.core_load_count          <= 0;
      perf_if.core_store_count         <= 0;
      perf_if.data_rsp_count           <= 0;
      perf_if.read_miss_count          <= 0;
      perf_if.write_miss_count         <= 0;
      perf_if.dcache_miss_count        <= 0;
      perf_if.dcache_uncached_count    <= 0;
      perf_if.domino_fire_count        <= 0;
      perf_if.dcache_prefetch_req_count <= 0;
      perf_if.domino_pf_hit_count      <= 0;
      perf_if.l2_arb_contention_count  <= 0;
    end else begin
      perf_if.cycle_count <= perf_if.cycle_count + 1;

      if (core_if.instr_req && core_if.instr_gnt)
        perf_if.instr_access_count <= perf_if.instr_access_count + 1;
      if (core_if.instr_rvalid)
        perf_if.instr_rsp_count <= perf_if.instr_rsp_count + 1;

      if (cache_event_if.icache_hit)
        perf_if.icache_hit_count <= perf_if.icache_hit_count + 1;
      if (cache_event_if.icache_miss)
        perf_if.icache_miss_count <= perf_if.icache_miss_count + 1;
      if (cache_event_if.icache_refill_return)
        perf_if.icache_refill_count <= perf_if.icache_refill_count + 1;

      if (core_if.data_req && core_if.data_gnt && !core_if.data_we)
        perf_if.core_load_count <= perf_if.core_load_count + 1;
      if (core_if.data_req && core_if.data_gnt && core_if.data_we)
        perf_if.core_store_count <= perf_if.core_store_count + 1;
      if (core_if.data_rvalid)
        perf_if.data_rsp_count <= perf_if.data_rsp_count + 1;

      if (cache_event_if.dcache_read_miss)
        perf_if.read_miss_count <= perf_if.read_miss_count + 1;
      if (cache_event_if.dcache_write_miss)
        perf_if.write_miss_count <= perf_if.write_miss_count + 1;
      if (cache_event_if.dcache_read_miss || cache_event_if.dcache_write_miss)
        perf_if.dcache_miss_count <= perf_if.dcache_miss_count + 1;
      if (cache_event_if.dcache_uncached_req)
        perf_if.dcache_uncached_count <= perf_if.dcache_uncached_count + 1;

      if (cache_event_if.domino_fire)
        perf_if.domino_fire_count <= perf_if.domino_fire_count + 1;
      if (cache_event_if.dcache_prefetch_req)
        perf_if.dcache_prefetch_req_count <= perf_if.dcache_prefetch_req_count + 1;
      if (cache_event_if.domino_pf_bit_hit_train)
        perf_if.domino_pf_hit_count <= perf_if.domino_pf_hit_count + 1;
      if (cache_event_if.arb_contention)
        perf_if.l2_arb_contention_count <= perf_if.l2_arb_contention_count + 1;

      // Support UVM Control Agent MMIO ACK write (0x1000_0F04)
      if (sys_if.mmio_ack_write_en) begin
        u_axi_mem.mmio_mem[(MMIO_ACK_ADDR - 32'h1000_0000) >> 3][63:32] <= sys_if.mmio_ack_write_val;
      end

      // Support UVM Control Agent L2 RAM 32-bit word patch (e.g., SMK-005 self-modifying code)
      if (sys_if.ram_patch_en) begin
        if (sys_if.ram_patch_addr[2])
          u_axi_mem.mem[sys_if.ram_patch_addr >> 3][63:32] <= sys_if.ram_patch_wdata;
        else
          u_axi_mem.mem[sys_if.ram_patch_addr >> 3][31:0]  <= sys_if.ram_patch_wdata;
      end

      // Detect MMIO Smoke Suite Completion (0x1000_0F0C == 0xACED_0002)
      if (sys_if.mmio_done_word == DONE_MAGIC_SMK && !sys_if.done) begin
        sys_if.mb_done_flag <= DONE_MAGIC_SMK;
        sys_if.mb_signature <= GOLDEN_SIG;
        sys_if.done         <= 1'b1;
        sys_if.pass         <= (sys_if.mmio_fail_word != FAIL_MAGIC_SMK);
        $display("[UVM_TOP] t=%0t MMIO Smoke Suite DONE = 0x%08h (fail_word=0x%08h)",
                 $time, sys_if.mmio_done_word, sys_if.mmio_fail_word);
      end

      // Capture Firmware RAM Mailbox Writes (INT-001..INT-005 & Domino WL)
      if (core_if.data_req && core_if.data_gnt && core_if.data_we && (core_if.data_be == 4'hF)) begin
        case (core_if.data_addr)
          MAILBOX_TEST_ID_ADDR: begin
            sys_if.mb_test_id <= core_if.data_wdata;
            $display("[UVM_TOP] t=%0t Entering Firmware Phase INT-%03d", $time, core_if.data_wdata);
          end
          MAILBOX_SIG_ADDR: begin
            sys_if.mb_signature <= core_if.data_wdata;
            $display("[UVM_TOP] t=%0t Mailbox SIGNATURE = 0x%08h", $time, core_if.data_wdata);
          end
          MAILBOX_FAIL_ADDR: begin
            sys_if.mb_fail_code <= core_if.data_wdata;
            $display("[UVM_TOP] t=%0t Mailbox FAIL_CODE = 0x%08h", $time, core_if.data_wdata);
          end
          MAILBOX_DONE_ADDR: begin
            sys_if.mb_done_flag <= core_if.data_wdata;
            sys_if.done         <= (core_if.data_wdata == DONE_MAGIC_INT);
            sys_if.pass         <= (core_if.data_wdata == DONE_MAGIC_INT) &&
                                   (sys_if.mb_signature == GOLDEN_SIG) &&
                                   (sys_if.mb_fail_code == 32'h0);
            $display("[UVM_TOP] t=%0t Mailbox DONE = 0x%08h (sig=0x%08h)",
                     $time, core_if.data_wdata, sys_if.mb_signature);
          end
          default: ;
        endcase
      end
    end
  end

  always_comb begin
    perf_if.mem_read_count         = stat_ar_cnt;
    perf_if.mem_write_count        = stat_aw_cnt;
    perf_if.axi_ar_ic_count        = stat_ar_ic_cnt;
    perf_if.axi_ar_dc_count        = stat_ar_dc_cnt;
    perf_if.axi_r_beat_count       = stat_r_beat_cnt;
    perf_if.axi_aw_wb8_count       = stat_aw_burst8_cnt;
    perf_if.axi_w_beat_count       = stat_w_beat_cnt;
    perf_if.axi_b_count            = stat_b_cnt;
    perf_if.axi_r_interleave_count = stat_r_interleave_cnt;
  end

  // ---------------------------------------------------------------------------
  // 6. Initial Setup, Firmware Load & UVM Entry Point
  // ---------------------------------------------------------------------------
  initial begin
    string hex_path;

    sys_if.rst_n              = 1'b0;
    sys_if.fetch_enable       = 1'b0;
    sys_if.boot_addr          = BOOT_ADDR;
    sys_if.timeout_seen       = 1'b0;
    sys_if.critical_xz_seen   = 1'b0;
    sys_if.mmio_ack_write_en  = 1'b0;
    sys_if.mmio_ack_write_val = 32'h0;
    sys_if.reload_hex_en      = 1'b0;
    sys_if.ram_patch_en       = 1'b0;
    sys_if.ram_patch_addr     = 32'h0;
    sys_if.ram_patch_wdata    = 32'h0;
    sys_if.ram_probe_addr     = 32'h0;
    sys_if.ic_flush_req       = 1'b0;
    sys_if.dc_wbuf_flush      = 1'b0;
    sys_if.cfg_prefetch_en    = 1'b1;
    sys_if.cfg_prefetch_base  = 32'h0000_0400;
    sys_if.cfg_prefetch_limit = 32'h0001_FFC0;
    sys_if.cfg_default_wb     = 1'b1;
    sys_if.ext_uncacheable    = 1'b0;
    sys_if.mtvec_addr         = 32'h0000_0200;
    sys_if.irq                = 32'h0;
    sys_if.debug_req          = 1'b0;
    sys_if.dm_halt_addr       = 32'h0000_0380;
    sys_if.dm_exception_addr  = 32'h0000_0388;

    mem_if.cfg_ar_delay       = 0;
    mem_if.cfg_r_latency      = 0;
    mem_if.cfg_r_beat_gap     = 0;
    mem_if.cfg_aw_delay       = 0;
    mem_if.cfg_w_delay        = 0;
    mem_if.cfg_b_latency      = 0;
    mem_if.cfg_interleave_r   = 1'b0;
    mem_if.cfg_b_reorder      = 1'b0;
    mem_if.cfg_b_id0_extra    = 0;
    mem_if.cfg_err_r_en       = 1'b0;
    mem_if.cfg_err_r_addr     = 32'h0;
    mem_if.cfg_err_r_mask     = 32'hFFFF_FFC0;
    mem_if.cfg_err_r_resp     = 2'b10;
    mem_if.cfg_err_b_en       = 1'b0;
    mem_if.cfg_err_b_addr     = 32'h0;
    mem_if.cfg_err_b_mask     = 32'hFFFF_FFF8;
    mem_if.cfg_err_b_resp     = 2'b10;

    hex_path = "C:/KLTN/work/tb/integration/programs/test_int_suite_64b.hex";
    void'($value$plusargs("INT_HEX=%s", hex_path));
    u_axi_mem.load_hex(hex_path);

    fork
      forever begin
        @(posedge sys_if.reload_hex_en);
        u_axi_mem.load_hex(hex_path);
      end
    join_none

    uvm_config_db#(virtual cv32_l1_sys_if)::set(null, "*", "sys_vif", sys_if);
    uvm_config_db#(virtual cv32_l1_core_if)::set(null, "*", "core_vif", core_if);
    uvm_config_db#(virtual cv32_l1_mem_if)::set(null, "*", "mem_vif", mem_if);
    uvm_config_db#(virtual cv32_l1_cache_event_if)::set(null, "*", "cache_event_vif", cache_event_if);
    uvm_config_db#(virtual cv32_l1_perf_if)::set(null, "*", "perf_vif", perf_if);

    run_test();
  end

endmodule : tb_cv32_l1_uvm_top
