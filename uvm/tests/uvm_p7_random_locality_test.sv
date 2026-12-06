// =============================================================================
// uvm_p7_random_locality_test.sv
// Test ID: U5-02 — Multi-Seed Pseudo-Random Stress & B-Channel Reorder Closure
// Runs 3 deterministic $urandom seeds combining dynamic AXI4 delays, R-interleave,
// pipelined WT/WB WBUF multi-ID B-channel reordering (hitting AXI_B_REORDER),
// and safe cache flushes while verifying 100% shadow memory coherency.
// =============================================================================

class uvm_p7_random_locality_test extends cv32_l1_phase3_base_test;
  `uvm_component_utils(uvm_p7_random_locality_test)

  string p7_csv_file = "C:/KLTN/work/uvm/results/uvm_p7_multiseed_summary.csv";
  int unsigned num_seeds = 3;
  int unsigned total_b_reorder = 0;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    int    plus_int;
    string plus_str;
    super.build_phase(phase);
    cfg.bench_name = "p7_multiseed_stress";
    cfg.max_cycles = 250000;
    if ($value$plusargs("num_seeds=%d", plus_int))                  num_seeds   = plus_int;
    if ($value$plusargs("uvm_p7_summary_csv_file=%s", plus_str))    p7_csv_file = plus_str;
  endfunction

  task run_seed_iteration(int unsigned s, int fd);
    cv32_l1_reset_seq         rst_seq;
    cv32_l1_basic_program_seq prog_seq;
    cv32_l1_axi_stress_seq    str_seq;
    int unsigned              start_cyc, exec_cyc;
    int unsigned              start_b_reord, start_r_int, start_dom;
    bit                       wt_mode;

    // Seed 1 uses Write-Through (cfg_default_wb=0) with b_reorder=1 & b_id0_extra=16
    // so HPDcache's 4-entry WBUF pipelines AWID=0 and AWID=1 concurrently and exercises
    // AXI4 B-channel out-of-order response completion! Seeds 2..N use Write-Back + dynamic stress.
    wt_mode = (s == 1);
    reload_and_reset_for_next_pass(1'b1, !wt_mode);

    cfg.seed             = s;
    cfg.cfg_ar_delay     = (s % 3);
    cfg.cfg_r_latency    = 2 + (s % 4);
    cfg.cfg_r_beat_gap   = (s % 2);
    cfg.cfg_aw_delay     = 0;
    cfg.cfg_w_delay      = 0;
    cfg.cfg_b_latency    = 2;
    cfg.cfg_interleave_r = 1'b1;
    cfg.cfg_b_reorder    = 1'b1;
    cfg.cfg_b_id0_extra  = 18;
    apply_axi_and_soc_config();

    start_cyc     = cfg.perf_vif.cycle_count;
    start_b_reord = cfg.mem_vif.stat_b_reorder_cnt;
    start_r_int   = cfg.perf_vif.axi_r_interleave_count;
    start_dom     = cfg.perf_vif.domino_fire_count;

    rst_seq      = cv32_l1_reset_seq::type_id::create($sformatf("rst_seq_s%0d", s));
    prog_seq     = cv32_l1_basic_program_seq::type_id::create($sformatf("prog_seq_s%0d", s));
    str_seq      = cv32_l1_axi_stress_seq::type_id::create($sformatf("str_seq_s%0d", s));
    rst_seq.cfg  = cfg;
    prog_seq.cfg = cfg;
    str_seq.cfg  = cfg;
    str_seq.seed = s * 17 + 3;

    rst_seq.body();

    if (wt_mode) begin
      // Keep zero AW/W stall and b_id0_extra=18 so back-to-back WBUF writes overlap in b_q
      prog_seq.body();
    end else begin
      fork
        prog_seq.body();
        str_seq.start(env.ctrl_agent.sequencer);
      join
    end

    check_reset_basic();
    exec_cyc = cfg.perf_vif.cycle_count - start_cyc;
    total_b_reorder += (cfg.mem_vif.stat_b_reorder_cnt - start_b_reord);

    `uvm_info("U5_P7_SEED", $sformatf(
      "[UVM][P7_SEED] seed=%0d mode=%s | cyc=%5d | b_reorder=%0d r_interleave=%0d dom_fire=%0d | sig=0x%08x",
      s, wt_mode ? "WT_PIPELINED" : "WB_STRESS",
      exec_cyc,
      cfg.mem_vif.stat_b_reorder_cnt - start_b_reord,
      cfg.perf_vif.axi_r_interleave_count - start_r_int,
      cfg.perf_vif.domino_fire_count - start_dom,
      cfg.sys_vif.mb_signature
    ), UVM_LOW)

    if (fd != 0) begin
      $fwrite(fd, "%0d,%s,%0d,%0d,%0d,%0d,%0d,0x%08x\n",
              s, wt_mode ? "WT_PIPELINED" : "WB_STRESS",
              exec_cyc,
              cfg.mem_vif.stat_b_reorder_cnt - start_b_reord,
              cfg.perf_vif.axi_r_interleave_count - start_r_int,
              cfg.perf_vif.domino_fire_count - start_dom,
              env.scoreboard.data_mismatch_count,
              cfg.sys_vif.mb_signature);
    end
  endtask

  task run_phase(uvm_phase phase);
    int    fd;
    string result;

    phase.raise_objection(this);

    fd = $fopen(p7_csv_file, "w");
    if (fd != 0) begin
      $fwrite(fd, "seed,mode,exec_cycles,b_reorder_cnt,r_interleave_cnt,domino_fire_cnt,data_mismatch,signature\n");
    end

    for (int unsigned s = 1; s <= num_seeds; s++) begin
      run_seed_iteration(s, fd);
    end

    if (fd != 0) $fclose(fd);

    if (total_b_reorder == 0) begin
      env.scoreboard.set_counter_error("Expected non-zero AXI4 B-channel reordering (AXI_B_REORDER)");
    end

    env.scoreboard.report_final();
    result = env.scoreboard.scoreboard_passed() ? "PASS" : "FAIL";
    env.perf_collector.write_phase1_csv("uvm_p7_random_locality_test", result);
    env.perf_collector.write_transaction_csv(
      "uvm_p7_random_locality_test", result,
      env.scoreboard.strict_error_count, env.scoreboard.scoreboard_warning_count
    );

    if (!env.scoreboard.scoreboard_passed())
      `uvm_fatal("U5_P7", "uvm_p7_random_locality_test failed")

    `uvm_info("U5_P7_SEED", $sformatf(
      "[UVM][U5_P7_MULTISEED][PASS] seeds=%0d total_b_reorder=%0d total_load_cmp=%0d mismatch=%0d csv=%s",
      num_seeds, total_b_reorder,
      env.scoreboard.load_data_compare_count, env.scoreboard.data_mismatch_count, p7_csv_file
    ), UVM_LOW)

    phase.drop_objection(this);
  endtask
endclass : uvm_p7_random_locality_test
