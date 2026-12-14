// =============================================================================
// nocache_rtl.f
// Clean SystemVerilog compile/synthesis filelist for CV32E40P No-Cache Baseline
// Reuses frozen CV32E40P Core RTL + direct OBI-to-AXI4 64-bit bridge (no L1$)
// =============================================================================

+incdir+C:/KLTN/work/rtl/cv32e40p/include

// 1. CV32E40P Core Packages
C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_pkg.sv
C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_apu_core_pkg.sv
C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_fpu_pkg.sv

// 2. CV32E40P Core RTL (Identical FF Register File + Clock Gate)
C:/KLTN/work/rtl/integration/cv32e40p_sim_clock_gate.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_aligner.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_alu.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_alu_div.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_apu_disp.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_compressed_decoder.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_controller.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_cs_registers.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_decoder.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_ex_stage.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_ff_one.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_fifo.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_hwloop_regs.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_id_stage.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_if_stage.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_int_controller.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_load_store_unit.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_mult.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_obi_interface.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_popcnt.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_prefetch_buffer.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_prefetch_controller.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_register_file_ff.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_sleep_unit.sv
C:/KLTN/work/rtl/cv32e40p/cv32e40p_core.sv

// 3. No-Cache OBI-to-AXI4 Bridge & Top-Level
C:/KLTN/work/rtl/nocache/obi_to_axi4_lite64_bridge.sv
C:/KLTN/work/rtl/nocache/cv32e40p_nocache.sv
