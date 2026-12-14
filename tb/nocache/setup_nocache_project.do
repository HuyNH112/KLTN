# =============================================================================
# setup_nocache_project.do
# Creates QuestaSim GUI Project: C:/KLTN/work/tb/nocache/nocache_benchmark.mpf
# Compiles nocache_rtl.f + tb_axi4_slave_mem.sv + tb_nocache_sanity.sv +
# tb_nocache_benchmark.sv into dedicated library `work` inside tb/nocache/.
# Usage:
#   do C:/KLTN/work/tb/nocache/setup_nocache_project.do
# =============================================================================

if {[catch {quit -sim}]} {}
catch {project close}

set base_dir "C:/KLTN/work"
set proj_dir "$base_dir/tb/nocache"
set flist    "$base_dir/rtl/nocache/nocache_rtl.f"
set mpf_path "$proj_dir/nocache_benchmark.mpf"

file mkdir "$proj_dir/results"

foreach old_item [list "$proj_dir/nocache_benchmark.mpf" "$proj_dir/nocache_benchmark.cr.mti" "$proj_dir/work"] {
    if {[file exists $old_item]} {
        file delete -force $old_item
    }
}

project new $proj_dir nocache_benchmark work

# Parse RTL files from nocache_rtl.f
set fp [open $flist r]
set rtl_raw [read $fp]
close $fp

set file_list {}
foreach line [split $rtl_raw "\n"] {
    set t [string trim $line]
    if {$t eq "" || [string match "//*" $t] || [string match "#*" $t] || [string match "+*" $t]} {
        continue
    }
    lappend file_list $t
}

# Add Shared AXI4 Slave Memory & No-Cache Testbenches
lappend file_list \
    "$base_dir/tb/integration/tb_axi4_slave_mem.sv" \
    "$proj_dir/tb_nocache_sanity.sv" \
    "$proj_dir/tb_nocache_benchmark.sv"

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

# Inject +incdir+ option into nocache_benchmark.mpf
set fp [open $mpf_path r]
set mpf_data [read $fp]
close $fp

set inc_flags "+incdir+$base_dir/rtl/cv32e40p/include"
regsub -all {vlog_options \{\}} $mpf_data "vlog_options {$inc_flags}" mpf_data

set fp [open $mpf_path w]
puts -nonewline $fp $mpf_data
close $fp

project open $mpf_path
project calculateorder
puts "Added $cnt files to nocache_benchmark.mpf. Compiling all..."
project compileall
puts "No-Cache GUI project ready: $mpf_path"
if {[batch_mode]} {
    project close
    quit -f
}
