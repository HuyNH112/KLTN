// =============================================================================
// uvm_p6_perf_test.sv
// Test ID: U5-01 — 4-Profile AXI4 Latency Sweep & AMAT Matrix Test
// Sweeps NO_WAIT, FIXED_WAIT, LONG_WAIT, and RANDOM_WAIT across cv32e40p_with_cache,
// verifying 100% data coherency and exporting uvm_p6_latency_sweep.csv
// =============================================================================

class uvm_p6_perf_test extends cv32_l1_phase3_base_test;
  `uvm_component_utils(uvm_p6_perf_test)

  string p6_csv_file = "C:/KLTN/work/uvm/results/uvm_p6_latency_sweep.csv";

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    string plus_str;
    super.build_phase(phase);
    cfg.bench_name = "p6_latency_sweep";
    cfg.max_cycles = 250000;
    if ($value$plusargs("uvm_p6_summary_csv_file=%s", plus_str)) p6_csv_file = plus_str;
  endfunction

  task run_profile(
    string prof_name,
    int ar_d, int r_lat, int r_gap,
    int aw_d, int w_d,   int b_lat,
    bit interleave, bit reorder, int b_extra,
    bit use_random_seq,
    int fd
  );
    int unsigned start_cyc, end_cyc, exec_cyc;
    int unsigned start_ic_hit, start_ic_miss, start_ld, start_st, start_rd_miss, start_wr_miss;
    int unsigned start_dom_fire, start_pf_req, start_r_int, start_arb;
    real         ic_hr, dc_hr;

    reload_and_reset_for_next_pass(1'b1, 1'b1);

    cfg.cfg_ar_delay     = ar_d;
    cfg.cfg_r_latency    = r_lat;
    cfg.cfg_r_beat_gap   = r_gap;
    cfg.cfg_aw_delay     = aw_d;
    cfg.cfg_w_delay      = w_d;
    cfg.cfg_b_latency    = b_lat;
    cfg.cfg_interleave_r = interleave;
    cfg.cfg_b_reorder    = reorder;
    cfg.cfg_b_id0_extra  = b_extra;
    apply_axi_and_soc_config();

    start_cyc      = cfg.perf_vif.cycle_count;
    start_ic_hit   = cfg.perf_vif.icache_hit_count;
    start_ic_miss  = cfg.perf_vif.icache_miss_count;
    start_ld       = cfg.perf_vif.core_load_count;
    start_st       = cfg.perf_vif.core_store_count;
    start_rd_miss  = cfg.perf_vif.read_miss_count;
    start_wr_miss  = cfg.perf_vif.write_miss_count;
    start_dom_fire = cfg.perf_vif.domino_fire_count;
    start_pf_req   = cfg.perf_vif.dcache_prefetch_req_count;
    start_r_int    = cfg.perf_vif.axi_r_interleave_count;
    start_arb      = cfg.perf_vif.l2_arb_contention_count;

    if (use_random_seq) begin
      cv32_l1_reset_seq         rst_seq  = cv32_l1_reset_seq::type_id::create("rst_seq");
      cv32_l1_basic_program_seq prog_seq = cv32_l1_basic_program_seq::type_id::create("prog_seq");
      cv32_l1_axi_stress_seq    str_seq  = cv32_l1_axi_stress_seq::type_id::create("str_seq");
      rst_seq.cfg  = cfg;
      prog_seq.cfg = cfg;
      str_seq.cfg  = cfg;
      str_seq.seed = 7;
      rst_seq.body();
      fork
        prog_seq.body();
        str_seq.start(env.ctrl_agent.sequencer);
      join
    end else begin
      run_basic_program_to_done();
    end

    check_reset_basic();

    end_cyc  = cfg.perf_vif.cycle_count;
    exec_cyc = end_cyc - start_cyc;
    env.perf_collector.compute_metrics();

    ic_hr = 100.0 * env.perf_collector.ic_hit_rate;
    dc_hr = 100.0 * env.perf_collector.dc_hit_rate;

    `uvm_info("U5_P6_SWEEP", $sformatf(
      "[UVM][P6_PROFILE] %-12s | cyc=%5d | ic_hit=%0.2f%% dc_hit=%0.2f%% | ld_lat=%0.3f dc_refill=%0.2f | dom_fire=%3d pf_req=%3d | r_int=%3d arb=%2d | sig=0x%08x",
      prof_name, exec_cyc, ic_hr, dc_hr,
      env.perf_collector.ld_lat_avg, env.perf_collector.dc_ref_avg,
      cfg.perf_vif.domino_fire_count - start_dom_fire,
      cfg.perf_vif.dcache_prefetch_req_count - start_pf_req,
      cfg.perf_vif.axi_r_interleave_count - start_r_int,
      cfg.perf_vif.l2_arb_contention_count - start_arb,
      cfg.sys_vif.mb_signature
    ), UVM_LOW)

    if (fd != 0) begin
      $fwrite(fd, "%s,%0d,%0d,%0d,%0.2f,%0.2f,%0.3f,%0.3f,%0.3f,%0d,%0d,%0d,%0d,0x%08x\n",
              prof_name, ar_d, r_lat, exec_cyc, ic_hr, dc_hr,
              env.perf_collector.if_lat_avg, env.perf_collector.ld_lat_avg, env.perf_collector.dc_ref_avg,
              cfg.perf_vif.domino_fire_count - start_dom_fire,
              cfg.perf_vif.dcache_prefetch_req_count - start_pf_req,
              cfg.perf_vif.axi_r_interleave_count - start_r_int,
              cfg.perf_vif.l2_arb_contention_count - start_arb,
              cfg.sys_vif.mb_signature);
    end
  endtask

  task run_phase(uvm_phase phase);
    int    fd;
    string result;

    phase.raise_objection(this);

    fd = $fopen(p6_csv_file, "w");
    if (fd != 0) begin
      $fwrite(fd, "profile,ar_delay,r_latency,exec_cycles,ic_hit_pct,dc_hit_pct,if_lat_avg,ld_lat_avg,dc_refill_avg,domino_fire,port1_pf_req,r_interleaves,arb_contentions,signature\n");
    end

    // 1. NO_WAIT (0-delay L2 BRAM baseline)
    run_profile("NO_WAIT",     0,  0, 0, 0, 0, 0, 1'b0, 1'b0, 0, 1'b0, fd);

    // 2. FIXED_WAIT (L2 Pipelined SRAM latency)
    run_profile("FIXED_WAIT",  3,  6, 1, 2, 2, 3, 1'b1, 1'b1, 6, 1'b0, fd);

    // 3. LONG_WAIT (External DDR / MIG controller latency)
    run_profile("LONG_WAIT",  10, 14, 2, 6, 4, 6, 1'b1, 1'b1, 8, 1'b0, fd);

    // 4. RANDOM_WAIT ($urandom_range dynamic congestion)
    run_profile("RANDOM_WAIT", 2,  4, 1, 2, 3, 4, 1'b1, 1'b1, 6, 1'b1, fd);

    if (fd != 0) $fclose(fd);

    env.scoreboard.report_final();
    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_p6_perf_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_p6_perf_test", result,
      env.scoreboard.strict_error_count, env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed())
      `uvm_fatal("U5_P6", "uvm_p6_perf_test failed")

    `uvm_info("U5_P6_SWEEP", $sformatf(
      "[UVM][U5_P6_LATENCY_SWEEP][PASS] total_load_cmp=%0d mismatch=%0d csv=%s",
      env.scoreboard.load_data_compare_count, env.scoreboard.data_mismatch_count, p6_csv_file
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_p6_perf_test
