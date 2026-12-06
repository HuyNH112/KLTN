// =============================================================================
// uvm_soc_sideband_smoke_test.sv
// Test ID: U2-02 — Active Sideband & Protocol Smoke Test (SMK-002 .. SMK-008)
// Verifies Uncacheable MMIO, AW/W Lead, SLVERR/DECERR, WBUF/ICache Safe Flush,
// WFI/IRQ11/IRQ16, Debug Halt/Resume, and Domino Prefetcher Port 1 under UVM
// =============================================================================

class uvm_soc_sideband_smoke_test extends cv32_l1_base_test;
  `uvm_component_utils(uvm_soc_sideband_smoke_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg.bench_name  = "soc_sideband_smoke";
    cfg.max_cycles  = 200000;
    cfg.cfg_prefetch_en = 1'b0;
  endfunction

  task run_phase(uvm_phase phase);
    cv32_l1_reset_seq          rst_seq;
    cv32_l1_basic_program_seq  prog_seq;
    cv32_l1_smoke_sideband_seq smk_seq;
    string                     result;

    phase.raise_objection(this);
    apply_axi_and_soc_config();

    rst_seq     = cv32_l1_reset_seq::type_id::create("rst_seq");
    prog_seq    = cv32_l1_basic_program_seq::type_id::create("prog_seq");
    smk_seq     = cv32_l1_smoke_sideband_seq::type_id::create("smk_seq");
    rst_seq.cfg  = cfg;
    prog_seq.cfg = cfg;
    smk_seq.cfg  = cfg;
    smk_seq.sb   = env.scoreboard;

    rst_seq.body();

    fork
      prog_seq.body();
      smk_seq.start(env.ctrl_agent.sequencer);
    join

    if (env.scoreboard.ic_instr_err_observed_count == 0)
      env.scoreboard.set_counter_error("Expected ic_instr_err_o during SMK-004c");
    if (env.scoreboard.dc_data_err_observed_count == 0)
      env.scoreboard.set_counter_error("Expected dc_data_err_o during SMK-004a/b/d");
    if (env.scoreboard.ic_flush_ack_observed_count < 2)
      env.scoreboard.set_counter_error("Expected >=2 ic_flush_ack_o pulses (idle + mid-refill)");
    if (env.scoreboard.domino_fire_observed_count < 3)
      env.scoreboard.set_counter_error("Expected >=3 Domino fires during SMK-008");

    env.scoreboard.report_final();
    env.coverage.note_phase1_skeleton_only();

    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_soc_sideband_smoke_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_soc_sideband_smoke_test", result,
      env.scoreboard.strict_error_count,
      env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed()) begin
      `uvm_fatal("U2_SIDEBAND_SMK", "uvm_soc_sideband_smoke_test failed")
    end

    `uvm_info("U2_SIDEBAND_SMK", $sformatf(
      "[UVM][U2_SIDEBAND_SMOKE][PASS] cycles=%0d mmio_rd=%0d mmio_wr=%0d r_err=%0d b_err=%0d flush_ack=%0d dom_fire=%0d",
      cfg.perf_vif.cycle_count,
      cfg.mem_vif.stat_mmio_rd_cnt,
      cfg.mem_vif.stat_mmio_wr_cnt,
      cfg.mem_vif.stat_err_r_cnt,
      cfg.mem_vif.stat_err_b_cnt,
      env.scoreboard.ic_flush_ack_observed_count,
      env.scoreboard.domino_fire_observed_count
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_soc_sideband_smoke_test
