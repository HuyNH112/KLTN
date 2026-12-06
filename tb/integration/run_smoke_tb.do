# QuestaSim 2023.3 Run Script: Pre-UVM Protocol & Port Smoke Suite (SMK-002..SMK-008)
# Usage: vsim -c -do "do C:/KLTN/work/tb/integration/run_smoke_tb.do"

set base_dir "C:/KLTN/work"
set tb_dir   "$base_dir/tb/integration"
set lib_dir  "$tb_dir/work_smoke_tb"

if {[catch {quit -sim}]} {}
transcript file "$tb_dir/smoke_tb.log"
transcript on
onerror {quit -code 1}

if {[file exists $lib_dir]} {
    file delete -force $lib_dir
}
vlib $lib_dir

vlog -work $lib_dir -sv -f "$base_dir/rtl/integration/integration_rtl.f"
vlog -work $lib_dir -sv \
    "$tb_dir/tb_axi4_slave_mem.sv" \
    "$tb_dir/sva_obi_axi_protocol.sv" \
    "$tb_dir/cv32e40p_soc_probe_if.sv" \
    "$tb_dir/cv32e40p_soc_binds.sv" \
    "$tb_dir/tb_protocol_smoke.sv"

vsim -onfinish stop -voptargs=+acc -wlf "$tb_dir/smoke_tb.wlf" \
    -lib $lib_dir tb_protocol_smoke \
    +SMK_HEX=$tb_dir/programs/test_smoke_suite_64b.hex

run -all
if {[batch_mode]} {
    quit -f
}
