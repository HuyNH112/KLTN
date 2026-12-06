# =============================================================================
# run_uvm.do
# QuestaSim 2023.3 UVM Run Script for cv32e40p_with_cache
# Optional Tcl variables (set before `do`):
#   UVM_TESTNAME, INT_HEX, RTL_FLIST, SKIP_COMPILE (0/1),
#   RUN_TAG (suffix for log/wlf names), EXTRA_PLUSARGS (Tcl list of +args)
# Example:
#   vsim -c -do "set UVM_TESTNAME uvm_soc_sideband_smoke_test; do C:/KLTN/work/uvm/run_uvm.do"
# =============================================================================

set base_dir   "C:/KLTN/work"
set uvm_dir    "$base_dir/uvm"
set res_dir    "$uvm_dir/results"
set tb_int_dir "$base_dir/tb/integration"
set lib_dir    "$uvm_dir/work_uvm"
set questa_dir "C:/intelFPGA/23.1std/questa_fse"
set uvm_src    "$questa_dir/verilog_src/uvm-1.1d/src"

# Tests that execute the MMIO smoke firmware instead of the INT suite
set smoke_tests {uvm_soc_sideband_smoke_test uvm_p4_functional_coverage_test}

if {![info exists UVM_TESTNAME]} {
    if {[info exists ::env(UVM_TESTNAME)] && $::env(UVM_TESTNAME) ne ""} {
        set UVM_TESTNAME $::env(UVM_TESTNAME)
    } else {
        set UVM_TESTNAME "uvm_full_l1_basic_test"
    }
}

if {![info exists RUN_TAG]}        { set RUN_TAG "" }
if {![info exists EXTRA_PLUSARGS]} { set EXTRA_PLUSARGS "" }

if {![info exists INT_HEX]} {
    if {[info exists ::env(INT_HEX)] && $::env(INT_HEX) ne ""} {
        set INT_HEX $::env(INT_HEX)
    } elseif {[lsearch -exact $smoke_tests $UVM_TESTNAME] >= 0} {
        set INT_HEX "$tb_int_dir/programs/test_smoke_suite_64b.hex"
    } elseif {$UVM_TESTNAME eq "uvm_domino_perf_test"} {
        set INT_HEX "$tb_int_dir/programs/test_domino_wl_64b.hex"
    } else {
        set INT_HEX "$tb_int_dir/programs/test_int_suite_64b.hex"
    }
}

if {![info exists RTL_FLIST]} {
    if {[info exists ::env(RTL_FLIST)] && $::env(RTL_FLIST) ne ""} {
        set RTL_FLIST $::env(RTL_FLIST)
    } else {
        set RTL_FLIST "$base_dir/rtl/integration/integration_rtl.f"
    }
}

file mkdir $res_dir
if {[catch {quit -sim}]} {}
transcript file "$res_dir/${UVM_TESTNAME}${RUN_TAG}.log"
transcript on
onerror {quit -code 1}

if {![info exists SKIP_COMPILE] || !$SKIP_COMPILE} {
    if {[file exists $lib_dir]} {
        file delete -force $lib_dir
    }
    vlib $lib_dir

    echo "============================================================"
    echo "UVM_DO: Compiling Frozen RTL ($RTL_FLIST)"
    echo "============================================================"
    vlog -work $lib_dir -sv -f $RTL_FLIST

    echo "============================================================"
    echo "UVM_DO: Compiling UVM Environment (uvm_questa.f)"
    echo "============================================================"
    vlog -work $lib_dir -sv \
        -L mtiUvm \
        "+incdir+$uvm_src" \
        "+incdir+$uvm_src/macros" \
        -f "$uvm_dir/uvm_questa.f"
}

echo "============================================================"
echo "UVM_DO: Launching UVM Test: $UVM_TESTNAME$RUN_TAG (HEX: $INT_HEX)"
echo "============================================================"
vsim -onfinish stop -voptargs=+acc -suppress 8315 \
    -wlf "$res_dir/${UVM_TESTNAME}${RUN_TAG}.wlf" \
    -L mtiUvm \
    -lib $lib_dir tb_cv32_l1_uvm_top cv32e40p_soc_binds \
    +UVM_TESTNAME=$UVM_TESTNAME \
    +INT_HEX=$INT_HEX \
    {*}$EXTRA_PLUSARGS

log -r /*
run -all
if {[batch_mode]} {
    quit -f
}
