// =============================================================================
// domino_hpdcache_bridge.sv
// Native Port 1 Prefetch Bridge wrapping domino_prefetcher_top for HPDcache.
//
// Upgrades (per Bakhshalipour et al., IEEE CAL 2017):
// 1. 128-bit (64 sets x 2 ways) Prefetched-Block Tracker: marks cachelines
//    prefetched via Port 1 (pf_bit = 1) and triggers Domino replay/record when
//    CPU Port 0 hits a prefetched line for the first time (clearing pf_bit = 0).
// 2. 8-entry Prefetch Queue FIFO with Duplicate/Redundancy Filtering: absorbs
//    up to 4 back-to-back predictions from Multi-degree MHT-2 (degree <= 4)
//    without dropping requests while Port 1 completes its 2-stage handshake.
// 3. Bounds-checks predictions against [prefetch_base_i, prefetch_limit_i].
// =============================================================================

module domino_hpdcache_bridge
  import domino_pkg::*;
  import hpdcache_pkg::*;
  import cv32e40p_cache_pkg::*;
#(
  parameter int unsigned REQ_SID = DCACHE_PORT_PREFETCH
) (
  input  logic                clk_i,
  input  logic                rst_ni,

  // Runtime enable & safe physical bounds
  input  logic                cfg_prefetch_en_i,
  input  logic [31:0]         prefetch_base_i  = 32'h0000_0400,
  input  logic [31:0]         prefetch_limit_i = 32'h0001_FFC0,

  // Demand read-miss trigger from HPDcache + latched address from OBI adapter
  input  logic                evt_cache_read_miss_i,
  input  logic [31:0]         miss_addr_i,
  input  logic                miss_uncacheable_i,

  // Demand read-hit notification from OBI adapter (for Prefetched-Bit Trigger)
  input  logic                evt_cache_read_hit_i = 1'b0,
  input  logic [31:0]         hit_addr_i           = 32'h0,

  // HPDcache Native Core Interface (Master - Port 1)
  output logic                hpd_req_valid_o,
  input  logic                hpd_req_ready_i,
  output hpdcache_req_t       hpd_req_o,
  output logic                hpd_req_abort_o,
  output hpdcache_tag_t       hpd_req_tag_o,
  output hpdcache_pma_t       hpd_req_pma_o,

  input  logic                hpd_rsp_valid_i,
  input  hpdcache_rsp_t       hpd_rsp_i,

  // Telemetry pulse when Domino emits a valid in-range prefetch
  output logic                dbg_domino_fire_o
);

  localparam int unsigned NUM_SETS   = 64;
  localparam int unsigned NUM_WAYS   = 2;
  localparam int unsigned SET_WIDTH  = 6;  // bits [11:6]
  localparam int unsigned TAG_BITS   = 20; // bits [31:12]
  localparam int unsigned FIFO_DEPTH = 8;

  typedef enum logic [1:0] {
    PF_IDLE        = 2'b00,
    PF_REQ         = 2'b01,
    PF_STAGE1_HOLD = 2'b10
  } pf_state_t;

  pf_state_t state_q;

  // ---------------------------------------------------------------------------
  // 1. 128-Bit (64 Sets x 2 Ways) Prefetched-Block Tracker
  // ---------------------------------------------------------------------------
  logic [NUM_WAYS-1:0] pf_bit_q     [NUM_SETS];
  logic [TAG_BITS-1:0] pf_tag_q     [NUM_SETS][NUM_WAYS];
  logic                pf_way_ptr_q [NUM_SETS];

  logic        miss_evt_gated;
  logic [31:0] miss_line_addr;
  logic [5:0]  miss_set;
  logic [19:0] miss_tag;

  logic [31:0] hit_line_addr;
  logic [5:0]  hit_set;
  logic [19:0] hit_tag;
  logic        pf_hit_w0, pf_hit_w1, pf_hit_match;

  assign miss_evt_gated = cfg_prefetch_en_i && evt_cache_read_miss_i && !miss_uncacheable_i;
  assign miss_line_addr = {miss_addr_i[31:6], 6'b0};
  assign miss_set       = miss_addr_i[11:6];
  assign miss_tag       = miss_addr_i[31:12];

  assign hit_line_addr  = {hit_addr_i[31:6], 6'b0};
  assign hit_set        = hit_addr_i[11:6];
  assign hit_tag        = hit_addr_i[31:12];

  assign pf_hit_w0      = pf_bit_q[hit_set][0] && (pf_tag_q[hit_set][0] == hit_tag);
  assign pf_hit_w1      = pf_bit_q[hit_set][1] && (pf_tag_q[hit_set][1] == hit_tag);
  assign pf_hit_match   = cfg_prefetch_en_i && evt_cache_read_hit_i && (pf_hit_w0 || pf_hit_w1);

  // Trigger multiplexer (Priority: Demand Read Miss > Prefetched-Block Hit)
  logic        pf_hit_pend_q;
  logic [31:0] pf_hit_addr_q;
  logic        dom_trig_valid;
  logic [31:0] dom_trig_addr;

  assign dom_trig_valid = miss_evt_gated || pf_hit_match || (cfg_prefetch_en_i && pf_hit_pend_q);
  assign dom_trig_addr  = miss_evt_gated ? miss_line_addr :
                          (pf_hit_match  ? hit_line_addr  : pf_hit_addr_q);

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      pf_hit_pend_q <= 1'b0;
      pf_hit_addr_q <= 32'h0;
    end else if (!cfg_prefetch_en_i) begin
      pf_hit_pend_q <= 1'b0;
    end else if (miss_evt_gated && pf_hit_match && (hit_line_addr != miss_line_addr)) begin
      pf_hit_pend_q <= 1'b1;
      pf_hit_addr_q <= hit_line_addr;
    end else if (!miss_evt_gated && pf_hit_pend_q) begin
      pf_hit_pend_q <= 1'b0;
    end
  end

  // ---------------------------------------------------------------------------
  // 2. Domino Temporal Prefetcher Core (MHT-1 + Multi-degree MHT-2)
  // ---------------------------------------------------------------------------
  domino_pref_req_t dom_pref_req;

  domino_prefetcher_top u_domino (
    .clk_i                 (clk_i),
    .rst_ni                (rst_ni),
    .evt_cache_read_miss_i (dom_trig_valid),
    .miss_addr_i           (dom_trig_addr),
    .pref_req_o            (dom_pref_req)
  );

  // ---------------------------------------------------------------------------
  // 3. Candidate Bounds Check, Redundancy Filter & 8-Entry Prefetch FIFO
  // ---------------------------------------------------------------------------
  logic [31:0] cand_line_addr;
  logic [5:0]  cand_set;
  logic [19:0] cand_tag;
  logic        cand_in_bounds;
  logic        cand_already_pf;
  logic        cand_in_fifo;
  logic        cand_is_active;
  logic        cand_valid;
  logic        cand_enqueue;

  logic [31:0] active_addr_q;
  logic [31:0] fifo_mem_q [FIFO_DEPTH];
  logic [2:0]  fifo_head_q;
  logic [2:0]  fifo_tail_q;
  logic [3:0]  fifo_cnt_q;

  assign cand_line_addr  = {dom_pref_req.pref_addr[31:6], 6'b0};
  assign cand_set        = cand_line_addr[11:6];
  assign cand_tag        = cand_line_addr[31:12];

  assign cand_in_bounds  = cfg_prefetch_en_i && dom_pref_req.valid &&
                           (cand_line_addr != 32'h0) &&
                           (cand_line_addr >= prefetch_base_i) &&
                           (cand_line_addr <= prefetch_limit_i);

  assign cand_already_pf = (pf_bit_q[cand_set][0] && (pf_tag_q[cand_set][0] == cand_tag)) ||
                           (pf_bit_q[cand_set][1] && (pf_tag_q[cand_set][1] == cand_tag));

  assign cand_is_active  = (state_q != PF_IDLE) && (active_addr_q == cand_line_addr);

  always_comb begin
    cand_in_fifo = 1'b0;
    for (int i = 0; i < FIFO_DEPTH; i++) begin
      if ((4'(i) < fifo_cnt_q) &&
          (fifo_mem_q[3'(fifo_head_q + 3'(i))] == cand_line_addr)) begin
        cand_in_fifo = 1'b1;
      end
    end
  end

  assign cand_valid        = cand_in_bounds;
  assign cand_enqueue      = cand_in_bounds && !cand_already_pf && !cand_in_fifo && !cand_is_active;
  assign dbg_domino_fire_o = cand_valid;

  // Update 128-bit Prefetched-Block Tracker on Port 1 Prefetch issue, Port 0 Miss, and Port 0 Hit
  logic        pf_issue_fire;
  logic [5:0]  pf_issue_set;
  logic [19:0] pf_issue_tag;

  assign pf_issue_fire = (state_q == PF_REQ) && hpd_req_ready_i;
  assign pf_issue_set  = active_addr_q[11:6];
  assign pf_issue_tag  = active_addr_q[31:12];

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      for (int s = 0; s < NUM_SETS; s++) begin
        pf_bit_q[s]     <= '0;
        pf_way_ptr_q[s] <= 1'b0;
        for (int w = 0; w < NUM_WAYS; w++) begin
          pf_tag_q[s][w] <= '0;
        end
      end
    end else begin
      // (a) Clear pf_bit when CPU hits a prefetched block (triggers Domino once per prefetched line)
      if (pf_hit_match) begin
        if (pf_hit_w0) pf_bit_q[hit_set][0] <= 1'b0;
        if (pf_hit_w1) pf_bit_q[hit_set][1] <= 1'b0;
      end

      // (b) Demand read miss replaces/allocates a non-prefetched line (pf_bit = 0)
      if (miss_evt_gated) begin
        if (pf_tag_q[miss_set][0] == miss_tag) begin
          pf_bit_q[miss_set][0] <= 1'b0;
        end else if (pf_tag_q[miss_set][1] == miss_tag) begin
          pf_bit_q[miss_set][1] <= 1'b0;
        end else begin
          pf_tag_q[miss_set][pf_way_ptr_q[miss_set]] <= miss_tag;
          pf_bit_q[miss_set][pf_way_ptr_q[miss_set]] <= 1'b0;
          pf_way_ptr_q[miss_set]                     <= ~pf_way_ptr_q[miss_set];
        end
      end

      // (c) Port 1 prefetch marks line as prefetched (pf_bit = 1)
      if (pf_issue_fire) begin
        if (pf_tag_q[pf_issue_set][0] == pf_issue_tag) begin
          pf_bit_q[pf_issue_set][0] <= 1'b1;
        end else if (pf_tag_q[pf_issue_set][1] == pf_issue_tag) begin
          pf_bit_q[pf_issue_set][1] <= 1'b1;
        end else begin
          pf_tag_q[pf_issue_set][pf_way_ptr_q[pf_issue_set]] <= pf_issue_tag;
          pf_bit_q[pf_issue_set][pf_way_ptr_q[pf_issue_set]] <= 1'b1;
          pf_way_ptr_q[pf_issue_set]                         <= ~pf_way_ptr_q[pf_issue_set];
        end
      end
    end
  end

  // ---------------------------------------------------------------------------
  // 4. Port 1 2-Stage Handshake FSM & Prefetch FIFO Control
  // ---------------------------------------------------------------------------
  logic fifo_pop;
  logic fifo_push;
  logic bypass_to_active;

  assign bypass_to_active = (state_q == PF_IDLE) && (fifo_cnt_q == 4'd0) && cand_enqueue;
  assign fifo_pop         = (state_q == PF_IDLE) && cfg_prefetch_en_i && (fifo_cnt_q != 4'd0);
  assign fifo_push        = cfg_prefetch_en_i && cand_enqueue && !bypass_to_active &&
                            ((fifo_cnt_q < 4'(FIFO_DEPTH)) || fifo_pop);

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      state_q       <= PF_IDLE;
      active_addr_q <= 32'h0;
      fifo_head_q   <= 3'd0;
      fifo_tail_q   <= 3'd0;
      fifo_cnt_q    <= 4'd0;
      for (int i = 0; i < FIFO_DEPTH; i++) begin
        fifo_mem_q[i] <= 32'h0;
      end
    end else if (!cfg_prefetch_en_i) begin
      state_q     <= PF_IDLE;
      fifo_head_q <= 3'd0;
      fifo_tail_q <= 3'd0;
      fifo_cnt_q  <= 4'd0;
    end else begin
      // FIFO push/pop pointers
      if (fifo_push) begin
        fifo_mem_q[fifo_tail_q] <= cand_line_addr;
        fifo_tail_q             <= fifo_tail_q + 3'd1;
      end
      if (fifo_pop) begin
        fifo_head_q <= fifo_head_q + 3'd1;
      end
      unique case ({fifo_push, fifo_pop})
        2'b10:   fifo_cnt_q <= fifo_cnt_q + 4'd1;
        2'b01:   fifo_cnt_q <= fifo_cnt_q - 4'd1;
        default: fifo_cnt_q <= fifo_cnt_q;
      endcase

      // Port 1 Request FSM
      case (state_q)
        PF_IDLE: begin
          if (fifo_pop) begin
            active_addr_q <= fifo_mem_q[fifo_head_q];
            state_q       <= PF_REQ;
          end else if (bypass_to_active) begin
            active_addr_q <= cand_line_addr;
            state_q       <= PF_REQ;
          end
        end

        PF_REQ: begin
          if (hpd_req_ready_i) begin
            state_q <= PF_STAGE1_HOLD;
          end
        end

        PF_STAGE1_HOLD: begin
          state_q <= PF_IDLE;
        end

        default: state_q <= PF_IDLE;
      endcase
    end
  end

  // Unused fire-and-forget response channel signals
  logic _unused_rsp;
  assign _unused_rsp = &{1'b0, hpd_rsp_valid_i, hpd_rsp_i};

  hpdcache_pma_t pma_pref;

  always_comb begin
    pma_pref                = '0;
    pma_pref.uncacheable    = 1'b0;
    pma_pref.io             = 1'b0;
    pma_pref.wr_policy_hint = HPDCACHE_WR_POLICY_WB;

    hpd_req_o               = '0;
    hpd_req_o.addr_offset   = active_addr_q[0 +: Cfg.reqOffsetWidth];
    hpd_req_o.addr_tag      = active_addr_q[Cfg.reqOffsetWidth +: Cfg.tagWidth];
    hpd_req_o.wdata         = '0;
    hpd_req_o.op            = HPDCACHE_REQ_CMO_PREFETCH;
    hpd_req_o.be            = '1;
    hpd_req_o.size          = '0;
    hpd_req_o.sid           = hpdcache_req_sid_t'(REQ_SID);
    hpd_req_o.tid           = '0;
    hpd_req_o.need_rsp      = 1'b0;
    hpd_req_o.phys_indexed  = 1'b1;
    hpd_req_o.pma           = pma_pref;
  end

  assign hpd_req_valid_o = rst_ni && (state_q == PF_REQ);
  assign hpd_req_abort_o = 1'b0;
  assign hpd_req_tag_o   = active_addr_q[Cfg.reqOffsetWidth +: Cfg.tagWidth];
  assign hpd_req_pma_o   = pma_pref;

endmodule : domino_hpdcache_bridge
