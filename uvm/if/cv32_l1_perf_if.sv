// =============================================================================
// cv32_l1_perf_if.sv
// Hardware Telemetry & Performance Counter Interface for UVM Perf Collector
// =============================================================================

interface cv32_l1_perf_if;
  timeunit 1ns;
  timeprecision 1ps;

  int unsigned cycle_count;
  int unsigned instr_access_count;
  int unsigned instr_rsp_count;
  int unsigned icache_hit_count;
  int unsigned icache_miss_count;
  int unsigned icache_refill_count;

  int unsigned core_load_count;
  int unsigned core_store_count;
  int unsigned data_rsp_count;

  int unsigned read_miss_count;
  int unsigned write_miss_count;
  int unsigned dcache_miss_count;
  int unsigned dcache_uncached_count;

  // Domino Prefetcher Telemetry Counters
  int unsigned domino_fire_count;
  int unsigned dcache_prefetch_req_count;
  int unsigned domino_pf_hit_count;

  // AXI4 L2 Bus Telemetry Counters
  int unsigned mem_read_count;
  int unsigned mem_write_count;
  int unsigned axi_ar_ic_count;
  int unsigned axi_ar_dc_count;
  int unsigned axi_r_beat_count;
  int unsigned axi_aw_wb8_count;
  int unsigned axi_w_beat_count;
  int unsigned axi_b_count;
  int unsigned axi_r_interleave_count;
  int unsigned l2_arb_contention_count;

endinterface : cv32_l1_perf_if
