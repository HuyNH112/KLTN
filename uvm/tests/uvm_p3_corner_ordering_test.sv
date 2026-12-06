// =============================================================================
// uvm_p3_corner_ordering_test.sv
// Test ID: U4-04 — ROB DEPTH=2 In-Order & Hit-Under-Miss / WBUF / MSHR Ordering
// Runs with asymmetric AXI4 delays, R-interleaving & L2 contention
// =============================================================================

class uvm_p3_corner_ordering_test extends cv32_l1_phase3_base_test;
  `uvm_component_utils(uvm_p3_corner_ordering_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg.bench_name       = "p3_corner_ordering";
    cfg.cfg_ar_delay     = 2;
    cfg.cfg_r_latency    = 4;
    cfg.cfg_r_beat_gap   = 1;
    cfg.cfg_aw_delay     = 3;
    cfg.cfg_w_delay      = 1;
    cfg.cfg_b_latency    = 2;
    cfg.cfg_interleave_r = 1'b1;
    cfg.cfg_b_reorder    = 1'b1;
    cfg.cfg_b_id0_extra  = 6;
  endfunction

  task run_phase(uvm_phase phase);
    string result;

    phase.raise_objection(this);
    apply_axi_and_soc_config();

    run_basic_program_to_done();
    check_corner_ordering();
    env.scoreboard.report_final();

    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_p3_corner_ordering_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_p3_corner_ordering_test", result,
      env.scoreboard.strict_error_count, env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed())
      `uvm_fatal("U4_ORDERING", "uvm_p3_corner_ordering_test failed")

    `uvm_info("U4_ORDERING", $sformatf(
      "[UVM][U4_CORNER_ORDERING][PASS] cycles=%0d r_interleave=%0d arb_contention=%0d load_cmp=%0d mismatch=%0d",
      cfg.perf_vif.cycle_count,
      cfg.perf_vif.axi_r_interleave_count,
      cfg.perf_vif.l2_arb_contention_count,
      env.scoreboard.load_data_compare_count,
      env.scoreboard.data_mismatch_count
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_p3_corner_ordering_test
