// =============================================================================
// uvm_p5_perf_collector_test.sv
// Test ID: U3-02 — Performance / AMAT / Domino Accuracy Collector Test
// Runs test_int_suite_64b.hex (inherited flow) then cross-checks collector
// invariants against the scoreboard and the hardware counters in perf_if:
//   * latency sample counts == scoreboard response counts (in-order OBI pairing)
//   * collector observed counts == perf_if hardware counters
//   * hit rates in [0,1]; Domino tracker is conserved (issued == used + pending)
//   * prefetch disabled  => zero Domino fires / Port-1 requests
//   * prefetch enabled   => Domino issued > 0
// Run with +prefetch_en=0 and +prefetch_en=1 (see run_u3_regression.ps1).
// =============================================================================

class uvm_p5_perf_collector_test extends uvm_full_l1_basic_test;
  `uvm_component_utils(uvm_p5_perf_collector_test)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg.bench_name = "p5_perf_collector";
  endfunction

  function void check_phase(uvm_phase phase);
    cv32_l1_perf_collector pc;
    cv32_l1_scoreboard     sb;
    int unsigned           used;

    super.check_phase(phase);
    pc = env.perf_collector;
    sb = env.scoreboard;
    pc.compute_metrics();

    if (pc.ld_lat_cnt != sb.load_rsp_count)
      `uvm_error("U3_PERF", $sformatf("Load latency samples %0d != scoreboard load_rsp %0d", pc.ld_lat_cnt, sb.load_rsp_count))
    if (pc.st_lat_cnt != sb.store_rsp_count)
      `uvm_error("U3_PERF", $sformatf("Store latency samples %0d != scoreboard store_rsp %0d", pc.st_lat_cnt, sb.store_rsp_count))
    if (pc.if_lat_cnt != sb.instr_rsp_count)
      `uvm_error("U3_PERF", $sformatf("Ifetch latency samples %0d != scoreboard instr_rsp %0d", pc.if_lat_cnt, sb.instr_rsp_count))

    if (pc.observed_core_load != cfg.perf_vif.core_load_count)
      `uvm_error("U3_PERF", $sformatf("Observed loads %0d != perf_if %0d", pc.observed_core_load, cfg.perf_vif.core_load_count))
    if (pc.observed_core_store != cfg.perf_vif.core_store_count)
      `uvm_error("U3_PERF", $sformatf("Observed stores %0d != perf_if %0d", pc.observed_core_store, cfg.perf_vif.core_store_count))
    if (pc.observed_core_ifetch != cfg.perf_vif.instr_access_count)
      `uvm_error("U3_PERF", $sformatf("Observed ifetch %0d != perf_if %0d", pc.observed_core_ifetch, cfg.perf_vif.instr_access_count))

    if (pc.ic_hit_rate < 0.0 || pc.ic_hit_rate > 1.0 || pc.dc_hit_rate < 0.0 || pc.dc_hit_rate > 1.0)
      `uvm_error("U3_PERF", "Hit rate outside [0,1]")
    if (pc.ld_lat_avg < 1.0)
      `uvm_error("U3_PERF", $sformatf("Implausible average load latency %0.3f (<1 cycle)", pc.ld_lat_avg))
    if (pc.exec_cycles == 0)
      `uvm_error("U3_PERF", "Execution window is empty")

    used = pc.pf_timely + pc.pf_late + pc.pf_filtered_used;
    if (pc.pf_issued != used + pc.pf_unused_pending)
      `uvm_error("U3_PERF", $sformatf("Domino tracker not conserved: issued=%0d used=%0d pending=%0d",
                                      pc.pf_issued, used, pc.pf_unused_pending))

    if (!cfg.cfg_prefetch_en) begin
      if (cfg.perf_vif.domino_fire_count != 0 || cfg.perf_vif.dcache_prefetch_req_count != 0)
        `uvm_error("U3_PERF", $sformatf("Prefetch disabled but domino_fire=%0d port1_req=%0d",
                                        cfg.perf_vif.domino_fire_count, cfg.perf_vif.dcache_prefetch_req_count))
    end else begin
      if (pc.pf_issued == 0)
        `uvm_error("U3_PERF", "Prefetch enabled but Domino predicted no lines")
    end

    `uvm_info("U3_PERF", $sformatf(
      "[UVM][U3_PERF_COLLECTOR][PASS-CHECK] pf_en=%0b exec=%0d ld_lat=%0.3f dc_hit=%0.2f%% pf_issued=%0d timely=%0d late=%0d filtered=%0d pending=%0d",
      cfg.cfg_prefetch_en, pc.exec_cycles, pc.ld_lat_avg, 100.0*pc.dc_hit_rate,
      pc.pf_issued, pc.pf_timely, pc.pf_late, pc.pf_filtered_used, pc.pf_unused_pending), UVM_LOW)
  endfunction
endclass : uvm_p5_perf_collector_test
