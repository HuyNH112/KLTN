# =============================================================================
# setup_integration_project.do
# Creates QuestaSim GUI Project: C:/KLTN/work/tb/integration/soc_integration.mpf
# Compiles frozen RTL (integration_rtl.f) + Integration/Smoke/Domino TBs into
# dedicated library `work` inside tb/integration/ (without touching work_int_tb).
# Usage:
#   do C:/KLTN/work/tb/integration/setup_integration_project.do
# =============================================================================

if {[catch {quit -sim}]} {}
catch {project close}

set base_dir "C:/KLTN/work"
set proj_dir "$base_dir/tb/integration"
set flist    "$base_dir/rtl/integration/integration_rtl.f"
set mpf_path "$proj_dir/soc_integration.mpf"

foreach old_item [list "$proj_dir/soc_integration.mpf" "$proj_dir/soc_integration.cr.mti" "$proj_dir/work"] {
    if {[file exists $old_item]} {
        file delete -force $old_item
    }
}

project new $proj_dir soc_integration work

# Parse RTL files from integration_rtl.f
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

# Add Integration SVA, Binds, Slave Memory & 3 Top Testbenches
lappend file_list \
    "$proj_dir/tb_axi4_slave_mem.sv" \
    "$proj_dir/tb_obi_cache_monitors.sv" \
    "$proj_dir/sva_obi_axi_protocol.sv" \
    "$proj_dir/cv32e40p_soc_probe_if.sv" \
    "$proj_dir/cv32e40p_soc_binds.sv" \
    "$proj_dir/tb_cv32e40p_with_cache.sv" \
    "$proj_dir/tb_protocol_smoke.sv" \
    "$proj_dir/tb_domino_workloads.sv"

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

# Inject +incdir+ options into soc_integration.mpf
set fp [open $mpf_path r]
set mpf_data [read $fp]
close $fp

set inc_flags "+incdir+$base_dir/rtl/cv32e40p/include +incdir+$base_dir/rtl/dcache/include +incdir+$base_dir/rtl/dcache/utils/ecc"
regsub -all {vlog_options \{\}} $mpf_data "vlog_options {$inc_flags}" mpf_data

set fp [open $mpf_path w]
puts -nonewline $fp $mpf_data
close $fp

project open $mpf_path
project calculateorder
puts "Added $cnt files to soc_integration.mpf. Compiling all..."
project compileall
puts "Integration GUI project ready: $mpf_path"
if {[batch_mode]} {
    quit -f
}
