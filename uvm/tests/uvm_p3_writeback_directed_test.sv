// =============================================================================
// uvm_p3_writeback_directed_test.sv
// Test ID: U4-03 — Dual-Pass Write-Back (WB) vs Write-Through (WT) Contrast Test
// Pass 1: cfg_default_wb=1 (8-beat dirty eviction bursts AWLEN=7)
// Pass 2: cfg_default_wb=0 (Write-Through coalescing WBUF AWLEN=0 + WBUF flush)
// =============================================================================

class uvm_p3_writeback_directed_test extends cv32_l1_phase3_base_test;
  `uvm_component_utils(uvm_p3_writeback_directed_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg.bench_name = "p3_writeback_wb_vs_wt";
  endfunction

  task run_phase(uvm_phase phase);
    cv32_l1_ctrl_txn wbuf_txn;
    int unsigned     wb_aw_cnt, wb_w_cnt, wb_cyc;
    int unsigned     wt_aw_cnt, wt_w_cnt, wt_cyc;
    string           result;

    phase.raise_objection(this);

    // -------------------------------------------------------------------------
    // Pass 1: Write-Back Policy (cfg_default_wb = 1)
    // -------------------------------------------------------------------------
    cfg.cfg_default_wb = 1'b1;
    apply_axi_and_soc_config();
    `uvm_info("U4_WB_WT", "Pass 1/2: Running in Write-Back mode (cfg_default_wb=1)...", UVM_LOW)
    run_basic_program_to_done();
    check_reset_basic();

    wb_aw_cnt = env.scoreboard.dcache_write_addr_count;
    wb_w_cnt  = env.scoreboard.dcache_write_data_count;
    wb_cyc    = cfg.perf_vif.cycle_count;

    if (wb_w_cnt != 8 * wb_aw_cnt)
      env.scoreboard.set_counter_error($sformatf("WB Pass: expected 8 W-beats per AW, got W=%0d AW=%0d", wb_w_cnt, wb_aw_cnt));

    // -------------------------------------------------------------------------
    // Pass 2: Write-Through Policy (cfg_default_wb = 0)
    // -------------------------------------------------------------------------
    reload_and_reset_for_next_pass(cfg.cfg_prefetch_en, 1'b0);
    `uvm_info("U4_WB_WT", "Pass 2/2: Running in Write-Through mode (cfg_default_wb=0)...", UVM_LOW)
    run_basic_program_to_done();

    wbuf_txn    = cv32_l1_ctrl_txn::type_id::create("wbuf_txn");
    wbuf_txn.op = CTRL_WBUF_FLUSH_SYNC;
    env.ctrl_agent.driver.drive_ctrl_txn(wbuf_txn);

    wt_aw_cnt = env.scoreboard.dcache_write_addr_count - wb_aw_cnt;
    wt_w_cnt  = env.scoreboard.dcache_write_data_count - wb_w_cnt;
    wt_cyc    = cfg.perf_vif.cycle_count;

    check_writeback_directed();
    env.scoreboard.report_final();

    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_p3_writeback_directed_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_p3_writeback_directed_test", result,
      env.scoreboard.strict_error_count, env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed())
      `uvm_fatal("U4_WB_WT", "uvm_p3_writeback_directed_test failed")

    `uvm_info("U4_WB_WT", $sformatf(
      "[UVM][U4_WB_VS_WT][PASS] WB(cyc=%0d aw=%0d w=%0d) vs WT(cyc=%0d aw=%0d w=%0d) total_load_cmp=%0d mismatch=%0d",
      wb_cyc, wb_aw_cnt, wb_w_cnt, wt_cyc, wt_aw_cnt, wt_w_cnt,
      env.scoreboard.load_data_compare_count, env.scoreboard.data_mismatch_count
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_p3_writeback_directed_test
