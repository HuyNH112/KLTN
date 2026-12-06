// =============================================================================
// uvm_full_l1_basic_test.sv
// Phase U1 Full-System UVM Sanity Test for cv32e40p_with_cache
// Runs compiled RISC-V firmware (test_int_suite_64b.hex) & verifies GOLDEN_SIG
// =============================================================================

class uvm_full_l1_basic_test extends cv32_l1_base_test;
  `uvm_component_utils(uvm_full_l1_basic_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    cv32_l1_reset_seq         rst_seq;
    cv32_l1_basic_program_seq prog_seq;
    string                    result;

    phase.raise_objection(this);

    apply_axi_and_soc_config();

    rst_seq      = cv32_l1_reset_seq::type_id::create("rst_seq");
    prog_seq     = cv32_l1_basic_program_seq::type_id::create("prog_seq");
    rst_seq.cfg  = cfg;
    prog_seq.cfg = cfg;

    rst_seq.body();
    prog_seq.body();

    if (cfg.perf_vif.instr_access_count == 0) begin
      env.scoreboard.set_counter_error("No instruction access accepted");
    end
    if (cfg.has_icache() &&
        (cfg.perf_vif.icache_miss_count == 0 || cfg.perf_vif.icache_refill_count == 0)) begin
      env.scoreboard.set_counter_error("No I-Cache miss/refill observed");
    end
    if (cfg.perf_vif.core_load_count == 0 || cfg.perf_vif.core_store_count == 0) begin
      env.scoreboard.set_counter_error("No D-Cache load/store observed");
    end

    env.scoreboard.report_final();
    env.coverage.note_phase1_skeleton_only();

    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_full_l1_basic_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_full_l1_basic_test",
      result,
      env.scoreboard.strict_error_count,
      env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed()) begin
      `uvm_info("FULL_L1_BASIC", "[UVM][FULL_L1_BASIC][FAIL]", UVM_LOW)
      phase.drop_objection(this);
      `uvm_fatal("FULL_L1_BASIC", "UVM Full L1 basic sanity test failed")
    end

    `uvm_info("FULL_L1_BASIC", $sformatf(
      "[UVM][FULL_L1_BASIC][PASS] cycles=%0d sig=0x%08x ic_hit=%0d ic_miss=%0d dc_rd_miss=%0d dc_wr_miss=%0d domino_fire=%0d",
      cfg.perf_vif.cycle_count,
      cfg.sys_vif.mb_signature,
      cfg.perf_vif.icache_hit_count,
      cfg.perf_vif.icache_miss_count,
      cfg.perf_vif.read_miss_count,
      cfg.perf_vif.write_miss_count,
      cfg.perf_vif.domino_fire_count
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_full_l1_basic_test
