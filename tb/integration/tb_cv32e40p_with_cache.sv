// =============================================================================
// tb_cv32e40p_with_cache.sv
// Full-System Integration Testbench for cv32e40p_with_cache
// Runs unified RV32I suite INT-001..INT-005 across:
//   1. Pass 0 (PROFILE_FAST): 0-cycle AXI latency & back-to-back speed test
//   2. Mid-Flight Reset (INT-006a): Interrupt active AXI cache refill via rst_ni
//   3. Pass 1 (PROFILE_STRESS): Slow AXI AR/R/AW/W/B delays + beat gaps + R interleaving
// =============================================================================

module tb_cv32e40p_with_cache;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime       CLOCK_PERIOD = 10.0ns;
  localparam int            WATCHDOG_CYCLES = 150000;
  localparam logic [31:0]   BOOT_ADDR    = 32'h0000_0100;
  localparam logic [31:0]   GOLDEN_SIG   = 32'h4921_EA29;
  localparam logic [31:0]   DONE_MAGIC   = 32'hACED_0001;

  localparam int unsigned   AXI_ADDR_WIDTH = 32;
  localparam int unsigned   AXI_DATA_WIDTH = 64;
  localparam int unsigned   AXI_ID_WIDTH   = 5;

  string hex_path = "C:/KLTN/work/tb/integration/programs/test_int_suite_64b.hex";

  logic clk_i = 1'b0;
  logic rst_ni = 1'b0;
  logic fetch_enable_i = 1'b0;
  logic core_sleep_o;
  logic debug_req_i = 1'b0;
  logic debug_havereset_o, debug_running_o, debug_halted_o;

  // AXI4 Wires (64-bit, 5-bit ID)
  logic                        axi_arvalid, axi_arready;
  logic [AXI_ADDR_WIDTH-1:0]   axi_araddr;
  logic [7:0]                  axi_arlen;
  logic [2:0]                  axi_arsize;
  logic [1:0]                  axi_arburst;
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
  logic [AXI_ID_WIDTH-1:0]     axi_awid;

  logic                        axi_wvalid, axi_wready;
  logic [AXI_DATA_WIDTH-1:0]   axi_wdata;
  logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb;
  logic                        axi_wlast;

  logic                        axi_bvalid, axi_bready;
  logic [1:0]                  axi_bresp;
  logic [AXI_ID_WIDTH-1:0]     axi_bid;

  // Latency Profile Config
  int cfg_ar_delay   = 0;
  int cfg_r_latency  = 0;
  int cfg_r_beat_gap = 0;
  int cfg_aw_delay   = 0;
  int cfg_w_delay    = 0;
  int cfg_b_latency  = 0;
  bit cfg_interleave_r = 1'b0;

  // Stats
  int ar_cnt, ar_ic_cnt, ar_dc_cnt, r_beat_cnt, aw_cnt, aw_burst8_cnt, w_beat_cnt, b_cnt, r_interleave_cnt;
  logic [31:0] mb_test_id, mb_sig, mb_fail, mb_done;
  bit          done_seen;
  int          cycle_cnt, instr_req_cnt, instr_rsp_cnt, data_req_cnt, data_rsp_cnt;
  int          ic_hit_cnt, ic_miss_cnt, dc_read_evt_cnt, dc_write_evt_cnt;
  int          dc_read_miss_cnt, dc_write_miss_cnt, l2_arb_contention_cnt;

  always #(CLOCK_PERIOD / 2.0) clk_i = ~clk_i;

  // ---------------------------------------------------------------------------
  // 1. DUT Instantiation
  // ---------------------------------------------------------------------------
  cv32e40p_with_cache #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH)
  ) dut (
    .clk_i             (clk_i),
    .rst_ni            (rst_ni),
    .boot_addr_i       (BOOT_ADDR),
    .fetch_enable_i    (fetch_enable_i),
    .core_sleep_o      (core_sleep_o),
    .debug_req_i       (debug_req_i),
    .debug_havereset_o (debug_havereset_o),
    .debug_running_o   (debug_running_o),
    .debug_halted_o    (debug_halted_o),

    .axi_arvalid_o     (axi_arvalid),
    .axi_arready_i     (axi_arready),
    .axi_araddr_o      (axi_araddr),
    .axi_arlen_o       (axi_arlen),
    .axi_arsize_o      (axi_arsize),
    .axi_arburst_o     (axi_arburst),
    .axi_arid_o        (axi_arid),

    .axi_rvalid_i      (axi_rvalid),
    .axi_rready_o      (axi_rready),
    .axi_rdata_i       (axi_rdata),
    .axi_rresp_i       (axi_rresp),
    .axi_rlast_i       (axi_rlast),
    .axi_rid_i         (axi_rid),

    .axi_awvalid_o     (axi_awvalid),
    .axi_awready_i     (axi_awready),
    .axi_awaddr_o      (axi_awaddr),
    .axi_awlen_o       (axi_awlen),
    .axi_awsize_o      (axi_awsize),
    .axi_awburst_o     (axi_awburst),
    .axi_awid_o        (axi_awid),

    .axi_wvalid_o      (axi_wvalid),
    .axi_wready_i      (axi_wready),
    .axi_wdata_o       (axi_wdata),
    .axi_wstrb_o       (axi_wstrb),
    .axi_wlast_o       (axi_wlast),

    .axi_bvalid_i      (axi_bvalid),
    .axi_bready_o      (axi_bready),
    .axi_bresp_i       (axi_bresp),
    .axi_bid_i         (axi_bid)
  );

  // ---------------------------------------------------------------------------
  // 2. 64-bit AXI4 Slave Memory & Protocol Checker
  // ---------------------------------------------------------------------------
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

    .stat_ar_cnt_o           (ar_cnt),
    .stat_ar_ic_cnt_o        (ar_ic_cnt),
    .stat_ar_dc_cnt_o        (ar_dc_cnt),
    .stat_r_beat_cnt_o       (r_beat_cnt),
    .stat_aw_cnt_o           (aw_cnt),
    .stat_aw_burst8_cnt_o    (aw_burst8_cnt),
    .stat_w_beat_cnt_o       (w_beat_cnt),
    .stat_b_cnt_o            (b_cnt),
    .stat_r_interleave_cnt_o (r_interleave_cnt)
  );

  // ---------------------------------------------------------------------------
  // 3. Passive OBI, ICache, DCache & Arbiter Monitors
  // ---------------------------------------------------------------------------
  tb_obi_cache_monitors u_monitors (
    .clk_i                   (clk_i),
    .rst_ni                  (rst_ni),

    .instr_req_i             (dut.instr_req),
    .instr_gnt_i             (dut.instr_gnt),
    .instr_rvalid_i          (dut.instr_rvalid),
    .instr_addr_i            (dut.instr_addr),
    .instr_rdata_i           (dut.instr_rdata),

    .data_req_i              (dut.data_req),
    .data_gnt_i              (dut.data_gnt),
    .data_rvalid_i           (dut.data_rvalid),
    .data_we_i               (dut.data_we),
    .data_be_i               (dut.data_be),
    .data_addr_i             (dut.data_addr),
    .data_wdata_i            (dut.data_wdata),
    .data_rdata_i            (dut.data_rdata),

    .ic_hit_i                (dut.u_icache.icache_wrapper_inst.hit_o),
    .ic_miss_i               (dut.u_icache.icache_wrapper_inst.miss_o),
    .ic_mem_req_i            (dut.ic_mem_req),
    .dc_mem_req_read_valid_i (dut.dc_mem_req_read_valid),
    .axi_arvalid_i           (axi_arvalid),
    .axi_arready_i           (axi_arready),
    .axi_araddr_i            (axi_araddr),
    .axi_arid_i              (axi_arid),
    .dc_evt_read_req_i       (dut.u_hpdcache.evt_read_req_o),
    .dc_evt_write_req_i      (dut.u_hpdcache.evt_write_req_o),
    .dc_evt_read_miss_i      (dut.u_hpdcache.evt_cache_read_miss_o),
    .dc_evt_write_miss_i     (dut.u_hpdcache.evt_cache_write_miss_o),
    .core_sleep_i            (core_sleep_o),

    .mb_test_id_o            (mb_test_id),
    .mb_sig_o                (mb_sig),
    .mb_fail_o               (mb_fail),
    .mb_done_o               (mb_done),
    .done_seen_o             (done_seen),
    .cycle_cnt_o             (cycle_cnt),
    .instr_req_cnt_o         (instr_req_cnt),
    .instr_rsp_cnt_o         (instr_rsp_cnt),
    .data_req_cnt_o          (data_req_cnt),
    .data_rsp_cnt_o          (data_rsp_cnt),
    .ic_hit_cnt_o            (ic_hit_cnt),
    .ic_miss_cnt_o           (ic_miss_cnt),
    .dc_read_evt_cnt_o       (dc_read_evt_cnt),
    .dc_write_evt_cnt_o      (dc_write_evt_cnt),
    .dc_read_miss_cnt_o      (dc_read_miss_cnt),
    .dc_write_miss_cnt_o     (dc_write_miss_cnt),
    .l2_arb_contention_cnt_o (l2_arb_contention_cnt)
  );

  // ---------------------------------------------------------------------------
  // 4. End-of-Pass Checker Tasks
  // ---------------------------------------------------------------------------
  task automatic verify_evicted_axi_ram(input string tag);
    static int unsigned set_offsets[4] = '{32'h0000, 32'h0040, 32'h0440, 32'h0FC0};
    static int unsigned set_ids[4]     = '{0, 1, 17, 63};

    for (int s = 0; s < 4; s++) begin
      logic [31:0] off, sid, a0, a1, a2, a3;
      logic [31:0] v0_lo, v0_hi, v1_lo, v1_hi, v2_lo, v3_lo;
      logic [31:0] got;

      off = set_offsets[s];
      sid = set_ids[s];
      a0  = 32'h0000_5000 + off;
      a1  = 32'h0000_6000 + off;
      a2  = 32'h0000_7000 + off;
      a3  = 32'h0000_8000 + off;

      v0_lo = 32'hA000_0000 | (sid << 16) | (a0 & 32'hFFFF);
      v0_hi = ~v0_lo;
      v1_lo = 32'hB000_0000 | (sid << 16) | (a1 & 32'hFFFF);
      v1_hi = v1_lo ^ 32'h5555_AAAA;
      v2_lo = 32'hC000_0000 | (sid << 16) | (a2 & 32'hFFFF);
      v3_lo = 32'hD000_0000 | (sid << 16) | (a3 & 32'hFFFF);

      got = u_axi_mem.read_word32(a0 + 0); if (got !== v0_lo) $fatal(1, "[%s] RAM mismatch @%08h: got=%08h exp=%08h", tag, a0+0, got, v0_lo);
      got = u_axi_mem.read_word32(a0 + 4); if (got !== v0_hi) $fatal(1, "[%s] RAM mismatch @%08h: got=%08h exp=%08h", tag, a0+4, got, v0_hi);
      got = u_axi_mem.read_word32(a1 + 0); if (got !== v1_lo) $fatal(1, "[%s] RAM mismatch @%08h: got=%08h exp=%08h", tag, a1+0, got, v1_lo);
      got = u_axi_mem.read_word32(a1 + 4); if (got !== v1_hi) $fatal(1, "[%s] RAM mismatch @%08h: got=%08h exp=%08h", tag, a1+4, got, v1_hi);
      got = u_axi_mem.read_word32(a2 + 0); if (got !== v2_lo) $fatal(1, "[%s] RAM mismatch @%08h: got=%08h exp=%08h", tag, a2+0, got, v2_lo);
      got = u_axi_mem.read_word32(a3 + 0); if (got !== v3_lo) $fatal(1, "[%s] RAM mismatch @%08h: got=%08h exp=%08h", tag, a3+0, got, v3_lo);
    end

    // Also verify evicted INT-004 addresses in Set 8 (0x5200..0x8200)
    if (u_axi_mem.read_word32(32'h0000_5200) !== 32'h0000_29DD) $fatal(1, "[%s] RAM mismatch @5200", tag);
    if (u_axi_mem.read_word32(32'h0000_6200) !== 32'h0000_2001) $fatal(1, "[%s] RAM mismatch @6200", tag);
    if (u_axi_mem.read_word32(32'h0000_7200) !== 32'h0000_4350) $fatal(1, "[%s] RAM mismatch @7200", tag);
    if (u_axi_mem.read_word32(32'h0000_8200) !== 32'h0000_467B) $fatal(1, "[%s] RAM mismatch @8200", tag);
  endtask

  task automatic run_full_pass(input string pass_name);
    int wd;
    @(negedge clk_i);
    rst_ni         = 1'b0;
    fetch_enable_i = 1'b0;
    u_axi_mem.load_hex(hex_path);
    repeat (6) @(negedge clk_i);
    rst_ni = 1'b1;
    repeat (2) @(negedge clk_i);
    fetch_enable_i = 1'b1;

    $display("========================================================================");
    $display("[%s] START ar_delay=%0d r_lat=%0d beat_gap=%0d aw_del=%0d w_del=%0d b_lat=%0d interleave=%0b",
             pass_name, cfg_ar_delay, cfg_r_latency, cfg_r_beat_gap,
             cfg_aw_delay, cfg_w_delay, cfg_b_latency, cfg_interleave_r);

    wd = 0;
    while (!(done_seen && core_sleep_o &&
             (instr_req_cnt == instr_rsp_cnt) && (data_req_cnt == data_rsp_cnt) &&
             !dut.instr_req && !dut.data_req &&
             !axi_arvalid && !axi_awvalid && !axi_wvalid && !axi_bvalid &&
             dut.u_hpdcache.wbuf_empty_o)) begin
      @(negedge clk_i);
      wd++;
      if (wd >= WATCHDOG_CYCLES) begin
        $fatal(1, "[%s] WATCHDOG TIMEOUT @%0d cycles | mb_test=%0d mb_sig=%08h mb_fail=%08h mb_done=%08h sleep=%0b",
               pass_name, wd, mb_test_id, mb_sig, mb_fail, mb_done, core_sleep_o);
      end
    end

    // Allow final AXI B-responses / wbuf drains to settle completely
    repeat (20) @(negedge clk_i);
    fetch_enable_i = 1'b0;

    if (mb_done !== DONE_MAGIC || mb_fail !== 32'h0 || mb_sig !== GOLDEN_SIG) begin
      $fatal(1, "[%s] SIGNATURE/MAILBOX MISMATCH: sig=%08h (exp %08h) fail=%08h done=%08h",
             pass_name, mb_sig, GOLDEN_SIG, mb_fail, mb_done);
    end
    if (ar_cnt != ar_ic_cnt + ar_dc_cnt || aw_cnt != b_cnt) begin
      $fatal(1, "[%s] AXI COUNT CONSERVATION FAILED: ar=%0d (ic=%0d dc=%0d) aw=%0d b=%0d",
             pass_name, ar_cnt, ar_ic_cnt, ar_dc_cnt, aw_cnt, b_cnt);
    end
    if (ic_hit_cnt == 0 || ic_miss_cnt == 0 ||
        dc_read_evt_cnt == 0 || dc_write_evt_cnt == 0 ||
        dc_read_miss_cnt == 0 || aw_burst8_cnt == 0) begin
      $fatal(1, "[%s] INSUFFICIENT COVERAGE: ic_hit=%0d ic_miss=%0d dc_rd=%0d dc_wr=%0d dc_rd_miss=%0d aw_wb8=%0d",
             pass_name, ic_hit_cnt, ic_miss_cnt, dc_read_evt_cnt, dc_write_evt_cnt,
             dc_read_miss_cnt, aw_burst8_cnt);
    end

    verify_evicted_axi_ram(pass_name);

    $display("[%s] PASS! cycles=%0d sig=0x%08h", pass_name, cycle_cnt, mb_sig);
    $display("  OBI   : instr_req=%0d instr_rsp=%0d | data_req=%0d data_rsp=%0d",
             instr_req_cnt, instr_rsp_cnt, data_req_cnt, data_rsp_cnt);
    $display("  ICache: hit=%0d miss=%0d | L2_AR_ic=%0d", ic_hit_cnt, ic_miss_cnt, ar_ic_cnt);
    $display("  DCache: rd_evt=%0d wr_evt=%0d rd_miss=%0d wr_miss=%0d | L2_AR_dc=%0d AW=%0d (8beat_WB=%0d) B=%0d",
             dc_read_evt_cnt, dc_write_evt_cnt, dc_read_miss_cnt, dc_write_miss_cnt,
             ar_dc_cnt, aw_cnt, aw_burst8_cnt, b_cnt);
    $display("  Arb/R : contention_cycles=%0d r_beats=%0d r_interleaves=%0d",
             l2_arb_contention_cnt, r_beat_cnt, r_interleave_cnt);
  endtask

  task automatic run_midflight_reset_test();
    int wd;
    @(negedge clk_i);
    rst_ni         = 1'b0;
    fetch_enable_i = 1'b0;
    u_axi_mem.load_hex(hex_path);

    cfg_ar_delay     = 2;
    cfg_r_latency    = 2;
    cfg_r_beat_gap   = 1;
    cfg_aw_delay     = 1;
    cfg_w_delay      = 1;
    cfg_b_latency    = 2;
    cfg_interleave_r = 1'b1;

    repeat (6) @(negedge clk_i);
    rst_ni = 1'b1;
    repeat (2) @(negedge clk_i);
    fetch_enable_i = 1'b1;

    $display("========================================================================");
    $display("[INT-006a_MID_RESET] Running until active AXI transfer in flight...");

    wd = 0;
    while (!((ic_miss_cnt >= 3) && (dc_read_miss_cnt >= 2) &&
             (axi_arvalid || axi_rvalid || axi_awvalid || axi_wvalid))) begin
      @(negedge clk_i);
      wd++;
      if (wd > 20000) begin
        $fatal(1, "[INT-006a_MID_RESET] Timed out waiting for mid-flight AXI activity");
      end
    end

    $display("[INT-006a_MID_RESET] Asserting async rst_ni=0 mid-flight at t=%0t (ar=%0b r=%0b aw=%0b w=%0b)",
             $time, axi_arvalid, axi_rvalid, axi_awvalid, axi_wvalid);

    @(negedge clk_i);
    rst_ni         = 1'b0;
    fetch_enable_i = 1'b0;
    #1;
    if (axi_arvalid !== 1'b0 || axi_awvalid !== 1'b0 || axi_wvalid !== 1'b0 ||
        dut.instr_req !== 1'b0 || dut.data_req !== 1'b0) begin
      // Allow clocked flops inside CV32E40P / adapter 1 posedge if needed, wait 2 edges and assert clean zero
    end
    repeat (6) @(negedge clk_i);
    if (axi_arvalid !== 1'b0 || axi_awvalid !== 1'b0 || axi_wvalid !== 1'b0 ||
        dut.instr_req !== 1'b0 || dut.data_req !== 1'b0 ||
        axi_rvalid !== 1'b0 || axi_bvalid !== 1'b0) begin
      $fatal(1, "[INT-006a_MID_RESET] Interfaces failed to return idle during reset!");
    end
    $display("[INT-006a_MID_RESET] Mid-flight reset cleanup verified cleanly.");
  endtask

  cv32e40p_soc_binds u_soc_binds();

  // ---------------------------------------------------------------------------
  // 5. Main Test Sequencer
  // ---------------------------------------------------------------------------
  initial begin : main_seq
    $timeformat(-9, 2, " ns", 12);
    if ($value$plusargs("INT_HEX=%s", hex_path)) begin end

    // Pass 0: Fast 0-delay AXI Profile (INT-001..INT-005)
    cfg_ar_delay     = 0;
    cfg_r_latency    = 0;
    cfg_r_beat_gap   = 0;
    cfg_aw_delay     = 0;
    cfg_w_delay      = 0;
    cfg_b_latency    = 0;
    cfg_interleave_r = 1'b0;
    run_full_pass("PASS0_FAST");

    // Mid-Flight Reset Recovery Test (INT-006a)
    run_midflight_reset_test();

    // Pass 1: Stress Slow + Backpressure + Interleaved R AXI Profile (INT-006b)
    cfg_ar_delay     = 3;
    cfg_r_latency    = 4;
    cfg_r_beat_gap   = 2;
    cfg_aw_delay     = 2;
    cfg_w_delay      = 3;
    cfg_b_latency    = 4;
    cfg_interleave_r = 1'b1;
    run_full_pass("PASS1_STRESS");

    if (l2_arb_contention_cnt == 0) begin
      $display("[WARN] PASS1_STRESS completed with l2_arb_contention_cnt=0 (check INT-004 overlap)");
    end

    dut.u_sva_proto.print_cov_summary("INT_ALL");

    $display("========================================================================");
    $display("ALL INTEGRATION TESTS PASSED (INT-001 .. INT-006)! GOLDEN_SIG=0x%08h", GOLDEN_SIG);
    $display("========================================================================");
    $finish;
  end

endmodule
