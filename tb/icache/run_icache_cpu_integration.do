# Questa: do C:/KLTN/work/tb/run_icache_cpu_integration.do
# Explicit CPU-only dependencies; DCache, AXI and the incomplete system top are excluded.
set base_dir "C:/KLTN/work"
set tb_dir "$base_dir/tb/icache"
set core_dir "$base_dir/rtl/cv32e40p"
set rtl_dir "$base_dir/rtl/icache"
set lib_dir "$tb_dir/icache_cpu_integration_lib"
if {[catch {quit -sim}]} {}
transcript file "$tb_dir/icache_cpu_integration.log"
transcript on
onerror {abort all}
if {![file exists "$lib_dir/_info"]} { vlib $lib_dir }
set sources [list \
    "$core_dir/include/cv32e40p_pkg.sv" \
    "$core_dir/include/cv32e40p_apu_core_pkg.sv" \
    "$core_dir/include/cv32e40p_fpu_pkg.sv" \
    "$tb_dir/ic012_sim_clock_gate.sv"]
# Only the FF register file: latch and FF files declare the same module name.
foreach module {
    aligner alu alu_div apu_disp compressed_decoder controller core cs_registers
    decoder ex_stage ff_one fifo hwloop_regs id_stage if_stage int_controller
    load_store_unit mult obi_interface popcnt prefetch_buffer prefetch_controller
    register_file_ff sleep_unit
} { lappend sources "$core_dir/cv32e40p_$module.sv" }
foreach name {
    2_icache_pkg.sv 3_icache_data_array.sv 4_icache_tag_array.sv
    5_icache_comparator.sv 6_icache_replacement.sv 8_icache_wrapper.sv 9_icache_top.sv
} { lappend sources "$rtl_dir/$name" }
lappend sources "$tb_dir/IC-012.sv"
vlog -work $lib_dir -sv +incdir+$core_dir/include {*}$sources
vsim -onfinish stop -voptargs=+acc -wlf "$tb_dir/icache_cpu_integration.wlf" \
    -lib $lib_dir tb_icache_cpu_integration +IC012_IMAGE=$tb_dir/ic012_program.hex
foreach signal {
    clk_i rst_ni run_id fetch_enable_i core_sleep_o ack_delay beat_gap
    instr_req instr_addr instr_gnt instr_rvalid instr_rdata instr_err
    mem_req mem_addr mem_ack mem_rvalid mem_rready mem_rdata
    data_req data_addr data_we data_be data_wdata data_gnt data_rvalid
    signature_value done_value signature_seen done_seen pending pending_addr
    lookup_hit lookup_miss install refill_index request_count response_count
    hit_count miss_count memory_request_count beat_count install_count loop_fetch_count
    data_request_count data_response_count response_latency ack_wait_count gap_count
    passed_subruns total_requests total_responses total_refills total_beats total_hits total_misses
} {
    log /tb_icache_cpu_integration/$signal
    if {![batch_mode]} { add wave -radix hexadecimal /tb_icache_cpu_integration/$signal }
}
run -all
if {![batch_mode]} { wave zoom full }
if {[batch_mode] && ![info exists ::RUNNING_ALL_ICACHE]} {
    quit -f
}
