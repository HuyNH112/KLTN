# =============================================================================
# run_dc_007.do: Questa DO script for DC-007 PLRU Replacement Policy Test
# Generates: dedicated lib, log, wlf, and vcd files in tb/dcache/
# Usage:
#   GUI  : do C:/KLTN/work/tb/dcache/run_dc_007.do
#   Batch: vsim -c -do "do C:/KLTN/work/tb/dcache/run_dc_007.do"
# =============================================================================

set base_dir "C:/KLTN/work"
set tb_dir "$base_dir/tb/dcache"
set rtl_dir "$base_dir/rtl/dcache"
set test_name "dc_007"
set tb_top "tb_dc_007_plru_replacement"
set lib_dir "$tb_dir/${test_name}_lib"

# 1. Close active simulation if any and start transcript logging
if {[catch {quit -sim}]} {}
transcript file "$tb_dir/${test_name}.log"
transcript on
onerror {abort all}

# 2. Create compilation library if missing
if {![file exists "$lib_dir/_info"]} {
    vlib $lib_dir
}

# 3. Compile RTL and Testbench into dedicated library
vlog -work $lib_dir -sv -svinputport=relaxed -suppress 13314 \
    -f "$tb_dir/dcache_rtl.f" \
    "$tb_dir/${tb_top}.sv"

# 4. Invoke simulator (use temporary live WLF so dataset save writes dc_007.wlf immediately)
vsim -onfinish stop -voptargs=+acc -wlf "$tb_dir/${test_name}_live.wlf" -wlfdeleteonquit \
    -lib $lib_dir $tb_top \
    +VCD_FILE=$tb_dir/${test_name}.vcd

# 5. Log all signals recursively for complete waveform tracing in Questa GUI
log -r /*

# 6. Add structured wave groups using native QuestaSim original colors (no -color overrides)
if {![batch_mode]} {
    # CLOCK, RESET & INIT READY
    add wave -divider "1. CLOCK & RESET"
    add wave -radix binary      /${tb_top}/clk_i
    add wave -radix binary      /${tb_top}/rst_ni
    add wave -radix binary      /${tb_top}/u_dcache/hpdcache_ctrl_i/hpdcache_init_ready

    # CORE DEMAND INTERFACE
    add wave -divider "2. CORE DEMAND REQUEST (PORT 0)"
    add wave -radix binary      /${tb_top}/core_req_valid_i[0]
    add wave -radix binary      /${tb_top}/core_req_ready_o[0]
    add wave -radix hexadecimal /${tb_top}/core_req_i[0].addr_tag
    add wave -radix hexadecimal /${tb_top}/core_req_i[0].addr_offset
    add wave -radix ascii       /${tb_top}/core_req_i[0].op
    add wave -radix unsigned    /${tb_top}/core_req_i[0].size
    add wave -radix hexadecimal /${tb_top}/core_req_i[0].be[0]
    add wave -radix hexadecimal /${tb_top}/core_req_i[0].wdata[0]
    add wave -radix unsigned    /${tb_top}/core_req_i[0].tid

    add wave -divider "3. CORE DEMAND RESPONSE (PORT 0)"
    add wave -radix binary      /${tb_top}/core_rsp_valid_o[0]
    add wave -radix hexadecimal /${tb_top}/core_rsp_o[0].rdata[0]
    add wave -radix unsigned    /${tb_top}/core_rsp_o[0].tid
    add wave -radix binary      /${tb_top}/core_rsp_o[0].error

    # PLRU INTERNAL STATE & VICTIM SELECTION (Core focus of DC-007)
    add wave -divider "4. PLRU STATE & VICTIM TRACKER"
    add wave -radix binary      /${tb_top}/dbg_plru_updt
    add wave -radix unsigned    /${tb_top}/dbg_plru_uset
    add wave -radix binary      /${tb_top}/dbg_plru_uway
    add wave -radix binary      /${tb_top}/last_victim_way
    add wave -radix unsigned    /${tb_top}/last_victim_set
    add wave -radix binary      /${tb_top}/dbg_plru_set6
    add wave -radix binary      /${tb_top}/dbg_plru_set7
    add wave -radix binary      /${tb_top}/dbg_plru_set9
    add wave -radix binary      /${tb_top}/dbg_plru_set11
    add wave -radix binary      /${tb_top}/dbg_plru_set12
    add wave -radix binary      /${tb_top}/dbg_plru_set13

    # REFILL CHANNELS
    add wave -divider "5. MEMORY REFILL REQUEST & RESPONSE"
    add wave -radix binary      /${tb_top}/mem_req_read_valid_o
    add wave -radix binary      /${tb_top}/mem_req_read_ready_i
    add wave -radix hexadecimal /${tb_top}/mem_req_read_o.mem_req_addr
    add wave -radix binary      /${tb_top}/mem_resp_read_valid_i
    add wave -radix hexadecimal /${tb_top}/mem_resp_read_i.mem_resp_r_data
    add wave -radix binary      /${tb_top}/mem_resp_read_i.mem_resp_r_last

    # WRITE EVICTION CHANNELS
    add wave -divider "6. MEMORY WRITE EVICTION CHANNEL"
    add wave -radix binary      /${tb_top}/mem_req_write_valid_o
    add wave -radix hexadecimal /${tb_top}/mem_req_write_o.mem_req_addr
    add wave -radix binary      /${tb_top}/mem_req_write_data_valid_o
    add wave -radix hexadecimal /${tb_top}/mem_req_write_data_o.mem_req_w_data
    add wave -radix binary      /${tb_top}/mem_req_write_data_o.mem_req_w_last

    # METRICS & PASS/FAIL
    add wave -divider "7. VERIFICATION METRICS"
    add wave -radix unsigned    /${tb_top}/plru_chk_cnt
    add wave -radix unsigned    /${tb_top}/mm_rd_reqs
    add wave -radix unsigned    /${tb_top}/mm_rd_beats
    add wave -radix unsigned    /${tb_top}/mm_wr_reqs
    add wave -radix unsigned    /${tb_top}/mm_wr_beats
    add wave -radix unsigned    /${tb_top}/sb_n_req
    add wave -radix unsigned    /${tb_top}/sb_n_rsp
    add wave -radix unsigned    /${tb_top}/sb_n_load_chk
    add wave -radix unsigned    /${tb_top}/fails
}

# 7. Run full simulation
run -all

# 8. Export and close dc_007.wlf immediately on disk (prevents 0 KB file lock in GUI mode)
catch {file delete -force "$tb_dir/${test_name}.wlf"}
dataset save sim "$tb_dir/${test_name}.wlf"
puts [format "\[WLF EXPORTED\] %s (%d bytes)" "$tb_dir/${test_name}.wlf" [file size "$tb_dir/${test_name}.wlf"]]

# 9. Post-simulation handling
if {![batch_mode]} {
    wave zoom full
} else {
    quit -f
}
