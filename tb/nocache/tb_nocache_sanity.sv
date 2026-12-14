// =============================================================================
// tb_nocache_sanity.sv
// Phase 1 Sanity Testbench for cv32e40p_nocache (Baseline without L1 Cache)
// Runs test_int_suite_64b.hex on PASS0_FAST (0-delay) & PASS1_STRESS (delayed)
// Verifies GOLDEN_SIG = 0x4921EA29, RAM contents, and AXI4 count conservation.
// =============================================================================

module tb_nocache_sanity;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime     CLOCK_PERIOD    = 10.0ns;
  localparam int          WATCHDOG_CYCLES = 400000;
  localparam logic [31:0] BOOT_ADDR       = 32'h0000_0100;
  localparam logic [31:0] GOLDEN_SIG      = 32'h4921_EA29;
  localparam logic [31:0] DONE_MAGIC      = 32'hACED_0001;

  localparam int unsigned AXI_ADDR_WIDTH  = 32;
  localparam int unsigned AXI_DATA_WIDTH  = 64;
  localparam int unsigned AXI_ID_WIDTH    = 5;

  string hex_path = "C:/KLTN/work/tb/integration/programs/test_int_suite_64b.hex";

  logic clk_i = 1'b0;
  logic rst_ni = 1'b0;
  logic fetch_enable_i = 1'b0;
  logic core_sleep_o;
  logic debug_req_i = 1'b0;
  logic debug_havereset_o, debug_running_o, debug_halted_o;
  logic instr_err_o, data_err_o;

  // AXI4 64-bit, 5-bit ID Wires
  logic                        axi_arvalid, axi_arready;
  logic [AXI_ADDR_WIDTH-1:0]   axi_araddr;
  logic [7:0]                  axi_arlen;
  logic [2:0]                  axi_arsize;
  logic [1:0]                  axi_arburst;
  logic [AXI_ID_WIDTH-1:0]     axi_arid;
  logic                        axi_arlock;
  logic [3:0]                  axi_arcache;
  logic [2:0]                  axi_arprot;
  logic [3:0]                  axi_arqos, axi_arregion;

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
  logic                        axi_awlock;
  logic [3:0]                  axi_awcache;
  logic [2:0]                  axi_awprot;
  logic [3:0]                  axi_awqos, axi_awregion;

  logic                        axi_wvalid, axi_wready;
  logic [AXI_DATA_WIDTH-1:0]   axi_wdata;
  logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb;
  logic                        axi_wlast;

  logic                        axi_bvalid, axi_bready;
  logic [1:0]                  axi_bresp;
  logic [AXI_ID_WIDTH-1:0]     axi_bid;

  // Latency Profile Config
  int cfg_ar_delay     = 0;
  int cfg_r_latency    = 0;
  int cfg_r_beat_gap   = 0;
  int cfg_aw_delay     = 0;
  int cfg_w_delay      = 0;
  int cfg_b_latency    = 0;
  bit cfg_interleave_r = 1'b0;

  // Slave stats
  int ar_cnt, ar_ic_cnt, ar_dc_cnt, r_beat_cnt, aw_cnt, aw_burst8_cnt, w_beat_cnt, b_cnt, r_interleave_cnt;

  // Cycle & OBI Counters
  int cycle_cnt, instr_req_cnt, instr_rsp_cnt, data_req_cnt, data_rsp_cnt;
  logic [31:0] mb_test_id, mb_sig, mb_fail, mb_done;
  bit          done_seen;

  always #(CLOCK_PERIOD / 2.0) clk_i = ~clk_i;

  // ---------------------------------------------------------------------------
  // 1. DUT: cv32e40p_nocache
  // ---------------------------------------------------------------------------
  cv32e40p_nocache #(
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
    .axi_arlock_o      (axi_arlock),
    .axi_arcache_o     (axi_arcache),
    .axi_arprot_o      (axi_arprot),
    .axi_arqos_o       (axi_arqos),
    .axi_arregion_o    (axi_arregion),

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
    .axi_awlock_o      (axi_awlock),
    .axi_awcache_o     (axi_awcache),
    .axi_awprot_o      (axi_awprot),
    .axi_awqos_o       (axi_awqos),
    .axi_awregion_o    (axi_awregion),

    .axi_wvalid_o      (axi_wvalid),
    .axi_wready_i      (axi_wready),
    .axi_wdata_o       (axi_wdata),
    .axi_wstrb_o       (axi_wstrb),
    .axi_wlast_o       (axi_wlast),

    .axi_bvalid_i      (axi_bvalid),
    .axi_bready_o      (axi_bready),
    .axi_bresp_i       (axi_bresp),
    .axi_bid_i         (axi_bid),

    .instr_err_o       (instr_err_o),
    .data_err_o        (data_err_o)
  );

  // ---------------------------------------------------------------------------
  // 2. Shared 64-bit AXI4 Slave Memory (Identical to cv32e40p_with_cache TB)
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
  // 3. Passive OBI & Mailbox Tracker
  // ---------------------------------------------------------------------------
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      cycle_cnt     <= 0;
      instr_req_cnt <= 0;
      instr_rsp_cnt <= 0;
      data_req_cnt  <= 0;
      data_rsp_cnt  <= 0;
      mb_test_id    <= 32'h0;
      mb_sig        <= 32'h0;
      mb_fail       <= 32'h0;
      mb_done       <= 32'h0;
      done_seen     <= 1'b0;
    end else begin
      cycle_cnt <= cycle_cnt + 1;

      if (dut.instr_req && dut.instr_gnt) instr_req_cnt <= instr_req_cnt + 1;
      if (dut.instr_rvalid)               instr_rsp_cnt <= instr_rsp_cnt + 1;
      if (dut.data_req && dut.data_gnt)   data_req_cnt  <= data_req_cnt  + 1;
      if (dut.data_rvalid)                data_rsp_cnt  <= data_rsp_cnt  + 1;

      if (dut.data_req && dut.data_gnt && dut.data_we) begin
        case (dut.data_addr)
          32'h0000_F000: mb_test_id <= dut.data_wdata;
          32'h0000_F004: mb_sig     <= dut.data_wdata;
          32'h0000_F008: mb_fail    <= dut.data_wdata;
          32'h0000_F00C: begin
            mb_done <= dut.data_wdata;
            if (dut.data_wdata == DONE_MAGIC) done_seen <= 1'b1;
          end
          default: ;
        endcase
      end
    end
  end

  // ---------------------------------------------------------------------------
  // 4. End-of-Pass RAM Verification (Same golden values as tb_cv32e40p_with_cache)
  // ---------------------------------------------------------------------------
  task automatic verify_axi_ram(input string tag);
    static int unsigned set_offsets[4] = '{32'h0000, 32'h0040, 32'h0440, 32'h0FC0};
    static int unsigned set_ids[4]     = '{0, 1, 17, 63};

    for (int s = 0; s < 4; s++) begin
      logic [31:0] off, sid, a0, a1, a2, a3;
      logic [31:0] v0_lo, v0_hi, v1_lo, v1_hi, v2_lo, v3_lo, got;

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

    if (u_axi_mem.read_word32(32'h0000_5200) !== 32'h0000_29DD) $fatal(1, "[%s] RAM mismatch @5200", tag);
    if (u_axi_mem.read_word32(32'h0000_6200) !== 32'h0000_2001) $fatal(1, "[%s] RAM mismatch @6200", tag);
    if (u_axi_mem.read_word32(32'h0000_7200) !== 32'h0000_4350) $fatal(1, "[%s] RAM mismatch @7200", tag);
    if (u_axi_mem.read_word32(32'h0000_8200) !== 32'h0000_467B) $fatal(1, "[%s] RAM mismatch @8200", tag);
  endtask

  task automatic run_pass(input string pass_name);
    int wd;
    @(negedge clk_i);
    rst_ni         = 1'b0;
    fetch_enable_i = 1'b0;
    u_axi_mem.load_hex(hex_path);
    repeat (6) @(negedge clk_i);
    rst_ni = 1'b1;
    repeat (2) @(negedge clk_i);
    fetch_enable_i = 1'b1;

    wd = 0;
    while (!(done_seen && core_sleep_o &&
             (instr_req_cnt == instr_rsp_cnt) && (data_req_cnt == data_rsp_cnt) &&
             !axi_arvalid && !axi_awvalid && !axi_wvalid && !axi_bvalid)) begin
      @(negedge clk_i);
      wd++;
      if (wd >= WATCHDOG_CYCLES) begin
        $fatal(1, "[%s] WATCHDOG TIMEOUT @%0d cycles | mb_test=%0d mb_sig=%08h mb_fail=%08h mb_done=%08h sleep=%0b",
               pass_name, wd, mb_test_id, mb_sig, mb_fail, mb_done, core_sleep_o);
      end
    end

    repeat (10) @(negedge clk_i);
    fetch_enable_i = 1'b0;

    if (mb_done !== DONE_MAGIC || mb_fail !== 32'h0 || mb_sig !== GOLDEN_SIG) begin
      $fatal(1, "[%s] SIGNATURE/MAILBOX MISMATCH: sig=%08h (exp %08h) fail=%08h done=%08h",
             pass_name, mb_sig, GOLDEN_SIG, mb_fail, mb_done);
    end
    if (ar_cnt != ar_ic_cnt + ar_dc_cnt || aw_cnt != b_cnt) begin
      $fatal(1, "[%s] AXI COUNT CONSERVATION FAILED: ar=%0d (ic=%0d dc=%0d) aw=%0d b=%0d",
             pass_name, ar_cnt, ar_ic_cnt, ar_dc_cnt, aw_cnt, b_cnt);
    end
    if (instr_err_o || data_err_o) begin
      $fatal(1, "[%s] Unexpected bus error asserted!", pass_name);
    end

    verify_axi_ram(pass_name);

    $display("[%s] PASS! cycles=%0d sig=0x%08h | OBI(if=%0d data=%0d) | AXI(AR=%0d [I=%0d D=%0d] AW=%0d B=%0d)",
             pass_name, cycle_cnt, mb_sig, instr_req_cnt, data_req_cnt,
             ar_cnt, ar_ic_cnt, ar_dc_cnt, aw_cnt, b_cnt);
  endtask

  initial begin
    $timeformat(-9, 2, " ns", 12);
    if ($value$plusargs("INT_HEX=%s", hex_path)) begin end

    // Pass 0: Fast 0-delay AXI Profile
    cfg_ar_delay     = 0;
    cfg_r_latency    = 0;
    cfg_r_beat_gap   = 0;
    cfg_aw_delay     = 0;
    cfg_w_delay      = 0;
    cfg_b_latency    = 0;
    cfg_interleave_r = 1'b0;
    run_pass("NOCACHE_PASS0_FAST");

    // Pass 1: Stress Delayed AXI Profile
    cfg_ar_delay     = 3;
    cfg_r_latency    = 4;
    cfg_r_beat_gap   = 0;
    cfg_aw_delay     = 2;
    cfg_w_delay      = 3;
    cfg_b_latency    = 4;
    cfg_interleave_r = 1'b1;
    run_pass("NOCACHE_PASS1_STRESS");

    $display("========================================================================");
    $display("PHASE 1 NOCACHE SANITY PASSED (PASS0_FAST & PASS1_STRESS)! GOLDEN_SIG=0x%08h", GOLDEN_SIG);
    $display("========================================================================");
    $finish;
  end

endmodule
