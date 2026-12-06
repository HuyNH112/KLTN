# Run in Questa Transcript: do C:/KLTN/work/tb/run_icache_smoke.do
set base_dir "C:/KLTN/work"
set tb_dir "$base_dir/tb/icache"
set rtl_dir "$base_dir/rtl/icache"
set lib_dir "$tb_dir/icache_smoke_lib"

if {[catch {quit -sim}]} {}
transcript file "$tb_dir/icache_smoke.log"
transcript on
onerror {abort all}

if {![file exists "$lib_dir/_info"]} {
    vlib $lib_dir
}
vlog -work $lib_dir -sv \
    "$rtl_dir/2_icache_pkg.sv" \
    "$rtl_dir/3_icache_data_array.sv" \
    "$rtl_dir/4_icache_tag_array.sv" \
    "$rtl_dir/5_icache_comparator.sv" \
    "$rtl_dir/6_icache_replacement.sv" \
    "$rtl_dir/8_icache_wrapper.sv" \
    "$rtl_dir/9_icache_top.sv" \
    "$tb_dir/tb_icache_smoke.sv"

vsim -onfinish stop -voptargs=+acc -wlf "$tb_dir/icache_smoke.wlf" \
    -lib $lib_dir tb_icache_smoke

foreach signal {
    clk_i rst_ni instr_req_i instr_addr_i instr_gnt_o
    instr_rvalid_o instr_rdata_o instr_err_o
    mem_req_o mem_addr_o mem_we_o mem_ack_i
    mem_rvalid_i mem_rready_o mem_rdata_i
    request_count response_count memory_request_count beat_count
} {
    log /tb_icache_smoke/$signal
    if {![batch_mode]} {
        add wave -radix hexadecimal /tb_icache_smoke/$signal
    }
}
run -all
if {![batch_mode]} {
    wave zoom full
}
if {[batch_mode] && ![info exists ::RUNNING_ALL_ICACHE]} {
    quit -f
}
