// =============================================================================
// cv32_l1_phase3_test_utils.sv
// Phase U4 Directed Test Base Class & Comprehensive Subsystem Checkers
// =============================================================================

class cv32_l1_phase3_base_test extends cv32_l1_base_test;
  `uvm_component_utils(cv32_l1_phase3_base_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task reload_and_reset_for_next_pass(bit pf_en, bit wb_en);
    cfg.cfg_prefetch_en         = pf_en;
    cfg.cfg_default_wb          = wb_en;
    cfg.sys_vif.cfg_prefetch_en = pf_en;
    cfg.sys_vif.cfg_default_wb  = wb_en;

    cfg.sys_vif.rst_n           = 1'b0;
    cfg.sys_vif.fetch_enable    = 1'b0;
    cfg.sys_vif.reload_hex_en   = 1'b1;
    @(posedge cfg.sys_vif.clk);
    cfg.sys_vif.reload_hex_en   = 1'b0;

    // Reset scoreboard state for clean second pass
    env.scoreboard.saw_done          = 1'b0;
    env.scoreboard.saw_pass          = 1'b0;
    env.scoreboard.final_checks_done = 1'b0;
    env.scoreboard.architectural_mem.delete();
  endtask

  task run_basic_program_to_done();
    cv32_l1_reset_seq         rst_seq;
    cv32_l1_basic_program_seq prog_seq;

    rst_seq      = cv32_l1_reset_seq::type_id::create("rst_seq");
    prog_seq     = cv32_l1_basic_program_seq::type_id::create("prog_seq");
    rst_seq.cfg  = cfg;
    prog_seq.cfg = cfg;

    rst_seq.body();
    prog_seq.body();
  endtask

  function void check_reset_basic();
    if (!cfg.sys_vif.done)            env.scoreboard.set_counter_error("Reset/basic: done did not assert");
    if (!cfg.sys_vif.pass)            env.scoreboard.set_counter_error("Reset/basic: pass did not assert");
    if (cfg.sys_vif.timeout_seen)     env.scoreboard.set_counter_error("Reset/basic: timeout observed");
    if (cfg.sys_vif.critical_xz_seen) env.scoreboard.set_counter_error("Reset/basic: critical X/Z observed");
  endfunction

  function void check_icache_directed();
    check_reset_basic();
    if (env.scoreboard.instr_accept_count < 1000)
      env.scoreboard.set_counter_error($sformatf("ICache: instr_accept_count=%0d (<1000)", env.scoreboard.instr_accept_count));
    if (env.scoreboard.icache_read_req_count == 0)
      env.scoreboard.set_counter_error("ICache: no AXI4 AR refill observed");
    if (env.scoreboard.icache_read_req_count != env.scoreboard.icache_read_rsp_last_count)
      env.scoreboard.set_counter_error($sformatf(
        "ICache: AR req (%0d) != RLAST (%0d)",
        env.scoreboard.icache_read_req_count, env.scoreboard.icache_read_rsp_last_count
      ));
    if (env.scoreboard.icache_read_rsp_count != 8 * env.scoreboard.icache_read_req_count)
      env.scoreboard.set_counter_error($sformatf(
        "ICache: R beats (%0d) != 8 * AR req (%0d)",
        env.scoreboard.icache_read_rsp_count, env.scoreboard.icache_read_req_count
      ));
    if (env.coverage.cov_hits["ICACHE_HIT"] == 0 ||
        env.coverage.cov_hits["ICACHE_MISS"] == 0 ||
        env.coverage.cov_hits["ICACHE_REFILL_LINE_LEN7"] == 0)
      env.scoreboard.set_counter_error("ICache: missing ICACHE_HIT / ICACHE_MISS / ICACHE_REFILL_LINE_LEN7 coverage bins");
  endfunction

  function void check_dcache_directed();
    check_reset_basic();
    if (env.scoreboard.load_accept_count == 0 || env.scoreboard.store_accept_count == 0)
      env.scoreboard.set_counter_error("DCache: missing load/store accepts");
    if (env.scoreboard.load_accept_count != env.scoreboard.load_rsp_count)
      env.scoreboard.set_counter_error($sformatf(
        "DCache: load_accept (%0d) != load_rsp (%0d)",
        env.scoreboard.load_accept_count, env.scoreboard.load_rsp_count
      ));
    if (env.scoreboard.store_accept_count != env.scoreboard.store_rsp_count)
      env.scoreboard.set_counter_error($sformatf(
        "DCache: store_accept (%0d) != store_rsp (%0d)",
        env.scoreboard.store_accept_count, env.scoreboard.store_rsp_count
      ));
    if (env.scoreboard.dcache_read_req_count == 0 ||
        env.scoreboard.dcache_read_req_count != env.scoreboard.dcache_read_rsp_last_count)
      env.scoreboard.set_counter_error("DCache: AXI4 AR/RLAST mismatch");
    if (env.scoreboard.data_mismatch_count > 0)
      env.scoreboard.set_counter_error("DCache: byte-level shadow memory mismatch observed");
    if (env.coverage.cov_hits["CORE_LOAD_WORD"] == 0 ||
        env.coverage.cov_hits["CORE_LOAD_HALF"] == 0 ||
        env.coverage.cov_hits["CORE_LOAD_BYTE"] == 0 ||
        env.coverage.cov_hits["CORE_STORE_WORD"] == 0 ||
        env.coverage.cov_hits["CORE_STORE_HALF"] == 0 ||
        env.coverage.cov_hits["CORE_STORE_BYTE"] == 0 ||
        env.coverage.cov_hits["CORE_ACCESS_EVEN_WORD"] == 0 ||
        env.coverage.cov_hits["CORE_ACCESS_ODD_WORD"] == 0)
      env.scoreboard.set_counter_error("DCache: missing sub-word or even/odd word lane coverage");
  endfunction

  function void check_writeback_directed();
    check_reset_basic();
    if (env.scoreboard.dcache_write_addr_count == 0 ||
        env.scoreboard.dcache_write_addr_count != env.scoreboard.dcache_write_rsp_count)
      env.scoreboard.set_counter_error("Write-Back/Write-Through: AXI4 AW/B count mismatch");
    if (env.coverage.cov_hits["POLICY_STORE_WB"] == 0 ||
        env.coverage.cov_hits["POLICY_STORE_WT"] == 0 ||
        env.coverage.cov_hits["DCACHE_WRITEBACK_BURST8"] == 0 ||
        env.coverage.cov_hits["DCACHE_UNCACHED_AW_LEN0"] == 0)
      env.scoreboard.set_counter_error("Write-Back/Write-Through: missing WB burst-8 or WT len-0 coverage");
  endfunction

  function void check_corner_ordering();
    check_reset_basic();
    if (env.scoreboard.data_mismatch_count > 0)
      env.scoreboard.set_counter_error("Ordering: data mismatch observed");
    if (env.scoreboard.load_accept_count != env.scoreboard.load_rsp_count ||
        env.scoreboard.store_accept_count != env.scoreboard.store_rsp_count)
      env.scoreboard.set_counter_error("Ordering: pending OBI load/store mismatch");
    if (env.coverage.cov_hits["CORE_LOAD_MISALIGNED_SPLIT"] == 0 ||
        env.coverage.cov_hits["CORE_STORE_MISALIGNED_SPLIT"] == 0)
      env.scoreboard.set_counter_error("Ordering: missing misaligned 2-beat OBI split coverage");
    if (env.coverage.cov_hits["L2_ARB_CONTENTION"] == 0 ||
        env.coverage.cov_hits["AXI_R_INTERLEAVE"] == 0)
      env.scoreboard.set_counter_error("Ordering: missing L2 contention or R-beat interleave under stress");
  endfunction
endclass : cv32_l1_phase3_base_test
