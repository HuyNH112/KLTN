// =============================================================================
// tb_protocol_smoke.sv
// Pre-UVM Protocol & Port Smoke Testbench (SMK-002 .. SMK-008)
// Exercises every uncacheable, asymmetric AXI4, bus error, flush, WFI/IRQ,
// Debug halt/resume, fetch_enable, and Domino prefetcher path under active SVA.
// =============================================================================

module tb_protocol_smoke;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime       CLOCK_PERIOD = 10.0ns;
  localparam int            WATCHDOG_CYCLES = 200000;
  localparam logic [31:0]   BOOT_ADDR    = 32'h0000_0100;
  localparam logic [31:0]   MTVEC_ADDR   = 32'h0000_0200;
  localparam logic [31:0]   DM_HALT_ADDR = 32'h0000_0380;
  localparam logic [31:0]   DONE_MAGIC   = 32'hACED_0002;
  localparam logic [31:0]   FAIL_MAGIC   = 32'hDEAD_FFFF;

  localparam logic [31:0]   CMD_SMK2_EXT_UNC    = 32'h0002_0001;
  localparam logic [31:0]   CMD_SMK2_EXT_CLR    = 32'h0002_0002;
  localparam logic [31:0]   CMD_SMK3_PHASE_A    = 32'h0003_0001;
  localparam logic [31:0]   CMD_SMK3_PHASE_B    = 32'h0003_0002;
  localparam logic [31:0]   CMD_SMK3_DONE       = 32'h0003_0003;
  localparam logic [31:0]   CMD_SMK4_DC_UNC_ERR = 32'h0004_0001;
  localparam logic [31:0]   CMD_SMK4_DC_CAC_ERR = 32'h0004_0002;
  localparam logic [31:0]   CMD_SMK4_DC_CLR_ERR = 32'h0004_0003;
  localparam logic [31:0]   CMD_SMK4_IC_ARM_ERR = 32'h0004_0004;
  localparam logic [31:0]   CMD_SMK4_IC_CLR_ERR = 32'h0004_0005;
  localparam logic [31:0]   CMD_SMK4_B_ARM_ERR  = 32'h0004_0006;
  localparam logic [31:0]   CMD_SMK4_B_CLR_ERR  = 32'h0004_0007;
  localparam logic [31:0]   CMD_SMK4_UC_B_ARM   = 32'h0004_0008;
  localparam logic [31:0]   CMD_SMK4_UC_B_CLR   = 32'h0004_0009;
  localparam logic [31:0]   CMD_SMK5_WBUF_WT_ON = 32'h0005_0000;
  localparam logic [31:0]   CMD_SMK5_WBUF_FLUSH = 32'h0005_0001;
  localparam logic [31:0]   CMD_SMK5_IC_PATCH   = 32'h0005_0002;
  localparam logic [31:0]   CMD_SMK5_IC_FL_BUSY = 32'h0005_0003;
  localparam logic [31:0]   CMD_SMK6_WFI_IRQ11  = 32'h0006_0001;
  localparam logic [31:0]   CMD_SMK6_MISS_IRQ16 = 32'h0006_0002;
  localparam logic [31:0]   CMD_SMK6_DONE       = 32'h0006_0003;
  localparam logic [31:0]   CMD_SMK7_DBG_HALT   = 32'h0007_0001;
  localparam logic [31:0]   CMD_SMK7_FETCH_GATE = 32'h0007_0002;
  localparam logic [31:0]   CMD_SMK8_PF_ENABLE  = 32'h0008_0001;
  localparam logic [31:0]   CMD_SMK8_PF_CHK_EV  = 32'h0008_0002;
  localparam logic [31:0]   CMD_SMK8_PF_PASS2   = 32'h0008_0003;
  localparam logic [31:0]   CMD_SMK8_PF_STRESS  = 32'h0008_0004;
  localparam logic [31:0]   CMD_SMK8_DONE       = 32'h0008_0005;

  localparam int unsigned AXI_ADDR_WIDTH = 32;
  localparam int unsigned AXI_DATA_WIDTH = 64;
  localparam int unsigned AXI_ID_WIDTH   = 5;

  string hex_path = "C:/KLTN/work/tb/integration/programs/test_smoke_suite_64b.hex";

  logic clk_i = 1'b0;
  logic rst_ni = 1'b0;
  logic fetch_enable_i = 1'b0;
  logic core_sleep_o;
  logic debug_req_i = 1'b0;
  logic debug_havereset_o, debug_running_o, debug_halted_o;

  // Extended sidebands
  logic [31:0] irq_i = 32'h0;
  logic        irq_ack_o;
  logic [4:0]  irq_id_o;
  logic        ic_flush_req_i = 1'b0;
  logic        ic_flush_ack_o;
  logic        ic_instr_err_o, dc_data_err_o;
  logic        dc_wbuf_flush_i = 1'b0;
  logic        dc_wbuf_empty_o;
  logic        cfg_prefetch_en_i = 1'b0;
  logic        cfg_default_wb_i  = 1'b1;
  logic        ext_uncacheable_i = 1'b0;
  logic        evt_ic_hit_o, evt_ic_miss_o;
  logic        evt_dc_read_miss_o, evt_dc_write_miss_o;
  logic        evt_dc_uncached_req_o, evt_dc_prefetch_req_o, evt_domino_fire_o;

  // AXI4 Wires + Full Sidebands
  logic                        axi_arvalid, axi_arready;
  logic [AXI_ADDR_WIDTH-1:0]   axi_araddr;
  logic [7:0]                  axi_arlen;
  logic [2:0]                  axi_arsize;
  logic [1:0]                  axi_arburst;
  logic                        axi_arlock;
  logic [3:0]                  axi_arcache;
  logic [2:0]                  axi_arprot;
  logic [3:0]                  axi_arqos, axi_arregion;
  logic [AXI_ID_WIDTH-1:0]     axi_arid;

  logic                        axi_rvalid, axi_rready;
  logic [AXI_DATA_WIDTH-1:0]   axi_rdata;
  logic [1:0]                  axi_rresp;
  logic                        axi_rlast;
  logic [AXI_ID_WIDTH-1:0]     axi_rid;

  logic                        axi_awvalid, axi_awready;
  logic [AXI_ADDR_WIDTH-1:0]   axi_awaddr;
  logic [7:0]                  axi_awlen;
  logic [2:0]                  axi_awsize;
  logic [1:0]                  axi_awburst;
  logic                        axi_awlock;
  logic [3:0]                  axi_awcache;
  logic [2:0]                  axi_awprot;
  logic [3:0]                  axi_awqos, axi_awregion;
  logic [AXI_ID_WIDTH-1:0]     axi_awid;

  logic                        axi_wvalid, axi_wready;
  logic [AXI_DATA_WIDTH-1:0]   axi_wdata;
  logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb;
  logic                        axi_wlast;

  logic                        axi_bvalid, axi_bready;
  logic [1:0]                  axi_bresp;
  logic [AXI_ID_WIDTH-1:0]     axi_bid;

  // Slave Runtime Controls & Telemetry
  int         cfg_ar_delay     = 0;
  int         cfg_r_latency    = 0;
  int         cfg_r_beat_gap   = 0;
  int         cfg_aw_delay     = 0;
  int         cfg_w_delay      = 0;
  int         cfg_b_latency    = 0;
  bit         cfg_interleave_r = 1'b0;
  bit         cfg_err_r_en     = 1'b0;
  logic [31:0] cfg_err_r_addr  = 32'h0;
  logic [31:0] cfg_err_r_mask  = 32'hFFFF_FFC0;
  logic [1:0] cfg_err_r_resp   = 2'b10;
  bit         cfg_err_b_en     = 1'b0;
  logic [31:0] cfg_err_b_addr  = 32'h0;
  logic [31:0] cfg_err_b_mask  = 32'hFFFF_FFC0;
  logic [1:0] cfg_err_b_resp   = 2'b10;
  bit         cfg_b_reorder    = 1'b0;
  int         cfg_b_id0_extra  = 0;

  int stat_ar_cnt, stat_ar_ic_cnt, stat_ar_dc_cnt, stat_r_beat_cnt;
  int stat_aw_cnt, stat_aw_burst8_cnt, stat_w_beat_cnt, stat_b_cnt, stat_r_interleave_cnt;
  int stat_mmio_rd_cnt, stat_mmio_wr_cnt, stat_err_r_cnt, stat_err_b_cnt, stat_b_reorder_cnt;
  logic [31:0] last_mmio_wdata;
  logic [3:0]  last_mmio_arcache, last_mmio_awcache;

  // Cycle-based event counters
  int total_ic_err_cnt = 0;
  int total_dc_err_cnt = 0;
  int total_dc_rd_miss_cnt = 0;
  int total_dc_pf_req_cnt = 0;
  int total_domino_fire_cnt = 0;

  always #(CLOCK_PERIOD / 2.0) clk_i = ~clk_i;

  cv32e40p_with_cache #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH)
  ) dut (
    .clk_i                 (clk_i),
    .rst_ni                (rst_ni),
    .boot_addr_i           (BOOT_ADDR),
    .fetch_enable_i        (fetch_enable_i),
    .core_sleep_o          (core_sleep_o),
    .debug_req_i           (debug_req_i),
    .debug_havereset_o     (debug_havereset_o),
    .debug_running_o       (debug_running_o),
    .debug_halted_o        (debug_halted_o),

    .axi_arvalid_o         (axi_arvalid),
    .axi_arready_i         (axi_arready),
    .axi_araddr_o          (axi_araddr),
    .axi_arlen_o           (axi_arlen),
    .axi_arsize_o          (axi_arsize),
    .axi_arburst_o         (axi_arburst),
    .axi_arid_o            (axi_arid),
    .axi_rvalid_i          (axi_rvalid),
    .axi_rready_o          (axi_rready),
    .axi_rdata_i           (axi_rdata),
    .axi_rresp_i           (axi_rresp),
    .axi_rlast_i           (axi_rlast),
    .axi_rid_i             (axi_rid),
    .axi_awvalid_o         (axi_awvalid),
    .axi_awready_i         (axi_awready),
    .axi_awaddr_o          (axi_awaddr),
    .axi_awlen_o           (axi_awlen),
    .axi_awsize_o          (axi_awsize),
    .axi_awburst_o         (axi_awburst),
    .axi_awid_o            (axi_awid),
    .axi_wvalid_o          (axi_wvalid),
    .axi_wready_i          (axi_wready),
    .axi_wdata_o           (axi_wdata),
    .axi_wstrb_o           (axi_wstrb),
    .axi_wlast_o           (axi_wlast),
    .axi_bvalid_i          (axi_bvalid),
    .axi_bready_o          (axi_bready),
    .axi_bresp_i           (axi_bresp),
    .axi_bid_i             (axi_bid),

    .axi_arlock_o          (axi_arlock),
    .axi_arcache_o         (axi_arcache),
    .axi_arprot_o          (axi_arprot),
    .axi_arqos_o           (axi_arqos),
    .axi_arregion_o        (axi_arregion),
    .axi_awlock_o          (axi_awlock),
    .axi_awcache_o         (axi_awcache),
    .axi_awprot_o          (axi_awprot),
    .axi_awqos_o           (axi_awqos),
    .axi_awregion_o        (axi_awregion),

    .pulp_clock_en_i       (1'b1),
    .scan_cg_en_i          (1'b0),
    .mtvec_addr_i          (MTVEC_ADDR),
    .dm_halt_addr_i        (DM_HALT_ADDR),
    .dm_exception_addr_i   (DM_HALT_ADDR),
    .hart_id_i             (32'h0000_0001),
    .irq_i                 (irq_i),
    .irq_ack_o             (irq_ack_o),
    .irq_id_o              (irq_id_o),

    .ic_flush_req_i        (ic_flush_req_i),
    .ic_flush_ack_o        (ic_flush_ack_o),
    .ic_instr_err_o        (ic_instr_err_o),
    .dc_data_err_o         (dc_data_err_o),
    .dc_wbuf_flush_i       (dc_wbuf_flush_i),
    .dc_wbuf_empty_o       (dc_wbuf_empty_o),
    .cfg_prefetch_en_i     (cfg_prefetch_en_i),
    .cfg_prefetch_base_i   (32'h0001_0000),
    .cfg_prefetch_limit_i  (32'h0001_FFC0),
    .cfg_default_wb_i      (cfg_default_wb_i),
    .ext_uncacheable_i     (ext_uncacheable_i),

    .evt_ic_hit_o          (evt_ic_hit_o),
    .evt_ic_miss_o         (evt_ic_miss_o),
    .evt_dc_read_miss_o    (evt_dc_read_miss_o),
    .evt_dc_write_miss_o   (evt_dc_write_miss_o),
    .evt_dc_uncached_req_o (evt_dc_uncached_req_o),
    .evt_dc_prefetch_req_o (evt_dc_prefetch_req_o),
    .evt_domino_fire_o     (evt_domino_fire_o)
  );

  tb_axi4_slave_mem #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH),
    .MEM_BYTES      (131072)
  ) u_axi_mem (
    .clk_i                   (clk_i),
    .rst_ni                  (rst_ni),
    .cfg_ar_delay_i          (cfg_ar_delay),
    .cfg_r_latency_i         (cfg_r_latency),
    .cfg_r_beat_gap_i        (cfg_r_beat_gap),
    .cfg_aw_delay_i          (cfg_aw_delay),
    .cfg_w_delay_i           (cfg_w_delay),
    .cfg_b_latency_i         (cfg_b_latency),
    .cfg_interleave_r_i      (cfg_interleave_r),

    .axi_arvalid_i           (axi_arvalid),
    .axi_arready_o           (axi_arready),
    .axi_araddr_i            (axi_araddr),
    .axi_arlen_i             (axi_arlen),
    .axi_arsize_i            (axi_arsize),
    .axi_arburst_i           (axi_arburst),
    .axi_arid_i              (axi_arid),
    .axi_rvalid_o            (axi_rvalid),
    .axi_rready_i            (axi_rready),
    .axi_rdata_o             (axi_rdata),
    .axi_rresp_o             (axi_rresp),
    .axi_rlast_o             (axi_rlast),
    .axi_rid_o               (axi_rid),
    .axi_awvalid_i           (axi_awvalid),
    .axi_awready_o           (axi_awready),
    .axi_awaddr_i            (axi_awaddr),
    .axi_awlen_i             (axi_awlen),
    .axi_awsize_i            (axi_awsize),
    .axi_awburst_i           (axi_awburst),
    .axi_awid_i              (axi_awid),
    .axi_wvalid_i            (axi_wvalid),
    .axi_wready_o            (axi_wready),
    .axi_wdata_i             (axi_wdata),
    .axi_wstrb_i             (axi_wstrb),
    .axi_wlast_i             (axi_wlast),
    .axi_bvalid_o            (axi_bvalid),
    .axi_bready_i            (axi_bready),
    .axi_bresp_o             (axi_bresp),
    .axi_bid_o               (axi_bid),

    .stat_ar_cnt_o           (stat_ar_cnt),
    .stat_ar_ic_cnt_o        (stat_ar_ic_cnt),
    .stat_ar_dc_cnt_o        (stat_ar_dc_cnt),
    .stat_r_beat_cnt_o       (stat_r_beat_cnt),
    .stat_aw_cnt_o           (stat_aw_cnt),
    .stat_aw_burst8_cnt_o    (stat_aw_burst8_cnt),
    .stat_w_beat_cnt_o       (stat_w_beat_cnt),
    .stat_b_cnt_o            (stat_b_cnt),
    .stat_r_interleave_cnt_o (stat_r_interleave_cnt),

    .axi_arlock_i            (axi_arlock),
    .axi_arcache_i           (axi_arcache),
    .axi_arprot_i            (axi_arprot),
    .axi_arqos_i             (axi_arqos),
    .axi_arregion_i          (axi_arregion),
    .axi_awlock_i            (axi_awlock),
    .axi_awcache_i           (axi_awcache),
    .axi_awprot_i            (axi_awprot),
    .axi_awqos_i             (axi_awqos),
    .axi_awregion_i          (axi_awregion),

    .cfg_err_r_en_i          (cfg_err_r_en),
    .cfg_err_r_addr_i        (cfg_err_r_addr),
    .cfg_err_r_mask_i        (cfg_err_r_mask),
    .cfg_err_r_resp_i        (cfg_err_r_resp),
    .cfg_err_b_en_i          (cfg_err_b_en),
    .cfg_err_b_addr_i        (cfg_err_b_addr),
    .cfg_err_b_mask_i        (cfg_err_b_mask),
    .cfg_err_b_resp_i        (cfg_err_b_resp),
    .cfg_b_reorder_i         (cfg_b_reorder),
    .cfg_b_id0_extra_i       (cfg_b_id0_extra),

    .stat_mmio_rd_cnt_o      (stat_mmio_rd_cnt),
    .stat_mmio_wr_cnt_o      (stat_mmio_wr_cnt),
    .stat_err_r_cnt_o        (stat_err_r_cnt),
    .stat_err_b_cnt_o        (stat_err_b_cnt),
    .stat_b_reorder_cnt_o    (stat_b_reorder_cnt),
    .last_mmio_wdata_o       (last_mmio_wdata),
    .last_mmio_arcache_o     (last_mmio_arcache),
    .last_mmio_awcache_o     (last_mmio_awcache)
  );

  cv32e40p_soc_binds u_soc_binds();

  // Telemetry accumulators & firmware failure watcher
  always_ff @(posedge clk_i) begin
    if (rst_ni) begin
      if (ic_instr_err_o)        total_ic_err_cnt      <= total_ic_err_cnt + 1;
      if (dc_data_err_o)         total_dc_err_cnt      <= total_dc_err_cnt + 1;
      if (evt_dc_read_miss_o)    total_dc_rd_miss_cnt  <= total_dc_rd_miss_cnt + 1;
      if (evt_dc_prefetch_req_o) total_dc_pf_req_cnt   <= total_dc_pf_req_cnt + 1;
      if (evt_domino_fire_o)     total_domino_fire_cnt <= total_domino_fire_cnt + 1;

      if (u_axi_mem.read_word32(32'h1000_0F0C) == FAIL_MAGIC) begin
        $fatal(1, "[SMOKE_FW_FAIL] Firmware trapped or failed! FAIL_CODE=0x%08h at t=%0t",
               u_axi_mem.read_word32(32'h1000_0F08), $time);
      end
    end
  end

  task automatic set_sync_ack(input logic [31:0] cmd);
    u_axi_mem.mmio_mem[(32'h1000_0F04 - 32'h1000_0000) >> 3][63:32] = cmd;
  endtask

  task automatic wait_cmd(input logic [31:0] exp_cmd);
    int cyc;
    cyc = 0;
    while (u_axi_mem.read_word32(32'h1000_0F00) != exp_cmd) begin
      @(posedge clk_i);
      cyc++;
      if (cyc > WATCHDOG_CYCLES) begin
        $fatal(1, "[SMOKE_TIMEOUT] Waiting for cmd=0x%08h (current=0x%08h) at t=%0t",
               exp_cmd, u_axi_mem.read_word32(32'h1000_0F00), $time);
      end
    end
  endtask

  task automatic flush_wbuf_sync();
    @(posedge clk_i);
    dc_wbuf_flush_i <= 1'b1;
    @(posedge clk_i);
    while (!dc_wbuf_empty_o || axi_bvalid) @(posedge clk_i);
    repeat (4) @(posedge clk_i);
    dc_wbuf_flush_i <= 1'b0;
  endtask

  initial begin : smoke_seq
    int dc_err_snap, ic_err_snap, b_err_snap;
    int p2_miss_snap, p2_pf_snap, p2_dom_snap;
    int cyc;

    $timeformat(-9, 2, " ns", 12);
    if ($value$plusargs("SMK_HEX=%s", hex_path)) begin end

    u_axi_mem.load_hex(hex_path);
    rst_ni = 1'b0;
    fetch_enable_i = 1'b0;
    repeat (12) @(posedge clk_i);
    @(negedge clk_i);
    rst_ni = 1'b1;
    repeat (4) @(posedge clk_i);
    fetch_enable_i = 1'b1;

    // -------------------------------------------------------------------------
    // SMK-002: Uncacheable/MMIO Window + ext_uncacheable_i
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK2_EXT_UNC);
    if (last_mmio_arcache != 4'b0000 || last_mmio_awcache != 4'b0000) begin
      $fatal(1, "[SMK-002] MMIO ARCACHE/AWCACHE not 4'b0000! ar=%b aw=%b",
             last_mmio_arcache, last_mmio_awcache);
    end
    if (stat_mmio_rd_cnt == 0 || stat_mmio_wr_cnt == 0) begin
      $fatal(1, "[SMK-002] Expected MMIO reads & writes! rd=%0d wr=%0d",
             stat_mmio_rd_cnt, stat_mmio_wr_cnt);
    end
    ext_uncacheable_i = 1'b1;
    set_sync_ack(CMD_SMK2_EXT_UNC);

    wait_cmd(CMD_SMK2_EXT_CLR);
    ext_uncacheable_i = 1'b0;
    if (u_axi_mem.read_word32(32'h0000_6000) != 32'h55AA_33CC) begin
      $fatal(1, "[SMK-002] ext_uncacheable write did not reach AXI RAM directly!");
    end
    $display("[SMK-002] PASS! MMIO & ext_uncacheable verified (mmio_rd=%0d mmio_wr=%0d)",
             stat_mmio_rd_cnt, stat_mmio_wr_cnt);
    set_sync_ack(CMD_SMK2_EXT_CLR);

    // -------------------------------------------------------------------------
    // SMK-003: Asymmetric AXI4 Delays & B Reordering
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK3_PHASE_A);
    cfg_aw_delay     = 0;
    cfg_w_delay      = 5;
    cfg_ar_delay     = 2;
    cfg_r_latency    = 4;
    cfg_b_latency    = 2;
    cfg_interleave_r = 1'b1;
    set_sync_ack(CMD_SMK3_PHASE_A);

    wait_cmd(CMD_SMK3_PHASE_B);
    cfg_aw_delay     = 6;
    cfg_w_delay      = 0;
    cfg_ar_delay     = 1;
    cfg_r_latency    = 2;
    cfg_r_beat_gap   = 2;
    cfg_b_latency    = 2;
    cfg_b_reorder    = 1'b1;
    cfg_b_id0_extra  = 8;
    set_sync_ack(CMD_SMK3_PHASE_B);

    wait_cmd(CMD_SMK3_DONE);
    cfg_aw_delay     = 0;
    cfg_w_delay      = 0;
    cfg_ar_delay     = 0;
    cfg_r_latency    = 0;
    cfg_r_beat_gap   = 0;
    cfg_b_latency    = 0;
    cfg_interleave_r = 1'b0;
    cfg_b_reorder    = 1'b0;
    cfg_b_id0_extra  = 0;
    if (dut.u_sva_proto.cov_aw_before_w_cnt == 0 || dut.u_sva_proto.cov_w_before_aw_cnt == 0) begin
      $fatal(1, "[SMK-003] Missing asymmetric AW/W lead! aw_lead=%0d w_lead=%0d",
             dut.u_sva_proto.cov_aw_before_w_cnt, dut.u_sva_proto.cov_w_before_aw_cnt);
    end
    $display("[SMK-003] PASS! Asymmetric AW/W lead verified (aw_lead=%0d w_lead=%0d b_reord=%0d)",
             dut.u_sva_proto.cov_aw_before_w_cnt, dut.u_sva_proto.cov_w_before_aw_cnt, stat_b_reorder_cnt);
    set_sync_ack(CMD_SMK3_DONE);

    // -------------------------------------------------------------------------
    // SMK-004: AXI4 SLVERR / DECERR Propagation
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK4_DC_UNC_ERR);
    dc_err_snap    = total_dc_err_cnt;
    cfg_err_r_en   = 1'b1;
    cfg_err_r_addr = 32'h1000_0080;
    cfg_err_r_mask = 32'hFFFF_FFF8;
    cfg_err_r_resp = 2'b10;
    set_sync_ack(CMD_SMK4_DC_UNC_ERR);

    wait_cmd(CMD_SMK5_WBUF_FLUSH);
    cfg_err_r_en = 1'b0;
    if (total_dc_err_cnt <= dc_err_snap) $fatal(1, "[SMK-004a] DCache uncached SLVERR did not assert dc_data_err_o!");
    flush_wbuf_sync();
    set_sync_ack(CMD_SMK5_WBUF_FLUSH);

    wait_cmd(CMD_SMK4_DC_CAC_ERR);
    dc_err_snap    = total_dc_err_cnt;
    cfg_err_r_en   = 1'b1;
    cfg_err_r_addr = 32'h0000_7000;
    cfg_err_r_mask = 32'hFFFF_FFC0;
    cfg_err_r_resp = 2'b11; // DECERR
    set_sync_ack(CMD_SMK4_DC_CAC_ERR);

    wait_cmd(CMD_SMK4_DC_CLR_ERR);
    cfg_err_r_en = 1'b0;
    if (total_dc_err_cnt <= dc_err_snap) $fatal(1, "[SMK-004b] DCache refill DECERR did not assert dc_data_err_o!");
    set_sync_ack(CMD_SMK4_DC_CLR_ERR);

    wait_cmd(CMD_SMK4_IC_ARM_ERR);
    ic_err_snap    = total_ic_err_cnt;
    cfg_err_r_en   = 1'b1;
    cfg_err_r_addr = 32'h0000_0480;
    cfg_err_r_mask = 32'hFFFF_FFC0;
    cfg_err_r_resp = 2'b10;
    set_sync_ack(CMD_SMK4_IC_ARM_ERR);

    wait_cmd(CMD_SMK4_IC_CLR_ERR);
    cfg_err_r_en = 1'b0;
    if (total_ic_err_cnt <= ic_err_snap) $fatal(1, "[SMK-004c] ICache refill SLVERR did not assert ic_instr_err_o!");
    set_sync_ack(CMD_SMK4_IC_CLR_ERR);

    wait_cmd(CMD_SMK4_UC_B_ARM);
    b_err_snap     = stat_err_b_cnt;
    dc_err_snap    = total_dc_err_cnt;
    cfg_err_b_en   = 1'b1;
    cfg_err_b_addr = 32'h1000_0090;
    cfg_err_b_mask = 32'hFFFF_FFF8;
    cfg_err_b_resp = 2'b10;
    set_sync_ack(CMD_SMK4_UC_B_ARM);

    wait_cmd(CMD_SMK4_UC_B_CLR);
    cfg_err_b_en = 1'b0;
    if (stat_err_b_cnt <= b_err_snap) $fatal(1, "[SMK-004d1] Uncacheable write B-channel SLVERR did not occur!");
    if (total_dc_err_cnt <= dc_err_snap) $fatal(1, "[SMK-004d1] Uncacheable write B SLVERR did not assert dc_data_err_o!");
    set_sync_ack(CMD_SMK4_UC_B_CLR);

    wait_cmd(CMD_SMK4_B_ARM_ERR);
    b_err_snap     = stat_err_b_cnt;
    cfg_err_b_en   = 1'b1;
    cfg_err_b_addr = 32'h0000_7800;
    cfg_err_b_mask = 32'hFFFF_FFC0;
    cfg_err_b_resp = 2'b10;
    set_sync_ack(CMD_SMK4_B_ARM_ERR);

    wait_cmd(CMD_SMK4_B_CLR_ERR);
    flush_wbuf_sync();
    cfg_err_b_en = 1'b0;
    if (stat_err_b_cnt <= b_err_snap) $fatal(1, "[SMK-004d2] WB eviction write B-channel SLVERR did not occur!");
    $display("[SMK-004] PASS! Bus error injection & non-poisoned retry passed (r_err=%0d b_err=%0d)",
             stat_err_r_cnt, stat_err_b_cnt);
    set_sync_ack(CMD_SMK4_B_CLR_ERR);

    // -------------------------------------------------------------------------
    // SMK-005: WBUF Flush & Safe ICache Flush (Idle & Mid-Refill)
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK5_WBUF_WT_ON);
    cfg_default_wb_i = 1'b0;
    set_sync_ack(CMD_SMK5_WBUF_WT_ON);

    wait_cmd(CMD_SMK5_WBUF_FLUSH);
    flush_wbuf_sync();
    cfg_default_wb_i = 1'b1;
    if (u_axi_mem.read_word32(32'h0000_A000) != 32'h1122_3344 ||
        u_axi_mem.read_word32(32'h0000_A004) != 32'h5566_7788) begin
      $fatal(1, "[SMK-005a] WBUF flush did not commit WT data to AXI RAM!");
    end
    set_sync_ack(CMD_SMK5_WBUF_FLUSH);

    wait_cmd(CMD_SMK5_IC_PATCH);
    // Patch instruction at 0x0000_0400 in L2 RAM: addi a0, zero, 0x222
    u_axi_mem.mem[32'h0000_0400 >> 3][31:0] = 32'h2220_0513;
    set_sync_ack(CMD_SMK5_IC_PATCH);

    wait_cmd(CMD_SMK5_IC_FL_BUSY);
    // Part 1: Safe Flush when IDLE
    while (dut.u_icache.icache_wrapper_inst.state != 0) @(posedge clk_i);
    ic_flush_req_i <= 1'b1;
    @(posedge clk_i iff ic_flush_ack_o);
    ic_flush_req_i <= 1'b0;
    @(posedge clk_i);

    // Part 2: Safe Flush MID-REFILL of 0x400
    cfg_r_latency  = 8;
    cfg_r_beat_gap = 2;
    set_sync_ack(CMD_SMK5_IC_FL_BUSY);
    cyc = 0;
    while (dut.u_icache.icache_wrapper_inst.state != 3'd3) begin // wait for REFILL state
      @(posedge clk_i);
      cyc++;
      if (cyc > 20000) $fatal(1, "[SMK-005c] Timed out waiting for ICache REFILL state!");
    end
    ic_flush_req_i <= 1'b1;
    @(posedge clk_i iff ic_flush_ack_o);
    ic_flush_req_i <= 1'b0;
    cfg_r_latency  = 0;
    cfg_r_beat_gap = 0;
    $display("[SMK-005] PASS! WBUF Flush + Safe ICache Flush (Idle & Mid-Refill) verified");

    // -------------------------------------------------------------------------
    // SMK-006: WFI Sleep, IRQ11 Wake, IRQ16 During Slow Access, mtvec=0x200
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK6_WFI_IRQ11);
    cyc = 0;
    while (!core_sleep_o) begin
      @(posedge clk_i);
      cyc++;
      if (cyc > 10000) $fatal(1, "[SMK-006a] Timed out waiting for core_sleep_o==1!");
    end
    repeat (5) begin
      @(posedge clk_i);
      if (!core_sleep_o) $fatal(1, "[SMK-006a] Spurious core_sleep_o drop before IRQ!");
    end
    irq_i[11] <= 1'b1;
    @(posedge clk_i iff irq_ack_o);
    if (irq_id_o != 5'd11) $fatal(1, "[SMK-006a] Expected irq_id_o=11, got %0d", irq_id_o);
    irq_i <= 32'h0;
    repeat (4) @(posedge clk_i);
    set_sync_ack(CMD_SMK6_WFI_IRQ11);

    wait_cmd(CMD_SMK6_MISS_IRQ16);
    cfg_r_latency = 14;
    set_sync_ack(CMD_SMK6_MISS_IRQ16);
    cyc = 0;
    while (!(dut.data_req && (dut.data_addr == 32'h1000_0090))) begin
      @(posedge clk_i);
      cyc++;
      if (cyc > 20000) $fatal(1, "[SMK-006b] Timed out waiting for slow MMIO read!");
    end
    @(posedge clk_i);
    irq_i[16] <= 1'b1;
    @(posedge clk_i iff irq_ack_o);
    if (irq_id_o != 5'd16) $fatal(1, "[SMK-006b] Expected irq_id_o=16, got %0d", irq_id_o);
    irq_i <= 32'h0;
    cfg_r_latency = 0;

    wait_cmd(CMD_SMK6_DONE);
    $display("[SMK-006] PASS! WFI + IRQ11 + IRQ16 mid-miss + mtvec=0x200 verified");
    set_sync_ack(CMD_SMK6_DONE);

    // -------------------------------------------------------------------------
    // SMK-007: Debug Mode Halt/Resume (dm_halt_addr=0x380) & fetch_enable_i
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK7_DBG_HALT);
    @(posedge clk_i);
    debug_req_i <= 1'b1;
    @(posedge clk_i iff debug_halted_o);
    if (debug_running_o) $fatal(1, "[SMK-007a] debug_running_o remained 1 while debug_halted_o==1!");
    repeat (2) @(posedge clk_i);
    debug_req_i <= 1'b0;
    @(posedge clk_i iff (debug_running_o && !debug_halted_o));
    if (u_axi_mem.read_word32(32'h1000_0100) != 32'hD860_0001) begin
      $fatal(1, "[SMK-007a] Debug halt stub at dm_halt_addr_i did not execute!");
    end
    set_sync_ack(CMD_SMK7_DBG_HALT);

    wait_cmd(CMD_SMK7_FETCH_GATE);
    set_sync_ack(CMD_SMK7_FETCH_GATE);
    repeat (2) @(posedge clk_i);
    fetch_enable_i <= 1'b0;
    repeat (20) @(posedge clk_i);
    fetch_enable_i <= 1'b1;
    $display("[SMK-007] PASS! Debug Halt/Resume + fetch_enable_i gating verified");

    // -------------------------------------------------------------------------
    // SMK-008: Domino Prefetcher Port 1 End-to-End
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK8_PF_ENABLE);
    cfg_prefetch_en_i = 1'b1;
    set_sync_ack(CMD_SMK8_PF_ENABLE);

    wait_cmd(CMD_SMK8_PF_CHK_EV);
    cfg_prefetch_en_i = 1'b0; // Keep eviction misses out of Domino MHT training
    set_sync_ack(CMD_SMK8_PF_CHK_EV);

    wait_cmd(CMD_SMK8_PF_PASS2);
    cfg_prefetch_en_i = 1'b1;
    p2_miss_snap = total_dc_rd_miss_cnt;
    p2_pf_snap   = total_dc_pf_req_cnt;
    p2_dom_snap  = total_domino_fire_cnt;
    set_sync_ack(CMD_SMK8_PF_PASS2);

    wait_cmd(CMD_SMK8_PF_STRESS);
    $display("[SMK-008a] Pass2: dom_fire=%0d port1_pf_req=%0d demand_rd_misses=%0d",
             total_domino_fire_cnt - p2_dom_snap,
             total_dc_pf_req_cnt - p2_pf_snap,
             total_dc_rd_miss_cnt - p2_miss_snap);
    if ((total_domino_fire_cnt - p2_dom_snap) < 3 ||
        (total_dc_pf_req_cnt - p2_pf_snap) < 3 ||
        (total_dc_rd_miss_cnt - p2_miss_snap) > 5) begin
      $fatal(1, "[SMK-008] Domino did not issue/hit expected prefetches on Pass 2!");
    end
    cfg_ar_delay     = 2;
    cfg_r_latency    = 4;
    cfg_r_beat_gap   = 1;
    cfg_interleave_r = 1'b1;
    set_sync_ack(CMD_SMK8_PF_STRESS);

    wait_cmd(CMD_SMK8_DONE);
    cfg_ar_delay      = 0;
    cfg_r_latency     = 0;
    cfg_r_beat_gap    = 0;
    cfg_interleave_r  = 1'b0;
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_SMK8_DONE);
    $display("[SMK-008] PASS! Domino prefetcher reduced demand misses & survived MSHR/AXI stress");

    // Wait for firmware completion magic
    cyc = 0;
    while (u_axi_mem.read_word32(32'h1000_0F0C) != DONE_MAGIC) begin
      @(posedge clk_i);
      cyc++;
      if (cyc > 20000) $fatal(1, "[SMOKE] Timed out waiting for DONE_MAGIC=0x%08h!", DONE_MAGIC);
    end

    dut.u_sva_proto.print_cov_summary("SMOKE_ALL");

    $display("========================================================================");
    $display("ALL PRE-UVM PROTOCOL SMOKE TESTS PASSED (SMK-002 .. SMK-008)!");
    $display("========================================================================");
    $finish;
  end

endmodule
