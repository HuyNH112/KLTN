// =============================================================================
// uvm_p3_reset_basic_test.sv
// Test ID: U2-01 — Mid-Flight Reset Recovery & Full Clean Re-Boot Verification
// =============================================================================

class uvm_p3_reset_basic_test extends cv32_l1_phase3_base_test;
  `uvm_component_utils(uvm_p3_reset_basic_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    cv32_l1_reset_seq         rst_seq;
    cv32_l1_basic_program_seq prog_seq;
    cv32_l1_ctrl_txn          mid_rst_txn;
    string                    result;

    phase.raise_objection(this);
    apply_axi_and_soc_config();

    // 1. Initial boot + let CPU enter active AXI4 refill traffic
    rst_seq     = cv32_l1_reset_seq::type_id::create("rst_seq");
    rst_seq.cfg = cfg;
    rst_seq.body();

    cfg.sys_vif.fetch_enable = 1'b1;
    repeat (120) @(posedge cfg.sys_vif.clk);

    // 2. Inject Mid-Flight Reset via Active Control Agent during AXI transfer
    `uvm_info("U2_RESET", "Injecting Mid-Flight Reset (CTRL_MID_FLIGHT_RESET) during active execution...", UVM_LOW)
    mid_rst_txn             = cv32_l1_ctrl_txn::type_id::create("mid_rst_txn");
    mid_rst_txn.op          = CTRL_MID_FLIGHT_RESET;
    mid_rst_txn.hold_cycles = 12;
    env.ctrl_agent.driver.drive_ctrl_txn(mid_rst_txn);

    // Clear scoreboard reference memory for clean post-reset run
    env.scoreboard.architectural_mem.delete();

    // 3. Full post-reset execution to completion & GOLDEN_SIG check
    prog_seq     = cv32_l1_basic_program_seq::type_id::create("prog_seq");
    prog_seq.cfg = cfg;
    prog_seq.body();

    check_reset_basic();
    env.scoreboard.report_final();

    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_p3_reset_basic_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_p3_reset_basic_test", result,
      env.scoreboard.strict_error_count,
      env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed()) begin
      `uvm_fatal("U2_RESET", "uvm_p3_reset_basic_test failed")
    end

    `uvm_info("U2_RESET", $sformatf(
      "[UVM][U2_RESET_BASIC][PASS] cycles=%0d sig=0x%08x load_cmp=%0d mismatch=%0d",
      cfg.perf_vif.cycle_count, cfg.sys_vif.mb_signature,
      env.scoreboard.load_data_compare_count, env.scoreboard.data_mismatch_count
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_p3_reset_basic_test
