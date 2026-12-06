# =============================================================================
# setup_uvm_project.do
# Creates QuestaSim GUI Project: C:/KLTN/work/uvm/cv32_l1_uvm.mpf
# Compiles frozen RTL (integration_rtl.f) + UVM Environment (uvm_questa.f)
# with built-in uvm-1.1d (-L mtiUvm) into dedicated `work` inside C:/KLTN/work/uvm/
# (separate from `work_uvm` used by batch regression scripts).
# Usage:
#   do C:/KLTN/work/uvm/setup_uvm_project.do
# =============================================================================

if {[catch {quit -sim}]} {}
catch {project close}

set base_dir   "C:/KLTN/work"
set uvm_dir    "$base_dir/uvm"
set rtl_flist  "$base_dir/rtl/integration/integration_rtl.f"
set uvm_flist  "$uvm_dir/uvm_questa.f"
set questa_dir "C:/intelFPGA/23.1std/questa_fse"
set uvm_src    "$questa_dir/verilog_src/uvm-1.1d/src"
set mpf_path   "$uvm_dir/cv32_l1_uvm.mpf"

foreach old_item [list "$uvm_dir/cv32_l1_uvm.mpf" "$uvm_dir/cv32_l1_uvm.cr.mti" "$uvm_dir/work"] {
    if {[file exists $old_item]} {
        file delete -force $old_item
    }
}

project new $uvm_dir cv32_l1_uvm work

set file_list {}
foreach fl [list $rtl_flist $uvm_flist] {
    set fp [open $fl r]
    set raw [read $fp]
    close $fp
    foreach line [split $raw "\n"] {
        set t [string trim $line]
        if {$t eq "" || [string match "//*" $t] || [string match "#*" $t] || [string match "+*" $t]} {
            continue
        }
        lappend file_list $t
    }
}

set cnt 0
foreach f $file_list {
    if {[file exists $f]} {
        project addfile $f systemverilog
        incr cnt
    } else {
        puts "WARNING: Missing file $f"
    }
}

project close

# Inject all +incdir+ and -L mtiUvm into cv32_l1_uvm.mpf
set fp [open $mpf_path r]
set mpf_data [read $fp]
close $fp

set vlog_flags [join [list \
    "-L mtiUvm" \
    "+incdir+$uvm_src" \
    "+incdir+$uvm_src/macros" \
    "+incdir+$base_dir/rtl/cv32e40p/include" \
    "+incdir+$base_dir/rtl/dcache/include" \
    "+incdir+$base_dir/rtl/dcache/utils/ecc" \
    "+incdir+$uvm_dir/if" \
    "+incdir+$uvm_dir/txn" \
    "+incdir+$uvm_dir/pkg" \
    "+incdir+$uvm_dir/env" \
    "+incdir+$uvm_dir/monitors" \
    "+incdir+$uvm_dir/seq" \
    "+incdir+$uvm_dir/phase3_directed" \
    "+incdir+$uvm_dir/tests" \
] " "]

regsub -all {vlog_options \{\}} $mpf_data "vlog_options {$vlog_flags}" mpf_data

set fp [open $mpf_path w]
puts -nonewline $fp $mpf_data
close $fp

project open $mpf_path
project calculateorder
puts "Added $cnt files to cv32_l1_uvm.mpf. Compiling all..."
project compileall
puts "UVM GUI project ready: $mpf_path"
if {[batch_mode]} {
    quit -f
}
