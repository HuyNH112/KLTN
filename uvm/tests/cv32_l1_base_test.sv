// =============================================================================
// cv32_l1_base_test.sv
// Base UVM Test Class for cv32e40p_with_cache Verification Environment
// Parses plusargs into cv32_l1_config and builds cv32_l1_env
// =============================================================================

class cv32_l1_base_test extends uvm_test;
  `uvm_component_utils(cv32_l1_base_test)

  cv32_l1_config cfg;
  cv32_l1_env    env;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    int    plus_int;
    string plus_string;

    super.build_phase(phase);

    cfg = cv32_l1_config::type_id::create("cfg");

    if (!uvm_config_db#(virtual cv32_l1_sys_if)::get(this, "", "sys_vif", cfg.sys_vif))
      `uvm_fatal("NO_VIF", "sys_vif not found")
    if (!uvm_config_db#(virtual cv32_l1_core_if)::get(this, "", "core_vif", cfg.core_vif))
      `uvm_fatal("NO_VIF", "core_vif not found")
    if (!uvm_config_db#(virtual cv32_l1_mem_if)::get(this, "", "mem_vif", cfg.mem_vif))
      `uvm_fatal("NO_VIF", "mem_vif not found")
    if (!uvm_config_db#(virtual cv32_l1_cache_event_if)::get(this, "", "cache_event_vif", cfg.cache_event_vif))
      `uvm_fatal("NO_VIF", "cache_event_vif not found")
    if (!uvm_config_db#(virtual cv32_l1_perf_if)::get(this, "", "perf_vif", cfg.perf_vif))
      `uvm_fatal("NO_VIF", "perf_vif not found")

    if ($value$plusargs("INT_HEX=%s", plus_string))     cfg.hex_file      = plus_string;
    if ($value$plusargs("max_cycles=%d", plus_int))     cfg.max_cycles    = plus_int;
    if ($value$plusargs("warmup_cycles=%d", plus_int))  cfg.warmup_cycles = plus_int;
    if ($value$plusargs("seed=%d", plus_int))           cfg.seed          = plus_int;
    if ($value$plusargs("bench_name=%s", plus_string))  cfg.bench_name    = plus_string;
    if ($value$plusargs("cache_mode=%s", plus_string))  cfg.cache_mode    = plus_string;
    if ($value$plusargs("prefetch_en=%d", plus_int))    cfg.cfg_prefetch_en = (plus_int != 0);
    if ($value$plusargs("default_wb=%d", plus_int))     cfg.cfg_default_wb  = (plus_int != 0);

    if ($value$plusargs("ar_delay=%d", plus_int))       cfg.cfg_ar_delay     = plus_int;
    if ($value$plusargs("r_latency=%d", plus_int))      cfg.cfg_r_latency    = plus_int;
    if ($value$plusargs("r_beat_gap=%d", plus_int))     cfg.cfg_r_beat_gap   = plus_int;
    if ($value$plusargs("aw_delay=%d", plus_int))       cfg.cfg_aw_delay     = plus_int;
    if ($value$plusargs("w_delay=%d", plus_int))        cfg.cfg_w_delay      = plus_int;
    if ($value$plusargs("b_latency=%d", plus_int))      cfg.cfg_b_latency    = plus_int;
    if ($value$plusargs("interleave_r=%d", plus_int))   cfg.cfg_interleave_r = (plus_int != 0);
    if ($value$plusargs("b_reorder=%d", plus_int))      cfg.cfg_b_reorder    = (plus_int != 0);

    if ($value$plusargs("uvm_perf_csv_file=%s", plus_string))        cfg.perf_csv_file        = plus_string;
    if ($value$plusargs("uvm_transaction_csv_file=%s", plus_string)) cfg.transaction_csv_file = plus_string;
    if ($value$plusargs("uvm_phase4_coverage_csv_file=%s", plus_string))     cfg.phase4_coverage_csv_file     = plus_string;
    if ($value$plusargs("uvm_phase4_coverage_summary_file=%s", plus_string)) cfg.phase4_coverage_summary_file = plus_string;
    if ($value$plusargs("uvm_p5_summary_csv_file=%s", plus_string))          cfg.p5_summary_csv_file          = plus_string;
    if ($value$plusargs("uvm_p5_raw_csv_file=%s", plus_string))              cfg.p5_raw_csv_file              = plus_string;
    if ($value$plusargs("uvm_amat_log_file=%s", plus_string))                cfg.amat_log_file                = plus_string;

    uvm_config_db#(cv32_l1_config)::set(this, "*", "cfg", cfg);
    env = cv32_l1_env::type_id::create("env", this);
  endfunction

  function void apply_axi_and_soc_config();
    cfg.sys_vif.cfg_prefetch_en = cfg.cfg_prefetch_en;
    cfg.sys_vif.cfg_default_wb  = cfg.cfg_default_wb;
    cfg.mem_vif.cfg_ar_delay    = cfg.cfg_ar_delay;
    cfg.mem_vif.cfg_r_latency   = cfg.cfg_r_latency;
    cfg.mem_vif.cfg_r_beat_gap  = cfg.cfg_r_beat_gap;
    cfg.mem_vif.cfg_aw_delay    = cfg.cfg_aw_delay;
    cfg.mem_vif.cfg_w_delay     = cfg.cfg_w_delay;
    cfg.mem_vif.cfg_b_latency   = cfg.cfg_b_latency;
    cfg.mem_vif.cfg_interleave_r = cfg.cfg_interleave_r;
    cfg.mem_vif.cfg_b_reorder   = cfg.cfg_b_reorder;
    cfg.mem_vif.cfg_b_id0_extra = cfg.cfg_b_id0_extra;
  endfunction
endclass : cv32_l1_base_test
