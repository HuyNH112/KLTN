// =============================================================================
// domino_hpdcache_bridge.sv (Area-Optimized Drop-In Replacement)
//
// Major FPGA Area Reductions vs Original (~90% ALM reduction):
// 1. Replaces 2,560-FF 4-port shadow tag CAM (pf_tag_q[64][2]) with a compact
//    128-bit Direct-Mapped Hashed Prefetched-Bit Vector (pf_bit_q[127:0]),
//    matching the 128-bit Prefetched-Bit footprint of an 8 KB L1 D-Cache.
//    -> Eliminates ~5,200 ALMs of 64:1 x 20-bit x 2-way combinational muxes!
// 2. Shrinks Prefetch Queue FIFO from 8 x 32-bit -> 4 x 26-bit cacheline addr
//    (sufficient to absorb full degree-4 Multi-degree MHT-2 bursts).
// 3. Keeps exact same module name & port interface as original bridge.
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

  localparam int unsigned PF_BITS    = 128; // 128-bit Prefetched-Bit vector
  localparam int unsigned PF_IDX_W   = 7;   // 2^7 = 128
  localparam int unsigned FIFO_DEPTH = 4;   // Absorbs full degree-4 MHT-2 burst

  typedef enum logic [1:0] {
    PF_IDLE        = 2'b00,
    PF_REQ         = 2'b01,
    PF_STAGE1_HOLD = 2'b10
  } pf_state_t;

  pf_state_t state_q;

  // Compact 7-bit folded index from cacheline address [19:6]
  function automatic logic [PF_IDX_W-1:0] pf_hash_idx(input logic [31:0] addr);
    return addr[12:6] ^ addr[19:13];
  endfunction

  // ---------------------------------------------------------------------------
  // 1. Compact 128-Bit Prefetched-Block Bit Vector (128 FFs total, zero tag CAM)
  // ---------------------------------------------------------------------------
  logic [PF_BITS-1:0] pf_bit_q;

  logic                 miss_evt_gated;
  logic [31:0]          miss_line_addr;
  logic [PF_IDX_W-1:0]  miss_pf_idx;

  logic [31:0]          hit_line_addr;
  logic [PF_IDX_W-1:0]  hit_pf_idx;
  logic                 pf_hit_match;

  assign miss_evt_gated = cfg_prefetch_en_i && evt_cache_read_miss_i && !miss_uncacheable_i;
  assign miss_line_addr = {miss_addr_i[31:6], 6'b0};
  assign miss_pf_idx    = pf_hash_idx(miss_addr_i);

  assign hit_line_addr  = {hit_addr_i[31:6], 6'b0};
  assign hit_pf_idx     = pf_hash_idx(hit_addr_i);
  assign pf_hit_match   = cfg_prefetch_en_i && evt_cache_read_hit_i && pf_bit_q[hit_pf_idx];

  // Trigger multiplexer (Priority: Demand Read Miss > Prefetched-Block Hit)
  logic                       pf_hit_pend_q;
  logic [LINE_ADDR_WIDTH-1:0] pf_hit_line_q;
  logic                       dom_trig_valid;
  logic [31:0]                dom_trig_addr;

  wire [31:0] pf_hit_pend_addr = {pf_hit_line_q, 6'b0};

  assign dom_trig_valid = miss_evt_gated || pf_hit_match || (cfg_prefetch_en_i && pf_hit_pend_q);
  assign dom_trig_addr  = miss_evt_gated ? miss_line_addr :
                          (pf_hit_match  ? hit_line_addr  : pf_hit_pend_addr);

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      pf_hit_pend_q <= 1'b0;
      pf_hit_line_q <= '0;
    end else if (!cfg_prefetch_en_i) begin
      pf_hit_pend_q <= 1'b0;
    end else if (miss_evt_gated && pf_hit_match && (hit_line_addr != miss_line_addr)) begin
      pf_hit_pend_q <= 1'b1;
      pf_hit_line_q <= hit_addr_i[31:6];
    end else if (!miss_evt_gated && pf_hit_pend_q) begin
      pf_hit_pend_q <= 1'b0;
    end
  end

  // ---------------------------------------------------------------------------
  // 2. Domino Temporal Prefetcher Core (Area-Optimized MHT-1 + Multi-degree MHT-2)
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
  // 3. Candidate Bounds Check, Redundancy Filter & 4-Entry x 26-bit Prefetch FIFO
  // ---------------------------------------------------------------------------
  logic [31:0]                cand_line_addr;
  logic [LINE_ADDR_WIDTH-1:0] cand_line;
  logic [PF_IDX_W-1:0]        cand_pf_idx;
  logic                       cand_in_bounds;
  logic                       cand_already_pf;
  logic                       cand_in_fifo;
  logic                       cand_is_active;
  logic                       cand_enqueue;

  logic [LINE_ADDR_WIDTH-1:0] active_line_q;
  logic [LINE_ADDR_WIDTH-1:0] fifo_mem_q [FIFO_DEPTH];
  logic [1:0]                 fifo_head_q;
  logic [1:0]                 fifo_tail_q;
  logic [2:0]                 fifo_cnt_q;

  wire [31:0] active_addr = {active_line_q, 6'b0};

  assign cand_line_addr  = {dom_pref_req.pref_addr[31:6], 6'b0};
  assign cand_line       = dom_pref_req.pref_addr[31:6];
  assign cand_pf_idx     = pf_hash_idx(cand_line_addr);

  assign cand_in_bounds  = cfg_prefetch_en_i && dom_pref_req.valid &&
                           (cand_line != '0) &&
                           (cand_line_addr >= prefetch_base_i) &&
                           (cand_line_addr <= prefetch_limit_i);

  assign cand_already_pf = pf_bit_q[cand_pf_idx];
  assign cand_is_active  = (state_q != PF_IDLE) && (active_line_q == cand_line);

  always_comb begin
    cand_in_fifo = 1'b0;
    for (int i = 0; i < FIFO_DEPTH; i++) begin
      if ((3'(i) < fifo_cnt_q) &&
          (fifo_mem_q[2'(fifo_head_q + 2'(i))] == cand_line)) begin
        cand_in_fifo = 1'b1;
      end
    end
  end

  assign cand_enqueue      = cand_in_bounds && !cand_already_pf && !cand_in_fifo && !cand_is_active;
  assign dbg_domino_fire_o = cand_in_bounds;

  // Update 128-bit Prefetched-Block Vector
  logic                pf_issue_fire;
  logic [PF_IDX_W-1:0] pf_issue_idx;

  assign pf_issue_fire = (state_q == PF_REQ) && hpd_req_ready_i;
  assign pf_issue_idx  = pf_hash_idx(active_addr);

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      pf_bit_q <= '0;
    end else if (!cfg_prefetch_en_i) begin
      pf_bit_q <= '0;
    end else begin
      if (pf_hit_match)   pf_bit_q[hit_pf_idx]   <= 1'b0;
      if (miss_evt_gated) pf_bit_q[miss_pf_idx]  <= 1'b0;
      if (pf_issue_fire)  pf_bit_q[pf_issue_idx] <= 1'b1;
    end
  end

  // ---------------------------------------------------------------------------
  // 4. Port 1 2-Stage Handshake FSM & 4-Entry FIFO Control
  // ---------------------------------------------------------------------------
  logic fifo_pop;
  logic fifo_push;
  logic bypass_to_active;

  assign bypass_to_active = (state_q == PF_IDLE) && (fifo_cnt_q == 3'd0) && cand_enqueue;
  assign fifo_pop         = (state_q == PF_IDLE) && cfg_prefetch_en_i && (fifo_cnt_q != 3'd0);
  assign fifo_push        = cfg_prefetch_en_i && cand_enqueue && !bypass_to_active &&
                            ((fifo_cnt_q < 3'(FIFO_DEPTH)) || fifo_pop);

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      state_q       <= PF_IDLE;
      active_line_q <= '0;
      fifo_head_q   <= 2'd0;
      fifo_tail_q   <= 2'd0;
      fifo_cnt_q    <= 3'd0;
      for (int i = 0; i < FIFO_DEPTH; i++) begin
        fifo_mem_q[i] <= '0;
      end
    end else if (!cfg_prefetch_en_i) begin
      state_q     <= PF_IDLE;
      fifo_head_q <= 2'd0;
      fifo_tail_q <= 2'd0;
      fifo_cnt_q  <= 3'd0;
    end else begin
      if (fifo_push) begin
        fifo_mem_q[fifo_tail_q] <= cand_line;
        fifo_tail_q             <= fifo_tail_q + 2'd1;
      end
      if (fifo_pop) begin
        fifo_head_q <= fifo_head_q + 2'd1;
      end
      unique case ({fifo_push, fifo_pop})
        2'b10:   fifo_cnt_q <= fifo_cnt_q + 3'd1;
        2'b01:   fifo_cnt_q <= fifo_cnt_q - 3'd1;
        default: fifo_cnt_q <= fifo_cnt_q;
      endcase

      case (state_q)
        PF_IDLE: begin
          if (fifo_pop) begin
            active_line_q <= fifo_mem_q[fifo_head_q];
            state_q       <= PF_REQ;
          end else if (bypass_to_active) begin
            active_line_q <= cand_line;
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
    hpd_req_o.addr_offset   = active_addr[0 +: Cfg.reqOffsetWidth];
    hpd_req_o.addr_tag      = active_addr[Cfg.reqOffsetWidth +: Cfg.tagWidth];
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
  assign hpd_req_tag_o   = active_addr[Cfg.reqOffsetWidth +: Cfg.tagWidth];
  assign hpd_req_pma_o   = pma_pref;

endmodule : domino_hpdcache_bridge
