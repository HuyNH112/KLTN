// =============================================================================
// uvm_p3_dcache_directed_test.sv
// Test ID: U4-02 — L1 DCache Directed Verification (8 KB, 2-Way PLRU, 64B Line)
// Verifies Load/Store 1B/2B/4B, Even/Odd 64b Lanes, Misaligned Split & RAW
// =============================================================================

class uvm_p3_dcache_directed_test extends cv32_l1_phase3_base_test;
  `uvm_component_utils(uvm_p3_dcache_directed_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg.bench_name = "p3_dcache_directed";
  endfunction

  task run_phase(uvm_phase phase);
    string result;

    phase.raise_objection(this);
    apply_axi_and_soc_config();

    run_basic_program_to_done();
    check_dcache_directed();
    env.scoreboard.report_final();

    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_p3_dcache_directed_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_p3_dcache_directed_test", result,
      env.scoreboard.strict_error_count, env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed())
      `uvm_fatal("U4_DCACHE", "uvm_p3_dcache_directed_test failed")

    `uvm_info("U4_DCACHE", $sformatf(
      "[UVM][U4_DCACHE_DIRECTED][PASS] loads=%0d stores=%0d dc_rd_miss=%0d dc_wr_miss=%0d load_cmp=%0d mismatch=%0d",
      env.scoreboard.load_accept_count,
      env.scoreboard.store_accept_count,
      cfg.perf_vif.read_miss_count,
      cfg.perf_vif.write_miss_count,
      env.scoreboard.load_data_compare_count,
      env.scoreboard.data_mismatch_count
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_p3_dcache_directed_test
