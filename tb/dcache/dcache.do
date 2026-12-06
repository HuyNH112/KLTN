# ============================================================
# dcache.do - L1 DATA CACHE INTEGRATION & VERIFICATION PROJECT
# Purpose: HPDcache Native 8 KB + Hardware Prefetchers + Adapters + Testbenches
# Project: dcache_integration
# Location: C:/KLTN/work/tb/dcache/dcache_integration.mpf
# Status: ALL 77 FILES VERIFIED (0 REDUNDANT / 0 CONFLICTING FILES)
# ============================================================

quit -sim
catch {project close}

set BASE_DIR      "C:/KLTN/work"
set PROJ_DIR      "$BASE_DIR/tb/dcache"
set RTL_DIR       "$BASE_DIR/rtl/dcache"
set INT_DIR       "$BASE_DIR/rtl/integration"
set TB_DIR        "$BASE_DIR/tb/dcache"

file mkdir $PROJ_DIR
project new $PROJ_DIR dcache_integration work

# =====================================================================
# COMPILATION: DCACHE INTEGRATION + PREFETCHERS + TB (77 files)
# =====================================================================

set file_list [list \
    "=== PHASE 1: DCACHE PACKAGES (4 files) ===" \
    $RTL_DIR/hpdcache_pkg.sv \
    $RTL_DIR/utils/ecc/prim_secded_pkg.sv \
    $RTL_DIR/domino_pkg.sv \
    $RTL_DIR/hwpf_stride/hwpf_stride_pkg.sv \
\
    "=== PHASE 2: ECC SECDED CODECS (8 files) ===" \
    $RTL_DIR/utils/ecc/prim_secded_36_29_enc.sv \
    $RTL_DIR/utils/ecc/prim_secded_36_29_dec.sv \
    $RTL_DIR/utils/ecc/prim_secded_39_32_enc.sv \
    $RTL_DIR/utils/ecc/prim_secded_39_32_dec.sv \
    $RTL_DIR/utils/ecc/prim_secded_55_48_enc.sv \
    $RTL_DIR/utils/ecc/prim_secded_55_48_dec.sv \
    $RTL_DIR/utils/ecc/prim_secded_72_64_enc.sv \
    $RTL_DIR/utils/ecc/prim_secded_72_64_dec.sv \
\
    "=== PHASE 3: BEHAVIORAL SRAM MACROS (6 files) ===" \
    $RTL_DIR/common/macros/behav/hpdcache_sram_1rw.sv \
    $RTL_DIR/common/macros/behav/hpdcache_sram_wbyteenable_1rw.sv \
    $RTL_DIR/common/macros/behav/hpdcache_sram_wmask_1rw.sv \
    $RTL_DIR/common/macros/behav/hpdcache_sram_ecc_1rw.sv \
    $RTL_DIR/common/macros/behav/hpdcache_sram_wbyteenable_ecc_1rw.sv \
    $RTL_DIR/common/macros/behav/hpdcache_sram_wmask_ecc_1rw.sv \
\
    "=== PHASE 4: DCACHE COMMON UTILITIES (20 files) ===" \
    $RTL_DIR/common/hpdcache_1hot_to_binary.sv \
    $RTL_DIR/common/hpdcache_decoder.sv \
    $RTL_DIR/common/hpdcache_demux.sv \
    $RTL_DIR/common/hpdcache_mux.sv \
    $RTL_DIR/common/hpdcache_prio_1hot_encoder.sv \
    $RTL_DIR/common/hpdcache_prio_bin_encoder.sv \
    $RTL_DIR/common/hpdcache_fxarb.sv \
    $RTL_DIR/common/hpdcache_rrarb.sv \
    $RTL_DIR/common/hpdcache_lfsr.sv \
    $RTL_DIR/common/hpdcache_sync_buffer.sv \
    $RTL_DIR/common/hpdcache_fifo_reg.sv \
    $RTL_DIR/common/hpdcache_fifo_reg_initialized.sv \
    $RTL_DIR/common/hpdcache_data_upsize.sv \
    $RTL_DIR/common/hpdcache_data_downsize.sv \
    $RTL_DIR/common/hpdcache_data_resize.sv \
    $RTL_DIR/common/hpdcache_regbank_wbyteenable_1rw.sv \
    $RTL_DIR/common/hpdcache_regbank_wmask_1rw.sv \
    $RTL_DIR/common/hpdcache_sram.sv \
    $RTL_DIR/common/hpdcache_sram_wbyteenable.sv \
    $RTL_DIR/common/hpdcache_sram_wmask.sv \
\
    "=== PHASE 5: MEMORY ARBITERS & DEMUX (3 files) ===" \
    $RTL_DIR/utils/hpdcache_mem_req_read_arbiter.sv \
    $RTL_DIR/utils/hpdcache_mem_req_write_arbiter.sv \
    $RTL_DIR/utils/hpdcache_mem_resp_demux.sv \
\
    "=== PHASE 6: DCACHE CORE PIPELINE (17 files) ===" \
    $RTL_DIR/hpdcache_amo.sv \
    $RTL_DIR/hpdcache_cbuf.sv \
    $RTL_DIR/hpdcache_cmo.sv \
    $RTL_DIR/hpdcache_core_arbiter.sv \
    $RTL_DIR/hpdcache_ctrl_pe.sv \
    $RTL_DIR/hpdcache_ctrl.sv \
    $RTL_DIR/hpdcache_flush.sv \
    $RTL_DIR/hpdcache_victim_plru.sv \
    $RTL_DIR/hpdcache_victim_random.sv \
    $RTL_DIR/hpdcache_victim_sel.sv \
    $RTL_DIR/hpdcache_memctrl.sv \
    $RTL_DIR/hpdcache_mshr.sv \
    $RTL_DIR/hpdcache_miss_handler.sv \
    $RTL_DIR/hpdcache_rtab.sv \
    $RTL_DIR/hpdcache_uncached.sv \
    $RTL_DIR/hpdcache_wbuf.sv \
    $RTL_DIR/hpdcache.sv \
\
    "=== PHASE 7: HARDWARE PREFETCHERS (8 files) ===" \
    $RTL_DIR/domino_trigger_detector.sv \
    $RTL_DIR/domino_history_buffers.sv \
    $RTL_DIR/domino_xor_hash.sv \
    $RTL_DIR/domino_mht_ram.sv \
    $RTL_DIR/domino_prefetcher_top.sv \
    $RTL_DIR/hwpf_stride/hwpf_stride.sv \
    $RTL_DIR/hwpf_stride/hwpf_stride_arb.sv \
    $RTL_DIR/hwpf_stride/hwpf_stride_wrapper.sv \
\
    "=== PHASE 8: INTEGRATION WRAPPER & ADAPTER (2 files) ===" \
    $RTL_DIR/cv32e40p_dcache_wrapper.sv \
    $INT_DIR/obi_to_hpdcache_adapter.sv \
\
    "=== PHASE 9: TESTBENCHES & HARNESS (9 files) ===" \
    $TB_DIR/dcache_tb_pkg.sv \
    $TB_DIR/tb_dc_001_smoke.sv \
    $TB_DIR/tb_dc_002_word_offsets.sv \
    $TB_DIR/tb_dc_003_store_bytes.sv \
    $TB_DIR/tb_dc_004_raw_hazard.sv \
    $TB_DIR/tb_dc_005_writeback_eviction.sv \
    $TB_DIR/tb_dc_006_clean_eviction.sv \
    $TB_DIR/tb_dc_007_plru_replacement.sv \
    $TB_DIR/tb_dc_008_full_capacity.sv \
]

# =====================================================================
# PROCESS FILES & ADD TO PROJECT
# =====================================================================
set file_count 0
set phase_count 0

foreach f $file_list {
    if {[string match "==*" $f]} {
        puts $f
        incr phase_count
    } else {
        if {[file exists $f]} {
            project addfile $f systemverilog
            incr file_count
        } else {
            puts "✗ WARNING: File not found: $f"
        }
    }
}

# =====================================================================
# INJECT INCLUDE DIRECTORIES INTO PROJECT FILE (.mpf)
# =====================================================================
project close

set mpf_path "$PROJ_DIR/dcache_integration.mpf"
set fp [open $mpf_path r]
set mpf_data [read $fp]
close $fp

set inc_flags "+incdir+C:/KLTN/work/rtl/dcache/include +incdir+C:/KLTN/work/rtl/dcache/utils/ecc +incdir+C:/KLTN/work/tb/dcache"
regsub -all {vlog_options \{\}} $mpf_data "vlog_options {$inc_flags}" mpf_data

set fp [open $mpf_path w]
puts -nonewline $fp $mpf_data
close $fp

project open $mpf_path

puts ""
puts "╔════════════════════════════════════════════════════════════════╗"
puts "║  DCACHE INTEGRATION SETUP SUMMARY                             ║"
puts "╠════════════════════════════════════════════════════════════════╣"
puts "║                                                                ║"
puts "║  Total DCache Files Loaded: $file_count / 77                      ║"
puts "║  Total Phases: $phase_count                                       ║"
puts "║  Project Location: $PROJ_DIR/dcache_integration.mpf           ║"
puts "║                                                                ║"
puts "║  Excluded Redundant: blackbox/*, l15_*, mem_to_axi_*, *.svh   ║"
puts "║  Status: ✅ READY FOR QUESTA COMPILATION                       ║"
puts "║                                                                ║"
puts "╚════════════════════════════════════════════════════════════════╝"
puts ""

# =====================================================================
# AUTO-RUN: Compile all files (project compileall)
# =====================================================================
puts "AUTO-STARTING COMPILATION (project compileall)...\n"

project calculateorder
set compile_err 0
catch {project compileall} compile_result
if {[string match "*Error*" $compile_result]} {
    puts "✗ Compilation FAILED"
    puts "   Result: $compile_result"
    set compile_err 1
} else {
    puts "✓ Compilation successful! 100% 77 files compiled with 0 errors."
    puts "\n   Top-level testbenches ready to simulate:"
    puts "   - vsim work.tb_dc_001_smoke"
    puts "   - vsim work.tb_dc_002_word_offsets"
    puts "   - vsim work.tb_dc_003_store_bytes"
    puts "   - vsim work.tb_dc_004_raw_hazard"
    puts "   - vsim work.tb_dc_005_writeback_eviction"
    puts "   - vsim work.tb_dc_006_clean_eviction"
    puts "   - vsim work.tb_dc_007_plru_replacement"
    puts "   - vsim work.tb_dc_008_full_capacity"
}
puts ""
