// =============================================================================
// cv32_l1_env.sv
// Top-Level UVM Environment for cv32e40p_with_cache
// Connects Active Control Agent (ctrl_agent) + 9 Monitors to Scoreboard,
// Coverage Collector & Perf Collector
// =============================================================================

class cv32_l1_env extends uvm_env;
  `uvm_component_utils(cv32_l1_env)

  cv32_l1_config cfg;

  cv32_l1_ctrl_agent          ctrl_agent;
  cv32_l1_scoreboard          scoreboard;
  cv32_l1_coverage            coverage;
  cv32_l1_perf_collector      perf_collector;

  cv32_l1_sys_monitor         sys_monitor;
  cv32_l1_core_monitor        core_monitor;
  cv32_l1_icache_monitor      icache_monitor;
  cv32_l1_dcache_monitor      dcache_monitor;
  cv32_l1_mem_monitor         mem_monitor;
  cv32_l1_domino_wbuf_monitor domino_wbuf_monitor;
  cv32_l1_mshr_rtab_monitor   mshr_rtab_monitor;
  cv32_l1_plru_monitor        plru_monitor;
  cv32_l1_arbiter_monitor     arbiter_monitor;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);

    if (!uvm_config_db#(cv32_l1_config)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("NO_CFG", "cv32_l1_config not found")
    end

    uvm_config_db#(cv32_l1_config)::set(this, "*", "cfg", cfg);

    ctrl_agent          = cv32_l1_ctrl_agent::type_id::create("ctrl_agent", this);
    scoreboard          = cv32_l1_scoreboard::type_id::create("scoreboard", this);
    coverage            = cv32_l1_coverage::type_id::create("coverage", this);
    perf_collector      = cv32_l1_perf_collector::type_id::create("perf_collector", this);

    sys_monitor         = cv32_l1_sys_monitor::type_id::create("sys_monitor", this);
    core_monitor        = cv32_l1_core_monitor::type_id::create("core_monitor", this);
    icache_monitor      = cv32_l1_icache_monitor::type_id::create("icache_monitor", this);
    dcache_monitor      = cv32_l1_dcache_monitor::type_id::create("dcache_monitor", this);
    mem_monitor         = cv32_l1_mem_monitor::type_id::create("mem_monitor", this);
    domino_wbuf_monitor = cv32_l1_domino_wbuf_monitor::type_id::create("domino_wbuf_monitor", this);
    mshr_rtab_monitor   = cv32_l1_mshr_rtab_monitor::type_id::create("mshr_rtab_monitor", this);
    plru_monitor        = cv32_l1_plru_monitor::type_id::create("plru_monitor", this);
    arbiter_monitor     = cv32_l1_arbiter_monitor::type_id::create("arbiter_monitor", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);

    sys_monitor.sys_ap.connect(scoreboard.sys_export);
    sys_monitor.sys_ap.connect(coverage.sys_export);
    sys_monitor.sys_ap.connect(perf_collector.sys_export);

    core_monitor.core_ap.connect(scoreboard.core_export);
    core_monitor.core_ap.connect(perf_collector.core_export);
    core_monitor.core_ap.connect(coverage.core_export);

    mem_monitor.mem_ap.connect(scoreboard.mem_export);
    mem_monitor.mem_ap.connect(perf_collector.mem_export);
    mem_monitor.mem_ap.connect(coverage.mem_export);

    icache_monitor.event_ap.connect(scoreboard.event_export);
    icache_monitor.event_ap.connect(perf_collector.event_export);
    icache_monitor.event_ap.connect(coverage.event_export);

    dcache_monitor.event_ap.connect(scoreboard.event_export);
    dcache_monitor.event_ap.connect(perf_collector.event_export);
    dcache_monitor.event_ap.connect(coverage.event_export);

    domino_wbuf_monitor.event_ap.connect(scoreboard.event_export);
    domino_wbuf_monitor.event_ap.connect(perf_collector.event_export);
    domino_wbuf_monitor.event_ap.connect(coverage.event_export);

    mshr_rtab_monitor.event_ap.connect(coverage.event_export);
    plru_monitor.event_ap.connect(coverage.event_export);
    arbiter_monitor.event_ap.connect(coverage.event_export);
  endfunction
endclass : cv32_l1_env
