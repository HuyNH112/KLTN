// =============================================================================
// integration_fpga_rtl.f
// FPGA-Synthesizable SystemVerilog compile/synthesis filelist for:
//   CV32E40P + Pipelined BRAM ICache + 2-Outstanding Bypass HPDcache + L2 Arbiter
// Uses FPGA Block-RAM SRAM macros (rtl/dcache/common/macros/fpga) without
// async array reset loops for clean Quartus / Vivado BRAM inference.
// =============================================================================

+incdir+C:/KLTN/work/rtl/cv32e40p/include
+incdir+C:/KLTN/work/rtl/dcache/include
+incdir+C:/KLTN/work/rtl/dcache/utils/ecc

// -----------------------------------------------------------------------------
// 1. Packages (Compile Order Matters)
// -----------------------------------------------------------------------------
C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_pkg.sv
C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_apu_core_pkg.sv
C:/KLTN/work/rtl/cv32e40p/include/cv32e40p_fpu_pkg.sv
C:/KLTN/work/rtl/icache/2_icache_pkg.sv
C:/KLTN/work/rtl/dcache/hpdcache_pkg.sv
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_pkg.sv
C:/KLTN/work/rtl/integration/cv32e40p_cache_pkg.sv
C:/KLTN/work/rtl/integration/axi_pkg.sv
C:/KLTN/work/rtl/dcache/domino_pkg.sv

// -----------------------------------------------------------------------------
// 2. CV32E40P Core RTL (FF Register File + Clock Gate)
// -----------------------------------------------------------------------------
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

// -----------------------------------------------------------------------------
// 3. L1 Instruction Cache RTL (FPGA Sync-Read Block RAM)
// -----------------------------------------------------------------------------
C:/KLTN/work/rtl/icache/3_icache_data_array.sv
C:/KLTN/work/rtl/icache/4_icache_tag_array.sv
C:/KLTN/work/rtl/icache/5_icache_comparator.sv
C:/KLTN/work/rtl/icache/6_icache_replacement.sv
C:/KLTN/work/rtl/icache/8_icache_wrapper.sv
C:/KLTN/work/rtl/icache/9_icache_top.sv

// -----------------------------------------------------------------------------
// 4. L1 Data Cache (HPDcache) Common Primitives & FPGA Block-RAM SRAM Macros
// -----------------------------------------------------------------------------
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_36_29_dec.sv
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_36_29_enc.sv
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_39_32_dec.sv
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_39_32_enc.sv
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_55_48_dec.sv
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_55_48_enc.sv
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_72_64_dec.sv
C:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_72_64_enc.sv

C:/KLTN/work/rtl/dcache/common/macros/fpga/hpdcache_sram_1rw.sv
C:/KLTN/work/rtl/dcache/common/macros/fpga/hpdcache_sram_ecc_1rw.sv
C:/KLTN/work/rtl/dcache/common/macros/fpga/hpdcache_sram_wbyteenable_1rw.sv
C:/KLTN/work/rtl/dcache/common/macros/fpga/hpdcache_sram_wbyteenable_ecc_1rw.sv
C:/KLTN/work/rtl/dcache/common/macros/fpga/hpdcache_sram_wmask_1rw.sv
C:/KLTN/work/rtl/dcache/common/macros/fpga/hpdcache_sram_wmask_ecc_1rw.sv

C:/KLTN/work/rtl/dcache/common/hpdcache_1hot_to_binary.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_data_downsize.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_data_resize.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_data_upsize.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_decoder.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_demux.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_fifo_reg.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_fifo_reg_initialized.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_fxarb.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_lfsr.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_mux.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_prio_1hot_encoder.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_prio_bin_encoder.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_regbank_wbyteenable_1rw.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_regbank_wmask_1rw.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_rrarb.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_sram.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_sram_wbyteenable.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_sram_wmask.sv
C:/KLTN/work/rtl/dcache/common/hpdcache_sync_buffer.sv

// -----------------------------------------------------------------------------
// 5. L1 Data Cache (HPDcache) Core Modules
// -----------------------------------------------------------------------------
C:/KLTN/work/rtl/dcache/hpdcache_amo.sv
C:/KLTN/work/rtl/dcache/hpdcache_cbuf.sv
C:/KLTN/work/rtl/dcache/hpdcache_cmo.sv
C:/KLTN/work/rtl/dcache/hpdcache_core_arbiter.sv
C:/KLTN/work/rtl/dcache/hpdcache_ctrl.sv
C:/KLTN/work/rtl/dcache/hpdcache_ctrl_pe.sv
C:/KLTN/work/rtl/dcache/hpdcache_flush.sv
C:/KLTN/work/rtl/dcache/hpdcache_memctrl.sv
C:/KLTN/work/rtl/dcache/hpdcache_miss_handler.sv
C:/KLTN/work/rtl/dcache/hpdcache_mshr.sv
C:/KLTN/work/rtl/dcache/hpdcache_rtab.sv
C:/KLTN/work/rtl/dcache/hpdcache_uncached.sv
C:/KLTN/work/rtl/dcache/hpdcache_victim_plru.sv
C:/KLTN/work/rtl/dcache/hpdcache_victim_random.sv
C:/KLTN/work/rtl/dcache/hpdcache_victim_sel.sv
C:/KLTN/work/rtl/dcache/hpdcache_wbuf.sv
C:/KLTN/work/rtl/dcache/utils/hpdcache_mem_req_read_arbiter.sv
C:/KLTN/work/rtl/dcache/utils/hpdcache_mem_req_write_arbiter.sv
C:/KLTN/work/rtl/dcache/hpdcache.sv

// -----------------------------------------------------------------------------
// 6. Domino Hardware Prefetcher (L1 DCache Port 1)
// -----------------------------------------------------------------------------
C:/KLTN/work/rtl/dcache/domino_trigger_detector.sv
C:/KLTN/work/rtl/dcache/domino_history_buffers.sv
C:/KLTN/work/rtl/dcache/domino_xor_hash.sv
C:/KLTN/work/rtl/dcache/domino_mht_ram.sv
C:/KLTN/work/rtl/dcache/domino_prefetcher_top.sv

// -----------------------------------------------------------------------------
// 7. Integration Layer (Bridges, L2 Arbiter & Top-Level SoC Core)
// -----------------------------------------------------------------------------
C:/KLTN/work/rtl/integration/obi_to_hpdcache_adapter.sv
C:/KLTN/work/rtl/integration/domino_hpdcache_bridge.sv
C:/KLTN/work/rtl/integration/l2_axi_arbiter.sv
C:/KLTN/work/rtl/integration/cv32e40p_with_cache.sv
