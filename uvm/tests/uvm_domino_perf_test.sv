// =============================================================================
// uvm_domino_perf_test.sv
// Test ID: U4-05 — Domino Temporal Prefetcher Benchmark Suite (WL-1 .. WL-4)
// Runs Baseline (PF=0) vs Domino (PF=1) back-to-back on test_domino_wl_64b.hex,
// verifies signatures, checks IEEE CAL 2017 targets, and writes domino_wl_detail.csv
// =============================================================================

class uvm_domino_perf_test extends cv32_l1_phase3_base_test;
  `uvm_component_utils(uvm_domino_perf_test)

  string wl_csv_file = "C:/KLTN/work/uvm/results/domino_wl_detail.csv";

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    string plus_str;
    super.build_phase(phase);
    cfg.bench_name      = "domino_wl_suite";
    cfg.max_cycles      = 200000;
    cfg.cfg_prefetch_en = 1'b0;
    if ($value$plusargs("uvm_domino_wl_csv_file=%s", plus_str)) wl_csv_file = plus_str;
  endfunction

  task run_single_wl_pass(input bit en_domino, output domino_wl_stat_t stats[1:4]);
    cv32_l1_reset_seq         rst_seq;
    cv32_l1_basic_program_seq prog_seq;
    cv32_l1_domino_wl_seq     wl_seq;

    rst_seq               = cv32_l1_reset_seq::type_id::create("rst_seq");
    prog_seq              = cv32_l1_basic_program_seq::type_id::create("prog_seq");
    wl_seq                = cv32_l1_domino_wl_seq::type_id::create("wl_seq");
    rst_seq.cfg           = cfg;
    prog_seq.cfg          = cfg;
    wl_seq.cfg            = cfg;
    wl_seq.enable_domino  = en_domino;

    rst_seq.body();

    fork
      prog_seq.body();
      wl_seq.start(env.ctrl_agent.sequencer);
    join

    check_reset_basic();
    for (int w = 1; w <= 4; w++) begin
      stats[w]     = wl_seq.res[w];
      stats[w].sig = cfg.sys_vif.mmio_wl_sig[w];
    end
  endtask

  task run_phase(uvm_phase phase);
    domino_wl_stat_t stat_nopf[1:4];
    domino_wl_stat_t stat_dom [1:4];
    string           wl_names [1:4];
    int              fd;
    string           result;

    wl_names[1] = "WL-1_PointerChase";
    wl_names[2] = "WL-2_DivergentMHT2";
    wl_names[3] = "WL-3_HighLatDRAM";
    wl_names[4] = "WL-4_BaseControl";

    phase.raise_objection(this);
    apply_axi_and_soc_config();

    `uvm_info("U4_DOMINO", "[PASS 1/2] Executing WL-1..WL-4 Baseline (cfg_prefetch_en=0)...", UVM_LOW)
    run_single_wl_pass(1'b0, stat_nopf);

    reload_and_reset_for_next_pass(1'b0, 1'b1);

    `uvm_info("U4_DOMINO", "[PASS 2/2] Executing WL-1..WL-4 with Domino Prefetcher (cfg_prefetch_en=1)...", UVM_LOW)
    run_single_wl_pass(1'b1, stat_dom);

    fd = $fopen(wl_csv_file, "w");
    if (fd != 0) begin
      $fwrite(fd, "workload,cycles_pf0,cycles_pf1,miss_pf0,miss_pf1,pf_issued,useful,miss_coverage_pct,accuracy_pct,overpred_pct,timeliness_pct,speedup,signature\n");
    end

    for (int w = 1; w <= 4; w++) begin
      int  covered, overpred;
      real cov_pct, acc_pct, over_pct, time_pct, speedup;

      if (stat_nopf[w].sig !== stat_dom[w].sig || stat_dom[w].sig == 32'h0) begin
        env.scoreboard.set_counter_error($sformatf(
          "Signature mismatch on %s: PF0=0x%08x PF1=0x%08x",
          wl_names[w], stat_nopf[w].sig, stat_dom[w].sig
        ));
      end

      covered  = (stat_nopf[w].rd_misses >= stat_dom[w].rd_misses)
                 ? (stat_nopf[w].rd_misses - stat_dom[w].rd_misses) : 0;
      overpred = (stat_dom[w].pf_issued >= covered)
                 ? (stat_dom[w].pf_issued - covered) : 0;

      cov_pct  = (stat_nopf[w].rd_misses > 0)
                 ? (100.0 * real'(covered) / real'(stat_nopf[w].rd_misses)) : 0.0;
      acc_pct  = (stat_dom[w].pf_issued > 0)
                 ? (100.0 * real'(covered) / real'(stat_dom[w].pf_issued)) : 100.0;
      over_pct = (stat_nopf[w].rd_misses > 0)
                 ? (100.0 * real'(overpred) / real'(stat_nopf[w].rd_misses)) : 0.0;
      time_pct = (covered > 0)
                 ? (100.0 * real'(stat_dom[w].pf_timely) / real'(covered)) : 100.0;
      if (time_pct > 100.0) time_pct = 100.0;
      speedup  = (stat_dom[w].cycles > 0)
                 ? (real'(stat_nopf[w].cycles) / real'(stat_dom[w].cycles)) : 1.0;

      `uvm_info("U4_DOMINO", $sformatf(
        "[UVM][DOMINO_WL] %-18s | cyc: %0d -> %0d (%0.2fx) | miss: %0d -> %0d (Cov=%0.1f%%) | pf=%0d Acc=%0.1f%% Over=%0.1f%% Timely=%0.1f%% | sig=0x%08x",
        wl_names[w], stat_nopf[w].cycles, stat_dom[w].cycles, speedup,
        stat_nopf[w].rd_misses, stat_dom[w].rd_misses, cov_pct,
        stat_dom[w].pf_issued, acc_pct, over_pct, time_pct, stat_dom[w].sig
      ), UVM_LOW)

      if (fd != 0) begin
        $fwrite(fd, "%s,%0d,%0d,%0d,%0d,%0d,%0d,%0.2f,%0.2f,%0.2f,%0.2f,%0.4f,0x%08x\n",
                wl_names[w], stat_nopf[w].cycles, stat_dom[w].cycles,
                stat_nopf[w].rd_misses, stat_dom[w].rd_misses,
                stat_dom[w].pf_issued, covered, cov_pct, acc_pct, over_pct, time_pct,
                speedup, stat_dom[w].sig);
      end

      if (w == 1 && cov_pct < 85.0)
        env.scoreboard.set_counter_error($sformatf("WL-1 coverage %0.1f%% < 85%%", cov_pct));
      if (w == 2 && cov_pct < 55.0)
        env.scoreboard.set_counter_error($sformatf("WL-2 coverage %0.1f%% < 55%%", cov_pct));
      if (w == 3 && (cov_pct < 80.0 || speedup < 1.20))
        env.scoreboard.set_counter_error($sformatf("WL-3 cov=%0.1f%% speedup=%0.2fx below target", cov_pct, speedup));
      if (w == 4 && overpred > 0)
        env.scoreboard.set_counter_error($sformatf("WL-4 unexpected overpredictions=%0d", overpred));
    end

    if (fd != 0) $fclose(fd);

    env.scoreboard.report_final();
    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_domino_perf_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_domino_perf_test", result,
      env.scoreboard.strict_error_count, env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed())
      `uvm_fatal("U4_DOMINO", "uvm_domino_perf_test failed")

    `uvm_info("U4_DOMINO", $sformatf("[UVM][U4_DOMINO_PERF][PASS] csv=%s", wl_csv_file), UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass : uvm_domino_perf_test
