// =============================================================================
// sva_obi_axi_protocol.sv
// Reusable SystemVerilog Assertions (assert property + cover property) and
// hit counters for Pre-UVM Protocol Smoke & Full CORE-V-VERIF UVM Regression.
// Compatible with Questa Intel Starter FPGA Edition 2023.3 (no covergroup).
// =============================================================================

module sva_obi_axi_protocol #(
  parameter int unsigned AXI_ADDR_WIDTH = 32,
  parameter int unsigned AXI_DATA_WIDTH = 64,
  parameter int unsigned AXI_ID_WIDTH   = 5
) (
  input  logic                        clk_i,
  input  logic                        rst_ni,

  // CPU OBI Instruction Interface
  input  logic                        instr_req_i,
  input  logic                        instr_gnt_i,
  input  logic                        instr_rvalid_i,
  input  logic [31:0]                 instr_addr_i,
  input  logic [31:0]                 instr_rdata_i,

  // CPU OBI Data Interface
  input  logic                        data_req_i,
  input  logic                        data_gnt_i,
  input  logic                        data_rvalid_i,
  input  logic                        data_we_i,
  input  logic [3:0]                  data_be_i,
  input  logic [31:0]                 data_addr_i,
  input  logic [31:0]                 data_wdata_i,
  input  logic [31:0]                 data_rdata_i,
  input  logic                        data_uncacheable_i,

  // Cache Control, Errors & Prefetcher Sidebands
  input  logic                        ic_flush_req_i,
  input  logic                        ic_flush_ack_i,
  input  logic                        ic_instr_err_i,
  input  logic                        dc_data_err_i,
  input  logic                        dc_wbuf_flush_i,
  input  logic                        dc_wbuf_empty_i,
  input  logic                        cfg_prefetch_en_i,
  input  logic                        pf_req_valid_i,
  input  logic                        pf_req_ready_i,
  input  logic                        evt_dc_prefetch_req_i,
  input  logic                        evt_domino_fire_i,

  // Core Interrupt & Debug Sidebands
  input  logic [31:0]                 irq_i,
  input  logic                        irq_ack_i,
  input  logic [4:0]                  irq_id_i,
  input  logic                        debug_req_i,
  input  logic                        debug_halted_i,
  input  logic                        debug_running_i,
  input  logic                        core_sleep_i,

  // AXI4 Full Channels
  input  logic                        axi_arvalid_i,
  input  logic                        axi_arready_i,
  input  logic [AXI_ADDR_WIDTH-1:0]   axi_araddr_i,
  input  logic [7:0]                  axi_arlen_i,
  input  logic [2:0]                  axi_arsize_i,
  input  logic [1:0]                  axi_arburst_i,
  input  logic                        axi_arlock_i,
  input  logic [3:0]                  axi_arcache_i,
  input  logic [2:0]                  axi_arprot_i,
  input  logic [3:0]                  axi_arqos_i,
  input  logic [3:0]                  axi_arregion_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_arid_i,

  input  logic                        axi_rvalid_i,
  input  logic                        axi_rready_i,
  input  logic [AXI_DATA_WIDTH-1:0]   axi_rdata_i,
  input  logic [1:0]                  axi_rresp_i,
  input  logic                        axi_rlast_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_rid_i,

  input  logic                        axi_awvalid_i,
  input  logic                        axi_awready_i,
  input  logic [AXI_ADDR_WIDTH-1:0]   axi_awaddr_i,
  input  logic [7:0]                  axi_awlen_i,
  input  logic [2:0]                  axi_awsize_i,
  input  logic [1:0]                  axi_awburst_i,
  input  logic                        axi_awlock_i,
  input  logic [3:0]                  axi_awcache_i,
  input  logic [2:0]                  axi_awprot_i,
  input  logic [3:0]                  axi_awqos_i,
  input  logic [3:0]                  axi_awregion_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_awid_i,

  input  logic                        axi_wvalid_i,
  input  logic                        axi_wready_i,
  input  logic [AXI_DATA_WIDTH-1:0]   axi_wdata_i,
  input  logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb_i,
  input  logic                        axi_wlast_i,

  input  logic                        axi_bvalid_i,
  input  logic                        axi_bready_i,
  input  logic [1:0]                  axi_bresp_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_bid_i
);

  // ---------------------------------------------------------------------------
  // Auxiliary Tracking State (In-flight OBI, ICache R beats, AW/W lead order)
  // ---------------------------------------------------------------------------
  int unsigned ic_out_q;
  int unsigned dc_out_q;
  logic [2:0]  ic_r_beat_q;
  int signed   aw_w_lead_q; // >0: AW ahead of WLAST; <0: WLAST ahead of AW
  logic        ic_busy_q;

  // Coverage hit counters exported for batch regression checks
  int cov_ic_refill_cnt;
  int cov_dc_cache_rd_cnt;
  int cov_dc_uncached_rd_cnt;
  int cov_dc_wb_burst_cnt;
  int cov_dc_uncached_wr_cnt;
  int cov_ar_stall_cnt;
  int cov_r_stall_cnt;
  int cov_aw_stall_cnt;
  int cov_w_stall_cnt;
  int cov_b_stall_cnt;
  int cov_aw_before_w_cnt;
  int cov_w_before_aw_cnt;
  int cov_r_err_cnt;
  int cov_b_err_cnt;
  int cov_ic_flush_idle_cnt;
  int cov_ic_flush_busy_cnt;
  int cov_dc_wbuf_flush_cnt;
  int cov_domino_pf_cnt;
  int cov_irq_ack_cnt;
  int cov_debug_halt_cnt;
  int cov_sleep_wake_cnt;

  logic prev_sleep_q;

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      ic_out_q               <= 0;
      dc_out_q               <= 0;
      ic_r_beat_q            <= 3'd0;
      aw_w_lead_q            <= 0;
      ic_busy_q              <= 1'b0;
      prev_sleep_q           <= 1'b0;
      cov_ic_refill_cnt      <= 0;
      cov_dc_cache_rd_cnt    <= 0;
      cov_dc_uncached_rd_cnt <= 0;
      cov_dc_wb_burst_cnt    <= 0;
      cov_dc_uncached_wr_cnt <= 0;
      cov_ar_stall_cnt       <= 0;
      cov_r_stall_cnt        <= 0;
      cov_aw_stall_cnt       <= 0;
      cov_w_stall_cnt        <= 0;
      cov_b_stall_cnt        <= 0;
      cov_aw_before_w_cnt    <= 0;
      cov_w_before_aw_cnt    <= 0;
      cov_r_err_cnt          <= 0;
      cov_b_err_cnt          <= 0;
      cov_ic_flush_idle_cnt  <= 0;
      cov_ic_flush_busy_cnt  <= 0;
      cov_dc_wbuf_flush_cnt  <= 0;
      cov_domino_pf_cnt      <= 0;
      cov_irq_ack_cnt        <= 0;
      cov_debug_halt_cnt     <= 0;
      cov_sleep_wake_cnt     <= 0;
    end else begin
      ic_out_q <= ic_out_q + ((instr_req_i && instr_gnt_i) ? 1 : 0)
                           - (instr_rvalid_i ? 1 : 0);
      dc_out_q <= dc_out_q + ((data_req_i && data_gnt_i) ? 1 : 0)
                           - (data_rvalid_i ? 1 : 0);

      if (axi_rvalid_i && axi_rready_i && axi_rid_i[AXI_ID_WIDTH-1]) begin
        ic_r_beat_q <= axi_rlast_i ? 3'd0 : (ic_r_beat_q + 3'd1);
      end

      if (axi_arvalid_i && axi_arready_i && axi_arid_i[AXI_ID_WIDTH-1]) begin
        ic_busy_q <= 1'b1;
      end else if (axi_rvalid_i && axi_rready_i && axi_rlast_i && axi_rid_i[AXI_ID_WIDTH-1]) begin
        ic_busy_q <= 1'b0;
      end

      // Track AW vs WLAST relative arrival ordering
      aw_w_lead_q <= aw_w_lead_q
                     + ((axi_awvalid_i && axi_awready_i) ? 1 : 0)
                     - ((axi_wvalid_i && axi_wready_i && axi_wlast_i) ? 1 : 0);

      if (axi_awvalid_i && axi_awready_i && !(axi_wvalid_i && axi_wready_i && axi_wlast_i) && (aw_w_lead_q >= 0)) begin
        cov_aw_before_w_cnt <= cov_aw_before_w_cnt + 1;
      end
      if (axi_wvalid_i && axi_wready_i && !(axi_awvalid_i && axi_awready_i) && (aw_w_lead_q <= 0)) begin
        cov_w_before_aw_cnt <= cov_w_before_aw_cnt + 1;
      end

      // Functional event counters
      if (axi_arvalid_i && axi_arready_i) begin
        if (axi_arid_i[AXI_ID_WIDTH-1]) begin
          cov_ic_refill_cnt <= cov_ic_refill_cnt + 1;
        end else if (axi_arcache_i == 4'b0000) begin
          cov_dc_uncached_rd_cnt <= cov_dc_uncached_rd_cnt + 1;
        end else begin
          cov_dc_cache_rd_cnt <= cov_dc_cache_rd_cnt + 1;
        end
      end
      if (axi_awvalid_i && axi_awready_i) begin
        if (axi_awlen_i == 8'd7)        cov_dc_wb_burst_cnt <= cov_dc_wb_burst_cnt + 1;
        if (axi_awcache_i == 4'b0000)   cov_dc_uncached_wr_cnt <= cov_dc_uncached_wr_cnt + 1;
      end

      if (axi_arvalid_i && !axi_arready_i) cov_ar_stall_cnt <= cov_ar_stall_cnt + 1;
      if (axi_rvalid_i  && !axi_rready_i)  cov_r_stall_cnt  <= cov_r_stall_cnt + 1;
      if (axi_awvalid_i && !axi_awready_i) cov_aw_stall_cnt <= cov_aw_stall_cnt + 1;
      if (axi_wvalid_i  && !axi_wready_i)  cov_w_stall_cnt  <= cov_w_stall_cnt + 1;
      if (axi_bvalid_i  && !axi_bready_i)  cov_b_stall_cnt  <= cov_b_stall_cnt + 1;

      if (axi_rvalid_i && axi_rready_i && axi_rresp_i[1]) cov_r_err_cnt <= cov_r_err_cnt + 1;
      if (axi_bvalid_i && axi_bready_i && axi_bresp_i[1]) cov_b_err_cnt <= cov_b_err_cnt + 1;

      if (ic_flush_req_i && !ic_busy_q && (ic_out_q == 0)) cov_ic_flush_idle_cnt <= cov_ic_flush_idle_cnt + 1;
      if (ic_flush_req_i && (ic_busy_q || (ic_out_q > 0))) cov_ic_flush_busy_cnt <= cov_ic_flush_busy_cnt + 1;
      if (dc_wbuf_flush_i && dc_wbuf_empty_i) cov_dc_wbuf_flush_cnt <= cov_dc_wbuf_flush_cnt + 1;
      if (pf_req_valid_i && pf_req_ready_i)   cov_domino_pf_cnt     <= cov_domino_pf_cnt + 1;
      if (irq_ack_i)                          cov_irq_ack_cnt       <= cov_irq_ack_cnt + 1;
      if (debug_halted_i)                     cov_debug_halt_cnt    <= cov_debug_halt_cnt + 1;
      prev_sleep_q <= core_sleep_i;
      if (prev_sleep_q && !core_sleep_i)      cov_sleep_wake_cnt    <= cov_sleep_wake_cnt + 1;
    end
  end

  // ---------------------------------------------------------------------------
  // 1. OBI Protocol Assertions (Instruction & Data)
  // ---------------------------------------------------------------------------
  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    !$isunknown({instr_req_i, instr_gnt_i, instr_rvalid_i}))
    else $error("[SVA] Unknown OBI Instruction control signal");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (instr_req_i && !instr_gnt_i) |=> (instr_req_i && $stable(instr_addr_i)))
    else $error("[SVA] OBI Instruction violated req/addr stability while !gnt");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    instr_rvalid_i |-> ((ic_out_q > 0) || (instr_req_i && instr_gnt_i)))
    else $error("[SVA] OBI Instruction spurious rvalid with 0 outstanding requests");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (ic_out_q <= 2))
    else $error("[SVA] OBI Instruction exceeded max 2 outstanding requests (ic_out_q=%0d)", ic_out_q);

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    !$isunknown({data_req_i, data_gnt_i, data_rvalid_i}))
    else $error("[SVA] Unknown OBI Data control signal");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (data_req_i && !data_gnt_i) |=> (data_req_i && $stable({data_addr_i, data_we_i, data_be_i, data_wdata_i})))
    else $error("[SVA] OBI Data violated req/payload stability while !gnt");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    data_rvalid_i |-> ((dc_out_q >= 1) && (dc_out_q <= 2)))
    else $error("[SVA] OBI Data spurious/unexpected rvalid (dc_out_q=%0d)", dc_out_q);

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (dc_out_q <= 2))
    else $error("[SVA] OBI Data exceeded DEPTH=2 outstanding requests (dc_out_q=%0d)", dc_out_q);

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    ic_flush_ack_i |-> !instr_gnt_i)
    else $error("[SVA] ICache granted a new OBI request on FLUSH cycle");

  // ---------------------------------------------------------------------------
  // 2. AXI4 Full Protocol & Sideband Assertions
  // ---------------------------------------------------------------------------
  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    !$isunknown({axi_arvalid_i, axi_arready_i, axi_rvalid_i, axi_rready_i,
                 axi_awvalid_i, axi_awready_i, axi_wvalid_i, axi_wready_i,
                 axi_bvalid_i, axi_bready_i}))
    else $error("[SVA] Unknown AXI4 handshake control signal");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_arvalid_i && !axi_arready_i) |=>
    (axi_arvalid_i && $stable({axi_araddr_i, axi_arlen_i, axi_arsize_i, axi_arburst_i, axi_arid_i,
                               axi_arlock_i, axi_arcache_i, axi_arprot_i, axi_arqos_i, axi_arregion_i})))
    else $error("[SVA] AXI4 AR channel stability violated before ARREADY");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_rvalid_i && !axi_rready_i) |=>
    (axi_rvalid_i && $stable({axi_rdata_i, axi_rresp_i, axi_rlast_i, axi_rid_i})))
    else $error("[SVA] AXI4 R channel stability violated before RREADY");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_awvalid_i && !axi_awready_i) |=>
    (axi_awvalid_i && $stable({axi_awaddr_i, axi_awlen_i, axi_awsize_i, axi_awburst_i, axi_awid_i,
                               axi_awlock_i, axi_awcache_i, axi_awprot_i, axi_awqos_i, axi_awregion_i})))
    else $error("[SVA] AXI4 AW channel stability violated before AWREADY");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_wvalid_i && !axi_wready_i) |=>
    (axi_wvalid_i && $stable({axi_wdata_i, axi_wstrb_i, axi_wlast_i})))
    else $error("[SVA] AXI4 W channel stability violated before WREADY");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_bvalid_i && !axi_bready_i) |=>
    (axi_bvalid_i && $stable({axi_bresp_i, axi_bid_i})))
    else $error("[SVA] AXI4 B channel stability violated before BREADY");

  // Legal burst, sideband & beat count invariants
  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    axi_arvalid_i |-> ((axi_arburst_i == 2'b01) && (axi_arlock_i == 1'b0) &&
                       ((32'(1) << axi_arsize_i) <= (AXI_DATA_WIDTH / 8))))
    else $error("[SVA] Illegal AXI4 AR burst/lock/size");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    axi_awvalid_i |-> ((axi_awburst_i == 2'b01) && (axi_awlock_i == 1'b0) &&
                       ((32'(1) << axi_awsize_i) <= (AXI_DATA_WIDTH / 8))))
    else $error("[SVA] Illegal AXI4 AW burst/lock/size");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_arvalid_i && axi_arid_i[AXI_ID_WIDTH-1]) |->
    ((axi_arlen_i == 8'd7) && (axi_arsize_i == 3'b011) && (axi_arcache_i == 4'b1111) && (axi_arprot_i == 3'b100)))
    else $error("[SVA] ICache AXI4 AR attributes mismatch");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_arvalid_i && !axi_arid_i[AXI_ID_WIDTH-1] && (axi_arcache_i == 4'b0000)) |-> (axi_arlen_i == 8'd0))
    else $error("[SVA] Uncached DCache AXI4 AR must be single-beat (ARLEN=0)");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_awvalid_i && (axi_awcache_i == 4'b0000)) |-> (axi_awlen_i == 8'd0))
    else $error("[SVA] Uncached DCache AXI4 AW must be single-beat (AWLEN=0)");

  assert property (@(posedge clk_i) disable iff (rst_ni !== 1'b1)
    (axi_rvalid_i && axi_rready_i && axi_rid_i[AXI_ID_WIDTH-1]) |-> (axi_rlast_i === (ic_r_beat_q == 3'd7)))
    else $error("[SVA] ICache AXI4 RLAST beat mismatch (beat_cnt=%0d rlast=%0b)", ic_r_beat_q, axi_rlast_i);

  // ---------------------------------------------------------------------------
  // 3. SVA Cover Properties (Questa assertion database + UVM readiness)
  // ---------------------------------------------------------------------------
  cov_axi_ic_refill:       cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_arvalid_i && axi_arready_i && axi_arid_i[AXI_ID_WIDTH-1]);
  cov_axi_dc_cache_rd:     cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_arvalid_i && axi_arready_i && !axi_arid_i[AXI_ID_WIDTH-1] && (axi_arcache_i == 4'b1111));
  cov_axi_dc_uncached_rd:  cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_arvalid_i && axi_arready_i && !axi_arid_i[AXI_ID_WIDTH-1] && (axi_arcache_i == 4'b0000));
  cov_axi_dc_wb_8beat:     cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_awvalid_i && axi_awready_i && (axi_awlen_i == 8'd7));
  cov_axi_dc_uncached_wr:  cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_awvalid_i && axi_awready_i && (axi_awcache_i == 4'b0000));
  cov_axi_ar_stall:        cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_arvalid_i && !axi_arready_i);
  cov_axi_r_stall:         cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_rvalid_i && !axi_rready_i);
  cov_axi_aw_stall:        cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_awvalid_i && !axi_awready_i);
  cov_axi_w_stall:         cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_wvalid_i && !axi_wready_i);
  cov_axi_b_stall:         cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_bvalid_i && !axi_bready_i);
  cov_axi_r_err:           cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_rvalid_i && axi_rready_i && axi_rresp_i[1]);
  cov_axi_b_err:           cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) axi_bvalid_i && axi_bready_i && axi_bresp_i[1]);
  cov_ic_flush_ack:        cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) ic_flush_ack_i);
  cov_dc_wbuf_flush_done:  cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) dc_wbuf_flush_i && dc_wbuf_empty_i);
  cov_domino_pf_hs:        cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) pf_req_valid_i && pf_req_ready_i);
  cov_irq_hs:              cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) irq_ack_i);
  cov_debug_halt:          cover property (@(posedge clk_i) disable iff (rst_ni !== 1'b1) debug_halted_i);

  function automatic void print_cov_summary(input string tag);
    $display("[%s SVA_COV] ic_refill=%0d dc_cache_rd=%0d dc_unc_rd=%0d dc_wb8=%0d dc_unc_wr=%0d",
             tag, cov_ic_refill_cnt, cov_dc_cache_rd_cnt, cov_dc_uncached_rd_cnt,
             cov_dc_wb_burst_cnt, cov_dc_uncached_wr_cnt);
    $display("[%s SVA_COV] stalls(ar=%0d r=%0d aw=%0d w=%0d b=%0d) aw_lead=%0d w_lead=%0d err(r=%0d b=%0d)",
             tag, cov_ar_stall_cnt, cov_r_stall_cnt, cov_aw_stall_cnt, cov_w_stall_cnt, cov_b_stall_cnt,
             cov_aw_before_w_cnt, cov_w_before_aw_cnt, cov_r_err_cnt, cov_b_err_cnt);
    $display("[%s SVA_COV] ctrl(flush_idle=%0d flush_busy=%0d wbuf=%0d pf=%0d irq=%0d dbg=%0d wake=%0d)",
             tag, cov_ic_flush_idle_cnt, cov_ic_flush_busy_cnt, cov_dc_wbuf_flush_cnt,
             cov_domino_pf_cnt, cov_irq_ack_cnt, cov_debug_halt_cnt, cov_sleep_wake_cnt);
  endfunction

endmodule : sva_obi_axi_protocol
