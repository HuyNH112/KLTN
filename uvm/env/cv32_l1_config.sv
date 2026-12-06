// =============================================================================
// cv32_l1_config.sv
// UVM Configuration Object for cv32e40p_with_cache Verification Environment
// =============================================================================

class cv32_l1_config extends uvm_object;
  `uvm_object_utils(cv32_l1_config)

  virtual cv32_l1_sys_if         sys_vif;
  virtual cv32_l1_core_if        core_vif;
  virtual cv32_l1_mem_if         mem_vif;
  virtual cv32_l1_cache_event_if cache_event_vif;
  virtual cv32_l1_perf_if        perf_vif;

  // Firmware HEX & Execution Limits
  string       hex_file       = "C:/KLTN/work/tb/integration/programs/test_int_suite_64b.hex";
  logic [31:0] boot_addr      = 32'h0000_0100;
  logic [31:0] golden_sig     = 32'h4921_EA29;
  logic [31:0] done_magic     = 32'hACED_0001;
  int unsigned max_cycles     = 150000;
  int unsigned warmup_cycles  = 0;
  int unsigned seed           = 1;

  // Test & Cache Mode Metadata
  string bench_name           = "full_l1_basic";
  string cache_mode           = "FULL_L1";
  bit    cfg_prefetch_en      = 1'b1;
  bit    cfg_default_wb       = 1'b1;

  // AXI4 Slave Latency & Stress Profile
  string memory_latency_mode  = "fast";
  int    cfg_ar_delay         = 0;
  int    cfg_r_latency        = 0;
  int    cfg_r_beat_gap       = 0;
  int    cfg_aw_delay         = 0;
  int    cfg_w_delay          = 0;
  int    cfg_b_latency        = 0;
  bit    cfg_interleave_r     = 1'b0;
  bit    cfg_b_reorder        = 1'b0;
  int    cfg_b_id0_extra      = 0;

  int unsigned l1_mem_read_latency       = 0;
  int unsigned l1_mem_write_resp_latency = 0;
  int unsigned l1_mem_write_ready_stall  = 0;
  int unsigned random_wait_min           = 0;
  int unsigned random_wait_max           = 10;
  int unsigned random_wait_seed          = 1;

  // Output Report / CSV Paths
  string perf_csv_file                = "C:/KLTN/work/uvm/uvm_perf_raw.csv";
  string transaction_csv_file         = "C:/KLTN/work/uvm/uvm_transaction_counts.csv";
  string phase4_coverage_csv_file     = "C:/KLTN/work/uvm/uvm_phase4_testplan_coverage_matrix.csv";
  string phase4_coverage_summary_file = "C:/KLTN/work/uvm/uvm_phase4_coverage_summary.txt";
  string p5_summary_csv_file          = "C:/KLTN/work/uvm/uvm_p5_perf_summary.csv";
  string p5_raw_csv_file              = "C:/KLTN/work/uvm/uvm_p5_perf_raw.csv";
  string amat_log_file                = "C:/KLTN/work/uvm/AMAT.log";
  string p6_summary_csv_file          = "C:/KLTN/work/uvm/uvm_p6_perf_summary.csv";
  string p6_matrix_csv_file           = "C:/KLTN/work/uvm/uvm_p6_perf_test_matrix.csv";
  string p6_group_summary_csv_file    = "C:/KLTN/work/uvm/uvm_p6_group_summary.csv";
  string p15_random_wait_csv_file     = "C:/KLTN/work/uvm/uvm_p6_p15_random_wait_distribution.csv";

  string measurement_mode = "post_fetch_to_done_drain";
  string p5_run_kind      = "smoke";
  string p6_group         = "A1";
  string p6_run_kind      = "smoke";
  bit    enable_p5_raw_csv = 1'b1;

  function new(string name = "cv32_l1_config");
    super.new(name);
  endfunction

  function bit is_no_cache_mode();
    return cache_mode == "NO_CACHE";
  endfunction

  function bit has_icache();
    return (cache_mode != "NO_CACHE") && (cache_mode != "DCACHE_ONLY");
  endfunction

  function bit has_dcache();
    return cache_mode != "NO_CACHE";
  endfunction
endclass : cv32_l1_config
