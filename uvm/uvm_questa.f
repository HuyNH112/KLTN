// =============================================================================
// uvm_questa.f
// Filelist for UVM Verification Environment of cv32e40p_with_cache
// Compatible with QuestaSim 2023.3 Starter Edition (No rand/covergroup/vsim-1)
// =============================================================================

+incdir+C:/KLTN/work/uvm/if
+incdir+C:/KLTN/work/uvm/txn
+incdir+C:/KLTN/work/uvm/pkg
+incdir+C:/KLTN/work/uvm/env
+incdir+C:/KLTN/work/uvm/monitors
+incdir+C:/KLTN/work/uvm/seq
+incdir+C:/KLTN/work/uvm/phase3_directed
+incdir+C:/KLTN/work/uvm/tests

// Pre-UVM Non-Intrusive Protocol Assertions & Probe Interface Binds
C:/KLTN/work/tb/integration/sva_obi_axi_protocol.sv
C:/KLTN/work/tb/integration/cv32e40p_soc_probe_if.sv
C:/KLTN/work/tb/integration/cv32e40p_soc_binds.sv
C:/KLTN/work/tb/integration/tb_axi4_slave_mem.sv

// UVM Verification Interfaces
C:/KLTN/work/uvm/if/cv32_l1_sys_if.sv
C:/KLTN/work/uvm/if/cv32_l1_core_if.sv
C:/KLTN/work/uvm/if/cv32_l1_mem_if.sv
C:/KLTN/work/uvm/if/cv32_l1_cache_event_if.sv
C:/KLTN/work/uvm/if/cv32_l1_perf_if.sv

// UVM Package & Top-Level Harness
C:/KLTN/work/uvm/pkg/cv32_l1_uvm_pkg.sv
C:/KLTN/work/uvm/tb/tb_cv32_l1_uvm_top.sv
