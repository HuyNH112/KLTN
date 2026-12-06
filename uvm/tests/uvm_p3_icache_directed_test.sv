// =============================================================================
// uvm_p3_icache_directed_test.sv
// Test ID: U4-01 — L1 ICache Directed Verification (8 KB, 2-Way PLRU, 64B Line)
// Verifies Hit/Miss/Refill 8-beat invariant, hit-rate >= 95%, and safe flush
// =============================================================================

class uvm_p3_icache_directed_test extends cv32_l1_phase3_base_test;
  `uvm_component_utils(uvm_p3_icache_directed_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg.bench_name = "p3_icache_directed";
  endfunction

  task run_phase(uvm_phase phase);
    cv32_l1_ctrl_txn flush_txn;
    string           result;

    phase.raise_objection(this);
    apply_axi_and_soc_config();

    run_basic_program_to_done();

    // Verify safe ICache flush handshake at end of program
    flush_txn    = cv32_l1_ctrl_txn::type_id::create("flush_txn");
    flush_txn.op = CTRL_IC_FLUSH_IDLE;
    env.ctrl_agent.driver.drive_ctrl_txn(flush_txn);

    check_icache_directed();
    if (env.scoreboard.ic_flush_ack_observed_count == 0)
      env.scoreboard.set_counter_error("ICache: safe flush ack not observed");

    env.scoreboard.report_final();
    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_p3_icache_directed_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_p3_icache_directed_test", result,
      env.scoreboard.strict_error_count, env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed())
      `uvm_fatal("U4_ICACHE", "uvm_p3_icache_directed_test failed")

    `uvm_info("U4_ICACHE", $sformatf(
      "[UVM][U4_ICACHE_DIRECTED][PASS] ifetch=%0d ic_hit=%0d ic_miss=%0d ic_ar=%0d ic_r_beats=%0d flush_ack=%0d",
      env.scoreboard.instr_accept_count,
      cfg.perf_vif.icache_hit_count,
      cfg.perf_vif.icache_miss_count,
      env.scoreboard.icache_read_req_count,
      env.scoreboard.icache_read_rsp_count,
      env.scoreboard.ic_flush_ack_observed_count
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_p3_icache_directed_test
