// =============================================================================
// tb_domino_workloads.sv
// Quantitative Evaluation Testbench for Domino Temporal Prefetcher (WL-1..WL-4)
// Compares Baseline (PF=0) vs Domino (PF=1: MHT-1 + Multi-degree MHT-2 + 128b PF-Bit)
// across 5 IEEE CAL 2017 metrics:
//   1. Miss Coverage (%)
//   2. Overpredictions (% of baseline misses)
//   3. Prefetch Accuracy (%)
//   4. Timeliness (%)
//   5. Normalized Speedup (Cycles_NoPF / Cycles_Domino)
// =============================================================================

`timescale 1ns/1ps

module tb_domino_workloads;

  localparam time         CLK_PERIOD      = 10ns; // 100 MHz
  localparam int unsigned WATCHDOG_CYCLES = 200000;

  localparam logic [31:0] CMD_WL1_TRAIN     = 32'h8100_0001;
  localparam logic [31:0] CMD_WL1_EVICT     = 32'h8100_0002;
  localparam logic [31:0] CMD_WL1_START     = 32'h8100_0003;
  localparam logic [31:0] CMD_WL1_END       = 32'h8100_0004;

  localparam logic [31:0] CMD_WL2_TRAIN     = 32'h8200_0001;
  localparam logic [31:0] CMD_WL2_EVICT_MID = 32'h8200_0011;
  localparam logic [31:0] CMD_WL2_TRAIN_B   = 32'h8200_0012;
  localparam logic [31:0] CMD_WL2_EVICT     = 32'h8200_0002;
  localparam logic [31:0] CMD_WL2_START     = 32'h8200_0003;
  localparam logic [31:0] CMD_WL2_END       = 32'h8200_0004;

  localparam logic [31:0] CMD_WL3_EVICT     = 32'h8300_0002;
  localparam logic [31:0] CMD_WL3_START     = 32'h8300_0003;
  localparam logic [31:0] CMD_WL3_END       = 32'h8300_0004;

  localparam logic [31:0] CMD_WL4_START     = 32'h8400_0001;
  localparam logic [31:0] CMD_WL4_END       = 32'h8400_0002;

  localparam logic [31:0] DONE_MAGIC        = 32'hACED_0002;
  localparam logic [31:0] FAIL_MAGIC        = 32'hDEAD_FFFF;

  logic        clk_i;
  logic        rst_ni;
  logic [31:0] boot_addr_i;
  logic        fetch_enable_i;
  logic        core_sleep_o;

  logic        debug_req_i;
  logic        debug_havereset_o;
  logic        debug_running_o;
  logic        debug_halted_o;
  logic [31:0] mtvec_addr_i;
  logic [31:0] dm_halt_addr_i;
  logic [31:0] dm_exception_addr_i;
  logic [31:0] hart_id_i;
  logic [31:0] irq_i;
  logic        irq_ack_o;
  logic [4:0]  irq_id_o;

  logic        ic_flush_req_i;
  logic        ic_flush_ack_o;
  logic        ic_instr_err_o;
  logic        dc_data_err_o;
  logic        dc_wbuf_flush_i;
  logic        dc_wbuf_empty_o;
  logic        cfg_prefetch_en_i;
  logic [31:0] cfg_prefetch_base_i;
  logic [31:0] cfg_prefetch_limit_i;
  logic        cfg_default_wb_i;
  logic        ext_uncacheable_i;

  logic        evt_ic_hit_o;
  logic        evt_ic_miss_o;
  logic        evt_dc_read_miss_o;
  logic        evt_dc_write_miss_o;
  logic        evt_dc_uncached_req_o;
  logic        evt_dc_prefetch_req_o;
  logic        evt_domino_fire_o;

  // AXI4 64-bit signals
  logic        axi_arvalid, axi_arready;
  logic [31:0] axi_araddr;
  logic [7:0]  axi_arlen;
  logic [2:0]  axi_arsize;
  logic [1:0]  axi_arburst;
  logic [4:0]  axi_arid;
  logic        axi_arlock;
  logic [3:0]  axi_arcache;
  logic [2:0]  axi_arprot;
  logic [3:0]  axi_arqos;
  logic [3:0]  axi_arregion;

  logic        axi_rvalid, axi_rready;
  logic [63:0] axi_rdata;
  logic [1:0]  axi_rresp;
  logic        axi_rlast;
  logic [4:0]  axi_rid;

  logic        axi_awvalid, axi_awready;
  logic [31:0] axi_awaddr;
  logic [7:0]  axi_awlen;
  logic [2:0]  axi_awsize;
  logic [1:0]  axi_awburst;
  logic [4:0]  axi_awid;
  logic        axi_awlock;
  logic [3:0]  axi_awcache;
  logic [2:0]  axi_awprot;
  logic [3:0]  axi_awqos;
  logic [3:0]  axi_awregion;

  logic        axi_wvalid, axi_wready;
  logic [63:0] axi_wdata;
  logic [7:0]  axi_wstrb;
  logic        axi_wlast;

  logic        axi_bvalid, axi_bready;
  logic [1:0]  axi_bresp;
  logic [4:0]  axi_bid;

  int          cfg_ar_delay, cfg_r_latency, cfg_r_beat_gap;
  int          cfg_aw_delay, cfg_w_delay, cfg_b_latency;
  bit          cfg_interleave_r;

  int          stat_ar_cnt, stat_ar_ic_cnt, stat_ar_dc_cnt, stat_r_beat_cnt;
  int          stat_aw_cnt, stat_aw_burst8_cnt, stat_w_beat_cnt, stat_b_cnt;
  int          stat_r_interleave_cnt;
  int          stat_mmio_rd_cnt, stat_mmio_wr_cnt;
  int          stat_err_r_cnt, stat_err_b_cnt, stat_b_reorder_cnt;
  logic [31:0] last_mmio_wdata;
  logic [3:0]  last_mmio_arcache, last_mmio_awcache;

  string hex_path = "C:/KLTN/work/tb/integration/programs/test_domino_wl_64b.hex";

  initial begin
    clk_i = 1'b0;
    forever #(CLK_PERIOD / 2) clk_i = ~clk_i;
  end

  cv32e40p_with_cache dut (
    .clk_i                (clk_i),
    .rst_ni               (rst_ni),
    .boot_addr_i          (boot_addr_i),
    .fetch_enable_i       (fetch_enable_i),
    .core_sleep_o         (core_sleep_o),
    .debug_req_i          (debug_req_i),
    .debug_havereset_o    (debug_havereset_o),
    .debug_running_o      (debug_running_o),
    .debug_halted_o       (debug_halted_o),
    .pulp_clock_en_i      (1'b1),
    .scan_cg_en_i         (1'b0),
    .mtvec_addr_i         (mtvec_addr_i),
    .dm_halt_addr_i       (dm_halt_addr_i),
    .dm_exception_addr_i  (dm_exception_addr_i),
    .hart_id_i            (hart_id_i),
    .irq_i                (irq_i),
    .irq_ack_o            (irq_ack_o),
    .irq_id_o             (irq_id_o),
    .ic_flush_req_i       (ic_flush_req_i),
    .ic_flush_ack_o       (ic_flush_ack_o),
    .ic_instr_err_o       (ic_instr_err_o),
    .dc_data_err_o        (dc_data_err_o),
    .dc_wbuf_flush_i      (dc_wbuf_flush_i),
    .dc_wbuf_empty_o      (dc_wbuf_empty_o),
    .cfg_prefetch_en_i    (cfg_prefetch_en_i),
    .cfg_prefetch_base_i  (cfg_prefetch_base_i),
    .cfg_prefetch_limit_i (cfg_prefetch_limit_i),
    .cfg_default_wb_i     (cfg_default_wb_i),
    .ext_uncacheable_i    (ext_uncacheable_i),

    .axi_arvalid_o        (axi_arvalid),
    .axi_arready_i        (axi_arready),
    .axi_araddr_o         (axi_araddr),
    .axi_arlen_o          (axi_arlen),
    .axi_arsize_o         (axi_arsize),
    .axi_arburst_o        (axi_arburst),
    .axi_arid_o           (axi_arid),
    .axi_arlock_o         (axi_arlock),
    .axi_arcache_o        (axi_arcache),
    .axi_arprot_o         (axi_arprot),
    .axi_arqos_o          (axi_arqos),
    .axi_arregion_o       (axi_arregion),

    .axi_rvalid_i         (axi_rvalid),
    .axi_rready_o         (axi_rready),
    .axi_rdata_i          (axi_rdata),
    .axi_rresp_i          (axi_rresp),
    .axi_rlast_i          (axi_rlast),
    .axi_rid_i            (axi_rid),

    .axi_awvalid_o        (axi_awvalid),
    .axi_awready_i        (axi_awready),
    .axi_awaddr_o         (axi_awaddr),
    .axi_awlen_o          (axi_awlen),
    .axi_awsize_o         (axi_awsize),
    .axi_awburst_o        (axi_awburst),
    .axi_awid_o           (axi_awid),
    .axi_awlock_o         (axi_awlock),
    .axi_awcache_o        (axi_awcache),
    .axi_awprot_o         (axi_awprot),
    .axi_awqos_o          (axi_awqos),
    .axi_awregion_o       (axi_awregion),

    .axi_wvalid_o         (axi_wvalid),
    .axi_wready_i         (axi_wready),
    .axi_wdata_o          (axi_wdata),
    .axi_wstrb_o          (axi_wstrb),
    .axi_wlast_o          (axi_wlast),

    .axi_bvalid_i         (axi_bvalid),
    .axi_bready_o         (axi_bready),
    .axi_bresp_i          (axi_bresp),
    .axi_bid_i            (axi_bid),

    .evt_ic_hit_o         (evt_ic_hit_o),
    .evt_ic_miss_o        (evt_ic_miss_o),
    .evt_dc_read_miss_o   (evt_dc_read_miss_o),
    .evt_dc_write_miss_o  (evt_dc_write_miss_o),
    .evt_dc_uncached_req_o(evt_dc_uncached_req_o),
    .evt_dc_prefetch_req_o(evt_dc_prefetch_req_o),
    .evt_domino_fire_o    (evt_domino_fire_o)
  );

  tb_axi4_slave_mem u_axi_mem (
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
    .axi_arlock_i            (axi_arlock),
    .axi_arcache_i           (axi_arcache),
    .axi_arprot_i            (axi_arprot),
    .axi_arqos_i             (axi_arqos),
    .axi_arregion_i          (axi_arregion),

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
    .axi_awlock_i            (axi_awlock),
    .axi_awcache_i           (axi_awcache),
    .axi_awprot_i            (axi_awprot),
    .axi_awqos_i             (axi_awqos),
    .axi_awregion_i          (axi_awregion),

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

  // Continuous cycle & hardware event counters
  int unsigned g_cycle_cnt;
  int unsigned g_dc_rd_req_cnt;
  int unsigned g_dc_rd_miss_cnt;
  int unsigned g_dom_fire_cnt;
  int unsigned g_pf_req_cnt;
  int unsigned g_pf_timely_hit_cnt;

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      g_cycle_cnt         <= 0;
      g_dc_rd_req_cnt     <= 0;
      g_dc_rd_miss_cnt    <= 0;
      g_dom_fire_cnt      <= 0;
      g_pf_req_cnt        <= 0;
      g_pf_timely_hit_cnt <= 0;
    end else begin
      g_cycle_cnt <= g_cycle_cnt + 1;
      if (dut.data_req && dut.data_gnt && !dut.data_we && !dut.data_uncacheable)
        g_dc_rd_req_cnt <= g_dc_rd_req_cnt + 1;
      if (evt_dc_read_miss_o)
        g_dc_rd_miss_cnt <= g_dc_rd_miss_cnt + 1;
      if (evt_domino_fire_o)
        g_dom_fire_cnt <= g_dom_fire_cnt + 1;
      if (evt_dc_prefetch_req_o)
        g_pf_req_cnt <= g_pf_req_cnt + 1;
      if (dut.u_domino_bridge.pf_hit_match)
        g_pf_timely_hit_cnt <= g_pf_timely_hit_cnt + 1;
    end
  end

  typedef struct {
    int unsigned cycles;
    int unsigned rd_reqs;
    int unsigned rd_misses;
    int unsigned dom_fires;
    int unsigned pf_issued;
    int unsigned pf_timely;
    logic [31:0] sig;
  } wl_stat_t;

  wl_stat_t stat_nopf [1:4];
  wl_stat_t stat_dom  [1:4];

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
        $fatal(1, "[DOM_WL_TIMEOUT] Waiting for cmd=0x%08h (current=0x%08h) at t=%0t",
               exp_cmd, u_axi_mem.read_word32(32'h1000_0F00), $time);
      end
    end
  endtask

  task automatic snap_start(output wl_stat_t s);
    s.cycles    = g_cycle_cnt;
    s.rd_reqs   = g_dc_rd_req_cnt;
    s.rd_misses = g_dc_rd_miss_cnt;
    s.dom_fires = g_dom_fire_cnt;
    s.pf_issued = g_pf_req_cnt;
    s.pf_timely = g_pf_timely_hit_cnt;
    s.sig       = 32'h0;
  endtask

  task automatic snap_end(inout wl_stat_t s);
    s.cycles    = g_cycle_cnt        - s.cycles;
    s.rd_reqs   = g_dc_rd_req_cnt    - s.rd_reqs;
    s.rd_misses = g_dc_rd_miss_cnt   - s.rd_misses;
    s.dom_fires = g_dom_fire_cnt     - s.dom_fires;
    s.pf_issued = g_pf_req_cnt       - s.pf_issued;
    s.pf_timely = g_pf_timely_hit_cnt - s.pf_timely;
  endtask

  task automatic run_full_pass(input bit enable_domino, output wl_stat_t res [1:4]);
    boot_addr_i          = 32'h0000_0100;
    mtvec_addr_i         = 32'h0000_0200;
    dm_halt_addr_i       = 32'h0000_0380;
    dm_exception_addr_i  = 32'h0000_0390;
    hart_id_i            = 32'h0;
    irq_i                = 32'h0;
    debug_req_i          = 1'b0;
    ic_flush_req_i       = 1'b0;
    dc_wbuf_flush_i      = 1'b0;
    cfg_prefetch_en_i    = 1'b0;
    cfg_prefetch_base_i  = 32'h0000_0400;
    cfg_prefetch_limit_i = 32'h0001_FFC0;
    cfg_default_wb_i     = 1'b1;
    ext_uncacheable_i    = 1'b0;

    cfg_ar_delay     = 0;
    cfg_r_latency    = 0;
    cfg_r_beat_gap   = 0;
    cfg_aw_delay     = 0;
    cfg_w_delay      = 0;
    cfg_b_latency    = 0;
    cfg_interleave_r = 1'b0;

    u_axi_mem.load_hex(hex_path);
    rst_ni         = 1'b0;
    fetch_enable_i = 1'b0;
    repeat (12) @(posedge clk_i);
    @(negedge clk_i);
    rst_ni = 1'b1;
    repeat (4) @(posedge clk_i);
    fetch_enable_i = 1'b1;

    // --- WL-1: Irregular Pointer Chasing ---
    wait_cmd(CMD_WL1_TRAIN);
    cfg_prefetch_en_i = enable_domino;
    set_sync_ack(CMD_WL1_TRAIN);

    wait_cmd(CMD_WL1_EVICT);
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_WL1_EVICT);

    wait_cmd(CMD_WL1_START);
    cfg_prefetch_en_i = enable_domino;
    snap_start(res[1]);
    set_sync_ack(CMD_WL1_START);

    wait_cmd(CMD_WL1_END);
    snap_end(res[1]);
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_WL1_END);

    // --- WL-2: Divergent Temporal Streams (MHT-2 > MHT-1) ---
    wait_cmd(CMD_WL2_TRAIN);
    cfg_prefetch_en_i = enable_domino;
    set_sync_ack(CMD_WL2_TRAIN);

    wait_cmd(CMD_WL2_EVICT_MID);
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_WL2_EVICT_MID);

    wait_cmd(CMD_WL2_TRAIN_B);
    cfg_prefetch_en_i = enable_domino;
    set_sync_ack(CMD_WL2_TRAIN_B);

    wait_cmd(CMD_WL2_EVICT);
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_WL2_EVICT);

    wait_cmd(CMD_WL2_START);
    cfg_prefetch_en_i = enable_domino;
    snap_start(res[2]);
    set_sync_ack(CMD_WL2_START);

    wait_cmd(CMD_WL2_END);
    snap_end(res[2]);
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_WL2_END);

    // --- WL-3: High-Latency AXI / DRAM Stress (ar_delay=14, r_latency=10, beat_gap=1) ---
    wait_cmd(CMD_WL3_EVICT);
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_WL3_EVICT);

    wait_cmd(CMD_WL3_START);
    cfg_ar_delay      = 14;
    cfg_r_latency     = 10;
    cfg_r_beat_gap    = 1;
    cfg_interleave_r  = 1'b1;
    cfg_prefetch_en_i = enable_domino;
    snap_start(res[3]);
    set_sync_ack(CMD_WL3_START);

    wait_cmd(CMD_WL3_END);
    snap_end(res[3]);
    cfg_ar_delay      = 0;
    cfg_r_latency     = 0;
    cfg_r_beat_gap    = 0;
    cfg_interleave_r  = 1'b0;
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_WL3_END);

    // --- WL-4: Baseline Mixed Control ---
    wait_cmd(CMD_WL4_START);
    cfg_prefetch_en_i = enable_domino;
    snap_start(res[4]);
    set_sync_ack(CMD_WL4_START);

    wait_cmd(CMD_WL4_END);
    snap_end(res[4]);
    cfg_prefetch_en_i = 1'b0;
    set_sync_ack(CMD_WL4_END);

    while (u_axi_mem.read_word32(32'h1000_0F0C) != DONE_MAGIC) begin
      @(posedge clk_i);
    end
    res[1].sig = u_axi_mem.read_word32(32'h1000_0E10);
    res[2].sig = u_axi_mem.read_word32(32'h1000_0E14);
    res[3].sig = u_axi_mem.read_word32(32'h1000_0E18);
    res[4].sig = u_axi_mem.read_word32(32'h1000_0E1C);
  endtask

  initial begin : eval_main
    string wl_names [1:4];
    real cov_pct, acc_pct, over_pct, time_pct, speedup;
    int covered, overpred;

    wl_names[1] = "WL-1_PointerChase";
    wl_names[2] = "WL-2_DivergentMHT2";
    wl_names[3] = "WL-3_HighLatDRAM";
    wl_names[4] = "WL-4_BaseControl";

    $display("================================================================================");
    $display(" DOMINO TEMPORAL PREFETCHER EVALUATION (Bakhshalipour et al., IEEE CAL 2017)");
    $display("================================================================================");

    $display("[RUN 1/2] Executing Baseline Pass (cfg_prefetch_en_i = 0)...");
    run_full_pass(1'b0, stat_nopf);

    $display("[RUN 2/2] Executing Domino Prefetcher Pass (cfg_prefetch_en_i = 1)...");
    run_full_pass(1'b1, stat_dom);

    $display("--------------------------------------------------------------------------------");
    $display("Workload           | Cyc(PF0->PF1) | Miss(PF0->PF1) | PF_Iss | Useful | Cov%%   | Acc%%   | Over%%  | Timely%% | Speedup");
    $display("--------------------------------------------------------------------------------");

    for (int w = 1; w <= 4; w++) begin
      if (stat_nopf[w].sig !== stat_dom[w].sig) begin
        $fatal(1, "[DOM_WL_ERR] Signature mismatch on %s! PF0=0x%08h PF1=0x%08h",
               wl_names[w], stat_nopf[w].sig, stat_dom[w].sig);
      end

      covered  = (stat_nopf[w].rd_misses >= stat_dom[w].rd_misses)
                 ? (stat_nopf[w].rd_misses - stat_dom[w].rd_misses) : 0;
      overpred = (stat_dom[w].pf_issued >= covered)
                 ? (stat_dom[w].pf_issued - covered) : 0;

      cov_pct  = (stat_nopf[w].rd_misses > 0)
                 ? (100.0 * real'(covered) / real'(stat_nopf[w].rd_misses)) : 0.0;
      acc_pct  = (stat_dom[w].pf_issued > 0)
                 ? (100.0 * real'(covered) / real'(stat_dom[w].pf_issued)) : 100.0;
      over_pct = (stat_nopf[w].rd_misses > 0)
                 ? (100.0 * real'(overpred) / real'(stat_nopf[w].rd_misses)) : 0.0;
      time_pct = (covered > 0)
                 ? (100.0 * real'(stat_dom[w].pf_timely) / real'(covered)) : 100.0;
      if (time_pct > 100.0) time_pct = 100.0;
      speedup  = (stat_dom[w].cycles > 0)
                 ? (real'(stat_nopf[w].cycles) / real'(stat_dom[w].cycles)) : 1.0;

      $display("%-18s | %5d -> %5d | %6d -> %6d | %6d | %6d | %5.1f%% | %5.1f%% | %5.1f%% | %6.1f%% | %5.2fx (sig=0x%08h)",
               wl_names[w],
               stat_nopf[w].cycles, stat_dom[w].cycles,
               stat_nopf[w].rd_misses, stat_dom[w].rd_misses,
               stat_dom[w].pf_issued, covered,
               cov_pct, acc_pct, over_pct, time_pct, speedup,
               stat_dom[w].sig);
    end

    if (stat_dom[1].rd_misses >= stat_nopf[1].rd_misses ||
        stat_dom[2].rd_misses >= stat_nopf[2].rd_misses ||
        stat_dom[3].cycles    >= stat_nopf[3].cycles) begin
      $fatal(1, "[DOM_WL_FAIL] Domino prefetcher did not achieve expected miss/cycle reductions!");
    end

    $display("================================================================================");
    $display("ALL DOMINO WORKLOADS (WL-1 .. WL-4) VERIFIED & PASSED WITH 0 ERRORS!");
    $display("================================================================================");
    $finish;
  end

endmodule
