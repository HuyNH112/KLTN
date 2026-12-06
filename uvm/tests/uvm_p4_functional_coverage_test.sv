// =============================================================================
// uvm_p4_functional_coverage_test.sv
// Test ID: U3-01 — Functional Coverage Matrix Test
// Runs the full sideband/smoke scenario (test_smoke_suite_64b.hex) so the
// class-counter coverage collector can sample Core/Policy/Cache/Domino/AXI4/
// Control bins, then checks the in-run coverage goal. Per-run matrix CSVs are
// merged across tests by run_u3_regression.ps1.
// Knob: +cov_goal_pct=<n> (default 70) applies to this single run only.
// =============================================================================

class uvm_p4_functional_coverage_test extends uvm_soc_sideband_smoke_test;
  `uvm_component_utils(uvm_p4_functional_coverage_test)

  real cov_goal_pct = 70.0;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    int goal;
    super.build_phase(phase);
    cfg.bench_name = "p4_functional_coverage";
    if ($value$plusargs("cov_goal_pct=%d", goal)) cov_goal_pct = goal;
  endfunction

  function void check_phase(uvm_phase phase);
    int unsigned total, hit;
    super.check_phase(phase);
    env.coverage.get_totals(total, hit);
    if (total == 0) begin
      `uvm_error("U3_COV", "Coverage collector has no bins")
    end else if (env.coverage.coverage_pct() < cov_goal_pct) begin
      `uvm_error("U3_COV", $sformatf(
        "In-run functional coverage %0.1f%% (%0d/%0d) below goal %0.1f%%",
        env.coverage.coverage_pct(), hit, total, cov_goal_pct))
    end
    `uvm_info("U3_COV", $sformatf(
      "[UVM][U3_FUNC_COV][PASS-CHECK] in-run bins=%0d/%0d (%0.1f%%) goal=%0.1f%%",
      hit, total, env.coverage.coverage_pct(), cov_goal_pct), UVM_LOW)
  endfunction
endclass : uvm_p4_functional_coverage_test
