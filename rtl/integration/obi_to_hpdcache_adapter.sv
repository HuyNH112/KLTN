// =============================================================================
// obi_to_hpdcache_adapter.sv
// High-Throughput Protocol Bridge:
//   CV32E40P OBI Data Interface (32-bit, DEPTH=2)
//   <-> HPDcache Native Core Interface (64-bit word, Zero-Cycle Bypass + 2-Slot ROB)
//
// Key Design Guarantees:
// 1. Loop-free Handshake: obi_gnt_o depends ONLY on registered slot occupancy
//    (!(&slot_valid_q)), breaking any combinational loop between CV32E40P LSU
//    and hpdcache_ctrl_pe (where core_req_ready_o depends on core_req_valid_i).
// 2. Zero-Cycle Request Bypass: When no queued unsent transaction waits, an
//    incoming OBI request (obi_req_i && obi_gnt_o) is forwarded combinationally to
//    HPDcache Stage 0 on the same cycle (eliminating +1 cycle AD_SEND_REQ latency).
// 3. Pipelined DEPTH=2 with Strict In-Order OBI Delivery:
//    Issues up to 2 outstanding transactions with tid=0/1 matching CV32E40P LSU
//    DEPTH=2, and captures any out-of-order hit-under-miss response in the 2-entry
//    ROB so obi_rvalid_o always returns strictly in OBI issue order.
// 4. Complete 32b <-> 64b Word Alignment & Accurate Domino Miss Address Tracking.
// =============================================================================

module obi_to_hpdcache_adapter
  import hpdcache_pkg::*;
  import cv32e40p_cache_pkg::*;
#(
  parameter int unsigned REQ_SID = DCACHE_PORT_DEMAND
) (
  input  logic                clk_i,
  input  logic                rst_ni,

  // Optional PMA attribute input (sampled synchronously at OBI request accept)
  input  logic                uncacheable_i,

  // Optional demand read-miss pulse from HPDcache Stage 2 (for 2-outstanding Domino tracking)
  input  logic                evt_read_miss_i = 1'b0,

  // ---------------------------------------------------------------------------
  // CV32E40P OBI Data Interface (Slave)
  // ---------------------------------------------------------------------------
  input  logic                obi_req_i,
  output logic                obi_gnt_o,
  input  logic [31:0]         obi_addr_i,
  input  logic                obi_we_i,
  input  logic [3:0]          obi_be_i,
  input  logic [31:0]         obi_wdata_i,

  output logic                obi_rvalid_o,
  output logic [31:0]         obi_rdata_o,
  output logic                obi_err_o,

  // Latched transaction metadata (for prefetcher demand-miss & prefetched-hit training)
  output logic [31:0]         latched_addr_o,
  output logic                latched_uncacheable_o,
  output logic                hit_read_valid_o,
  output logic [31:0]         hit_read_addr_o,

  // ---------------------------------------------------------------------------
  // HPDcache Native Core Interface (Master - Port 0)
  // ---------------------------------------------------------------------------
  output logic                hpd_req_valid_o,
  input  logic                hpd_req_ready_i,
  output hpdcache_req_t       hpd_req_o,

  output logic                hpd_req_abort_o,
  output hpdcache_tag_t       hpd_req_tag_o,
  output hpdcache_pma_t       hpd_req_pma_o,

  input  logic                hpd_rsp_valid_i,
  input  hpdcache_rsp_t       hpd_rsp_i
);

  // 2-entry Reorder Buffer (tid = 2'd0 / 2'd1) matching CV32E40P LSU DEPTH = 2
  logic [1:0]  slot_valid_q;
  logic [1:0]  slot_sent_q;
  logic [1:0]  slot_done_q;
  logic [1:0]  slot_miss_seen_q;

  logic [31:0] slot_addr_q        [2];
  logic        slot_we_q          [2];
  logic [3:0]  slot_be_q          [2];
  logic [31:0] slot_wdata_q       [2];
  logic        slot_uncacheable_q [2];
  logic [31:0] slot_rdata_q       [2];
  logic        slot_err_q         [2];

  logic        head_q; // Oldest unretired OBI transaction (next to return on obi_rvalid_o)
  logic        tail_q; // Next free OBI slot for incoming obi_req_i && obi_gnt_o
  logic        send_q; // Oldest accepted slot not yet accepted by HPDcache Stage 0

  logic        req_accept;
  logic        use_queued_send;
  logic        use_bypass_send;

  logic [31:0] tx_addr;
  logic        tx_we;
  logic [3:0]  tx_be;
  logic [31:0] tx_wdata;
  logic        tx_uncacheable;
  logic        tx_tid_lsb;

  logic        rsp_slot;
  logic        rsp_matches_head;
  logic [31:0] rsp_word32;
  logic        miss_slot;

  // ---------------------------------------------------------------------------
  // OBI Grant & HPDcache Stage-0 Zero-Cycle Bypass Selection
  // ---------------------------------------------------------------------------
  // Pure register-driven grant breaks OBI <-> HPDcache combinational loops.
  assign obi_gnt_o       = rst_ni && !(&slot_valid_q);
  assign req_accept      = rst_ni && obi_req_i && obi_gnt_o;

  assign use_queued_send = rst_ni && slot_valid_q[send_q] && !slot_sent_q[send_q];
  assign use_bypass_send = rst_ni && !use_queued_send && req_accept;

  assign tx_addr         = use_queued_send ? slot_addr_q[send_q]        : obi_addr_i;
  assign tx_we           = use_queued_send ? slot_we_q[send_q]          : obi_we_i;
  assign tx_be           = use_queued_send ? slot_be_q[send_q]          : obi_be_i;
  assign tx_wdata        = use_queued_send ? slot_wdata_q[send_q]       : obi_wdata_i;
  assign tx_uncacheable  = use_queued_send ? slot_uncacheable_q[send_q] : uncacheable_i;
  assign tx_tid_lsb      = use_queued_send ? send_q                     : tail_q;

  // ---------------------------------------------------------------------------
  // Strict In-Order OBI Response Channel
  // ---------------------------------------------------------------------------
  assign rsp_slot         = hpd_rsp_i.tid[0];
  assign rsp_matches_head = rst_ni && hpd_rsp_valid_i && slot_valid_q[head_q] && (rsp_slot == head_q);
  assign rsp_word32       = slot_addr_q[rsp_slot][2] ? hpd_rsp_i.rdata[0][63:32]
                                                     : hpd_rsp_i.rdata[0][31:0];

  assign obi_rvalid_o = rst_ni && slot_valid_q[head_q] && (slot_done_q[head_q] || rsp_matches_head);
  assign obi_rdata_o  = slot_done_q[head_q]
                        ? slot_rdata_q[head_q]
                        : (slot_addr_q[head_q][2] ? hpd_rsp_i.rdata[0][63:32]
                                                  : hpd_rsp_i.rdata[0][31:0]);
  assign obi_err_o    = slot_done_q[head_q]
                        ? slot_err_q[head_q]
                        : (rsp_matches_head && hpd_rsp_i.error);

  // Domino prefetcher miss-address resolution across up to 2 outstanding reads:
  // Exclude head_q if it is already retiring as a Hit (obi_rvalid_o) or already done/seen.
  wire head_can_miss = slot_valid_q[head_q] && slot_sent_q[head_q] && !slot_we_q[head_q] &&
                       !slot_done_q[head_q] && !slot_miss_seen_q[head_q] && !obi_rvalid_o;
  wire tail_can_miss = slot_valid_q[~head_q] && slot_sent_q[~head_q] && !slot_we_q[~head_q] &&
                       !slot_done_q[~head_q] && !slot_miss_seen_q[~head_q];
  assign miss_slot   = head_can_miss ? head_q : (tail_can_miss ? ~head_q : head_q);

  // ---------------------------------------------------------------------------
  // 2-Slot ROB Sequential State Management
  // ---------------------------------------------------------------------------
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      slot_valid_q     <= 2'b00;
      slot_sent_q      <= 2'b00;
      slot_done_q      <= 2'b00;
      slot_miss_seen_q <= 2'b00;
      head_q           <= 1'b0;
      tail_q           <= 1'b0;
      send_q           <= 1'b0;
      for (int i = 0; i < 2; i++) begin
        slot_addr_q[i]        <= 32'h0;
        slot_we_q[i]          <= 1'b0;
        slot_be_q[i]          <= 4'h0;
        slot_wdata_q[i]       <= 32'h0;
        slot_uncacheable_q[i] <= 1'b0;
        slot_rdata_q[i]       <= 32'h0;
        slot_err_q[i]         <= 1'b0;
      end
    end else begin
      // 1. Track demand read miss per slot for Domino prefetcher
      if (evt_read_miss_i && slot_valid_q[miss_slot] && !slot_we_q[miss_slot]) begin
        slot_miss_seen_q[miss_slot] <= 1'b1;
      end

      // 2. Capture any out-of-order response (e.g., hit-under-miss on ~head_q)
      if (hpd_rsp_valid_i && !rsp_matches_head && slot_valid_q[rsp_slot]) begin
        slot_done_q[rsp_slot]  <= 1'b1;
        slot_rdata_q[rsp_slot] <= rsp_word32;
        slot_err_q[rsp_slot]   <= hpd_rsp_i.error;
      end

      // 3. Retire oldest transaction at head_q in strict OBI order
      if (obi_rvalid_o) begin
        slot_valid_q[head_q]     <= 1'b0;
        slot_sent_q[head_q]      <= 1'b0;
        slot_done_q[head_q]      <= 1'b0;
        slot_miss_seen_q[head_q] <= 1'b0;
        head_q                   <= ~head_q;
      end

      // 4. Advance Stage-0 send pointer for previously queued slot
      if (use_queued_send && hpd_req_ready_i) begin
        slot_sent_q[send_q] <= 1'b1;
        send_q              <= ~send_q;
      end

      // 5. Enqueue new OBI transaction at tail_q (with 0-cycle bypass status)
      if (req_accept) begin
        slot_valid_q[tail_q]       <= 1'b1;
        slot_sent_q[tail_q]        <= use_bypass_send && hpd_req_ready_i;
        slot_done_q[tail_q]        <= 1'b0;
        slot_miss_seen_q[tail_q]   <= 1'b0;
        slot_addr_q[tail_q]        <= obi_addr_i;
        slot_we_q[tail_q]          <= obi_we_i;
        slot_be_q[tail_q]          <= obi_be_i;
        slot_wdata_q[tail_q]       <= obi_wdata_i;
        slot_uncacheable_q[tail_q] <= uncacheable_i;
        tail_q                     <= ~tail_q;
        if (use_bypass_send && hpd_req_ready_i) begin
          send_q <= ~tail_q;
        end
      end
    end
  end

  // ---------------------------------------------------------------------------
  // HPDcache Native Request Formatting
  // ---------------------------------------------------------------------------
  function automatic hpdcache_req_size_t decode_req_size(input logic [3:0] be);
    unique case (be)
      4'b0001, 4'b0010, 4'b0100, 4'b1000: return hpdcache_req_size_t'(3'd0); // 1 Byte
      4'b0011, 4'b0110, 4'b1100:          return hpdcache_req_size_t'(3'd1); // 2 Bytes
      default:                            return hpdcache_req_size_t'(3'd2); // 4 Bytes (Word / Partial)
    endcase
  endfunction

  hpdcache_pma_t pma_req;

  always_comb begin
    pma_req                = '0;
    pma_req.uncacheable    = tx_uncacheable;
    pma_req.io             = tx_uncacheable;
    pma_req.wr_policy_hint = HPDCACHE_WR_POLICY_AUTO;

    hpd_req_o              = '0;
    hpd_req_o.addr_offset  = tx_addr[0 +: Cfg.reqOffsetWidth];
    hpd_req_o.addr_tag     = tx_addr[Cfg.reqOffsetWidth +: Cfg.tagWidth];
    hpd_req_o.wdata[0]     = tx_addr[2] ? {tx_wdata, 32'h0000_0000} : {32'h0000_0000, tx_wdata};
    hpd_req_o.be[0]        = tx_addr[2] ? {tx_be, 4'h0}             : {4'h0, tx_be};
    hpd_req_o.op           = tx_we ? HPDCACHE_REQ_STORE : HPDCACHE_REQ_LOAD;
    hpd_req_o.size         = decode_req_size(tx_be);
    hpd_req_o.sid          = hpdcache_req_sid_t'(REQ_SID);
    hpd_req_o.tid          = hpdcache_req_tid_t'({1'b0, tx_tid_lsb});
    hpd_req_o.need_rsp     = 1'b1; // Both LOAD and STORE require an OBI rvalid pulse
    hpd_req_o.phys_indexed = 1'b1; // Physical addressing (no MMU/TLB stage)
    hpd_req_o.pma          = pma_req;
  end

  assign hpd_req_valid_o       = use_queued_send || use_bypass_send;
  assign hpd_req_abort_o       = 1'b0;
  assign hpd_req_tag_o         = tx_addr[Cfg.reqOffsetWidth +: Cfg.tagWidth];
  assign hpd_req_pma_o         = pma_req;
  assign latched_addr_o        = slot_addr_q[miss_slot];
  assign latched_uncacheable_o = slot_uncacheable_q[miss_slot];
  assign hit_read_valid_o      = obi_rvalid_o && !slot_we_q[head_q] && !slot_uncacheable_q[head_q] &&
                                 !slot_miss_seen_q[head_q] && !(evt_read_miss_i && (miss_slot == head_q));
  assign hit_read_addr_o       = slot_addr_q[head_q];

endmodule : obi_to_hpdcache_adapter
