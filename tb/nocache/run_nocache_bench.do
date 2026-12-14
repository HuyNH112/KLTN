# =============================================================================
# run_nocache_bench.do — Phase 2 No-Cache Latency Sweep (5 Profiles)
# =============================================================================
cd C:/KLTN/work/tb/nocache
file mkdir results

if {[file exists work_nocache_bench]} {
    vdel -lib work_nocache_bench -all
}
vlib work_nocache_bench
vmap work work_nocache_bench

vlog -sv -work work_nocache_bench -f C:/KLTN/work/rtl/nocache/nocache_rtl.f
vlog -sv -work work_nocache_bench C:/KLTN/work/tb/integration/tb_axi4_slave_mem.sv
vlog -sv -work work_nocache_bench C:/KLTN/work/tb/nocache/tb_nocache_benchmark.sv

vsim -c -voptargs="+acc" work_nocache_bench.tb_nocache_benchmark -do "run -all; quit -f"
