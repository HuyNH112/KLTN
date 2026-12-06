// =============================================================================
// cv32_l1_uvm_pkg.sv
// UVM Verification Package for cv32e40p_with_cache (Phase U1 + U2 Complete)
// =============================================================================

package cv32_l1_uvm_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  `include "cv32_l1_sys_txn.sv"
  `include "cv32_l1_core_txn.sv"
  `include "cv32_l1_mem_txn.sv"
  `include "cv32_l1_event_txn.sv"
  `include "cv32_l1_ctrl_txn.sv"

  `uvm_analysis_imp_decl(_sys)
  `uvm_analysis_imp_decl(_core)
  `uvm_analysis_imp_decl(_mem)
  `uvm_analysis_imp_decl(_event)

  `include "cv32_l1_config.sv"
  `include "cv32_l1_ctrl_agent.sv"
  `include "cv32_l1_scoreboard.sv"
  `include "cv32_l1_perf_collector.sv"
  `include "cv32_l1_coverage.sv"

  `include "cv32_l1_sys_monitor.sv"
  `include "cv32_l1_core_monitor.sv"
  `include "cv32_l1_icache_monitor.sv"
  `include "cv32_l1_dcache_monitor.sv"
  `include "cv32_l1_mem_monitor.sv"
  `include "cv32_l1_domino_wbuf_monitor.sv"
  `include "cv32_l1_mshr_rtab_monitor.sv"
  `include "cv32_l1_plru_monitor.sv"
  `include "cv32_l1_arbiter_monitor.sv"

  `include "cv32_l1_env.sv"

  `include "cv32_l1_base_seq.sv"
  `include "cv32_l1_reset_seq.sv"
  `include "cv32_l1_basic_program_seq.sv"
  `include "cv32_l1_axi_stress_seq.sv"
  `include "cv32_l1_smoke_sideband_seq.sv"
  `include "cv32_l1_domino_wl_seq.sv"
  `include "cv32_l1_phase3_program_lib.sv"
  `include "cv32_l1_phase3_directed_seq.sv"

  `include "cv32_l1_base_test.sv"
  `include "cv32_l1_phase3_test_utils.sv"
  `include "uvm_full_l1_basic_test.sv"
  `include "uvm_p3_reset_basic_test.sv"
  `include "uvm_soc_sideband_smoke_test.sv"
  `include "uvm_axi4_stress_err_test.sv"
  `include "uvm_p3_icache_directed_test.sv"
  `include "uvm_p3_dcache_directed_test.sv"
  `include "uvm_p3_corner_ordering_test.sv"
  `include "uvm_p3_writeback_directed_test.sv"
  `include "uvm_p4_functional_coverage_test.sv"
  `include "uvm_p5_perf_collector_test.sv"
  `include "uvm_p6_perf_test.sv"
  `include "uvm_p7_random_locality_test.sv"
  `include "uvm_domino_perf_test.sv"
endpackage : cv32_l1_uvm_pkg
