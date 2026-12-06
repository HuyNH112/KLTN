# Questa Transcript: do C:/KLTN/work/tb/icache/run_icache_full_capacity_plru.do
set base_dir "C:/KLTN/work"
set tb_dir "$base_dir/tb/icache"
set rtl_dir "$base_dir/rtl/icache"
set lib_dir "$tb_dir/icache_full_capacity_plru_lib"

if {[catch {quit -sim}]} {}
transcript file "$tb_dir/icache_full_capacity_plru.log"
transcript on
onerror {abort all}

if {![file exists "$lib_dir/_info"]} { vlib $lib_dir }
vlog -work $lib_dir -sv -f "$tb_dir/icache_rtl.f" "$tb_dir/IC-013.sv"
vsim -onfinish stop -voptargs=+acc -wlf "$tb_dir/icache_full_capacity_plru.wlf" \
    -lib $lib_dir tb_icache_full_capacity_plru \
    +IC013_PREREQUISITES_OK=1 +IC013_OUTPUT=$tb_dir

set ic013_wave_signals {
    clk_i rst_ni phase_id active_set run_id step_id
    instr_req_i instr_addr_i instr_gnt_o instr_rvalid_o instr_rdata_o instr_err_o
    mem_req_o mem_addr_o mem_ack_i mem_rvalid_i mem_rready_o mem_rdata_i
    pending pending_addr pending_set expected_hit expected_full selected_way victim_way
    valid_way0 valid_way1 tag_way0 tag_way1 plru_bit lookup_hit lookup_miss install refill_index
    request_count response_count memory_request_count beat_count hit_count miss_count install_count
    response_latency capacity_lines checked_words checked_victims passed_subruns capacity_passed
    total_requests total_responses total_refills total_beats total_hits total_misses total_installs
    test_passed
}
foreach signal $ic013_wave_signals {
    log /tb_icache_full_capacity_plru/$signal
    if {![batch_mode]} { add wave -radix hexadecimal /tb_icache_full_capacity_plru/$signal }
}
run -all
set ic013_functional_pass [string trim [examine -radix binary /tb_icache_full_capacity_plru/test_passed]]
quit -sim
if {$ic013_functional_pass ne "1"} { error "IC-013 did not reach functional PASS; inspect the log." }
puts {IC-013 ACCEPTANCE_PASS: functional checks, capacity (128 lines/2048 words), and 128 PLRU subruns passed.}
if {![batch_mode]} {
    vsim -view "$tb_dir/icache_full_capacity_plru.wlf"
    foreach signal $ic013_wave_signals {
        add wave -radix hexadecimal /tb_icache_full_capacity_plru/$signal
    }
    wave zoom full
} elseif {![info exists ::RUNNING_ALL_ICACHE]} {
    quit -f
}
