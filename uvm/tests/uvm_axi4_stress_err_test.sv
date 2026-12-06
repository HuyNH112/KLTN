// =============================================================================
// uvm_axi4_stress_err_test.sv
// Test ID: U2-03 — Dynamic Pseudo-Random AXI4 Delays, R-Interleave & B-Reorder
// Uses $urandom_range(seed) + Active Control Sequencer over test_int_suite_64b
// =============================================================================

class uvm_axi4_stress_err_test extends cv32_l1_base_test;
  `uvm_component_utils(uvm_axi4_stress_err_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg.bench_name  = "axi4_stress_err";
    cfg.max_cycles  = 150000;
  endfunction

  task run_phase(uvm_phase phase);
    cv32_l1_reset_seq         rst_seq;
    cv32_l1_basic_program_seq prog_seq;
    cv32_l1_axi_stress_seq    stress_seq;
    string                    result;

    phase.raise_objection(this);
    apply_axi_and_soc_config();

    rst_seq        = cv32_l1_reset_seq::type_id::create("rst_seq");
    prog_seq       = cv32_l1_basic_program_seq::type_id::create("prog_seq");
    stress_seq     = cv32_l1_axi_stress_seq::type_id::create("stress_seq");
    rst_seq.cfg    = cfg;
    prog_seq.cfg   = cfg;
    stress_seq.cfg = cfg;

    rst_seq.body();

    fork
      prog_seq.body();
      stress_seq.start(env.ctrl_agent.sequencer);
    join

    if (cfg.perf_vif.axi_r_interleave_count == 0) begin
      env.scoreboard.set_counter_error("Expected non-zero AXI4 R-beat interleaving under stress");
    end

    env.scoreboard.report_final();
    env.coverage.note_phase1_skeleton_only();

    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_axi4_stress_err_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_axi4_stress_err_test", result,
      env.scoreboard.strict_error_count,
      env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed()) begin
      `uvm_fatal("U2_AXI_STRESS", "uvm_axi4_stress_err_test failed")
    end

    `uvm_info("U2_AXI_STRESS", $sformatf(
      "[UVM][U2_AXI4_STRESS][PASS] cycles=%0d sig=0x%08x r_interleaves=%0d arb_contentions=%0d load_cmp=%0d mismatch=%0d",
      cfg.perf_vif.cycle_count,
      cfg.sys_vif.mb_signature,
      cfg.perf_vif.axi_r_interleave_count,
      cfg.perf_vif.l2_arb_contention_count,
      env.scoreboard.load_data_compare_count,
      env.scoreboard.data_mismatch_count
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_axi4_stress_err_test
