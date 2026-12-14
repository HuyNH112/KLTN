# =============================================================================
# run_nocache_sanity.do
# Phase 1 Compile & Sanity Simulation for cv32e40p_nocache
# =============================================================================

cd C:/KLTN/work/tb/nocache

if {[file exists work_nocache]} {
    vdel -lib work_nocache -all
}
vlib work_nocache
vmap work work_nocache

# Compile No-Cache RTL (CV32E40P Core + OBI-to-AXI4 64-bit Bridge)
vlog -sv -work work_nocache -f C:/KLTN/work/rtl/nocache/nocache_rtl.f

# Compile Shared AXI4 Slave Memory & Sanity TB
vlog -sv -work work_nocache C:/KLTN/work/tb/integration/tb_axi4_slave_mem.sv
vlog -sv -work work_nocache C:/KLTN/work/tb/nocache/tb_nocache_sanity.sv

# Run Simulation
vsim -c -voptargs="+acc" work_nocache.tb_nocache_sanity -do "run -all; quit -f"
