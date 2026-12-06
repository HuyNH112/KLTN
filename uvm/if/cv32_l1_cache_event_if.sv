// =============================================================================
// cv32_l1_cache_event_if.sv
// Cache, Domino Prefetcher, WBUF, MSHR/RTAB, PLRU & Arbiter Event Interface
// Configured for Frozen RTL: 8 KB 2-Way ICache + 8 KB 2-Way HPDcache + Domino
// =============================================================================

interface cv32_l1_cache_event_if;
  timeunit 1ns;
  timeprecision 1ps;

  localparam int unsigned DCACHE_NUM_WAYS = 2;

  // Top-Level Telemetry Events (Directly from cv32e40p_with_cache ports)
  logic        icache_hit;
  logic        icache_miss;
  logic        icache_refill_return;
  logic        icache_instr_err;
  logic        icache_flush_ack;

  logic        dcache_read_miss;
  logic        dcache_write_miss;
  logic        dcache_uncached_req;
  logic        dcache_prefetch_req;
  logic        domino_fire;
  logic        dcache_data_err;
  logic        wbuf_empty;

  // Demand / Adapter & Arbiter Status
  logic        dcache_read_req;
  logic        dcache_write_req;
  logic        dcache_stall;
  logic [1:0]  arb_state;
  logic        arb_contention;
  logic        r_interleave_active;

  // Domino Prefetcher Detailed Observability
  logic        domino_mht1_hit;
  logic        domino_mht2_hit;
  logic [1:0]  domino_degree_cnt;
  logic        domino_pf_bit_hit_train;
  logic [31:0] domino_pred_addr;

  // Refill & Victim Selection (2-Way PLRU)
  logic                       refill_req_valid;
  logic                       refill_req_ready;
  logic                       refill_write_data;
  logic                       refill_write_dir;
  logic                       refill_updt_sel_victim;
  logic [DCACHE_NUM_WAYS-1:0] refill_way;
  logic [31:0]                refill_addr;
  logic [63:0]                refill_data;

  logic                       plru_state_zero;
  logic                       miss_mshr_alloc;
  logic                       miss_mshr_alloc_dirty;
  logic                       miss_mshr_empty;
  logic                       miss_mshr_hit;
  logic                       miss_mshr_alloc_full;
  logic                       dirty_set;
  logic                       ctrl_dir_updt_dirty;
  logic                       ctrl_dir_hit_dirty;
  logic                       victim_valid;
  logic                       victim_dirty;
  logic [DCACHE_NUM_WAYS-1:0] victim_way;
  logic                       victim_lookup;

  // Replay Table (RTAB) & Write Buffer (WBUF) Status
  logic        rtab_empty;
  logic        rtab_full;
  logic        rtab_alloc;
  logic        rtab_alloc_and_link;
  logic        rtab_commit;
  logic        rtab_rback;
  logic        rtab_check_hit;
  logic        rtab_replay_valid;
  logic        rtab_mshr_hit;
  logic        rtab_mshr_full;
  logic        rtab_vbuf_hit;
  logic        rtab_write_miss;
  logic        rtab_dir_unavailable;
  logic        rtab_dir_fetch;
  logic        rtab_wbuf_hit;
  logic        rtab_wbuf_not_ready;

  // Compatibility Aliases for WBUF / Write-Back Tracking
  logic        vbuf_full;
  logic        vbuf_busy;
  logic        vbuf_capture_pending;
  logic        vbuf_alloc;
  logic        vbuf_alloc_ready;
  logic        vbuf_data_read;
  logic        vbuf_data_read_ready;
  logic        vbuf_data_capture;
  logic        vbuf_capture_done;
  logic        vbuf_safe_to_overwrite;
  logic        vbuf_writeback_done;
  logic        vbuf_fwd_req;
  logic        vbuf_fwd_entry_valid;
  logic        vbuf_fwd_nline_match;
  logic        vbuf_fwd_hit;
  logic        vbuf_fwd_rsp_valid;
  logic        mem_req_write_vbuf_valid;
  logic        mem_req_write_vbuf_ready;

  // Request / Response Tag Tracking (Adapter ROB <-> HPDcache Port 0/1)
  logic        req_tag_valid;
  logic [2:0]  req_sid;
  logic [2:0]  req_tid;
  logic [2:0]  outstanding_tid;
  logic        rsp_tag_valid;
  logic [2:0]  rsp_sid;
  logic [2:0]  rsp_tid;
  logic        tag_sid_match;
  logic        tag_tid_match;

endinterface : cv32_l1_cache_event_if
