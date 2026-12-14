# =============================================================================
# run_cache_bench.do — Phase 2 With-Cache (PF=0 & PF=1) Latency Sweep (5x2 Profiles)
# =============================================================================
cd C:/KLTN/work/tb/nocache
file mkdir results

if {[file exists work_cache_bench]} {
    vdel -lib work_cache_bench -all
}
vlib work_cache_bench
vmap work work_cache_bench

vlog -sv -work work_cache_bench -f C:/KLTN/work/rtl/integration/integration_fpga_rtl.f
vlog -sv -work work_cache_bench C:/KLTN/work/tb/integration/tb_axi4_slave_mem.sv
vlog -sv -work work_cache_bench C:/KLTN/work/tb/nocache/tb_cache_benchmark.sv

vsim -c -voptargs="+acc" work_cache_bench.tb_cache_benchmark -do "run -all; quit -f"
