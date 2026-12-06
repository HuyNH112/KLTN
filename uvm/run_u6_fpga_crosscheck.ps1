# =============================================================================
# run_u6_fpga_crosscheck.ps1
# Phase U6 (U6-01): FPGA BRAM Macro RTL Cross-Check Suite
# Compiles and executes the representative UVM test suite against
# integration_fpga_rtl.f (synchronous Block-RAM macros without async reset loops)
# and verifies 100% cycle-for-cycle and signature equivalence against Behavioral RTL.
# =============================================================================
param([switch]$SkipCompile)

$vsim      = "C:\intelFPGA\23.1std\questa_fse\win64\vsim.exe"
$uvm       = "C:/KLTN/work/uvm"
$res       = "$uvm/results"
$fpgaFlist = "C:/KLTN/work/rtl/integration/integration_fpga_rtl.f"
New-Item -ItemType Directory -Force -Path $res | Out-Null

$runs = @(
  @{ tag='u6_fpga_basic';     behavRaw='raw_int_pf1.csv';     test='uvm_full_l1_basic_test';          extra='' },
  @{ tag='u6_fpga_smoke';     behavRaw='raw_smoke.csv';       test='uvm_soc_sideband_smoke_test';     extra='' },
  @{ tag='u6_fpga_wb_wt';     behavRaw='raw_u4_wb_wt.csv';    test='uvm_p3_writeback_directed_test';  extra='' },
  @{ tag='u6_fpga_domino_wl'; behavRaw='raw_u4_domino_wl.csv';test='uvm_domino_perf_test';            extra="+uvm_domino_wl_csv_file=$res/domino_wl_fpga.csv" }
)

$summary = @()
$compareRows = @()
$first = -not $SkipCompile

foreach ($r in $runs) {
  $t = $r.tag
  $plus = "+uvm_phase4_coverage_csv_file=$res/fpga_cov_$t.csv +uvm_phase4_coverage_summary_file=$res/fpga_cov_$t.txt " +
          "+uvm_p5_summary_csv_file=$res/fpga_perf_$t.csv +uvm_amat_log_file=$res/fpga_amat_$t.log " +
          "+uvm_perf_csv_file=$res/fpga_raw_$t.csv +uvm_transaction_csv_file=$res/fpga_txn_$t.csv $($r.extra)"
  $skip = if ($first) { 0 } else { 1 }
  $cmd  = "set RTL_FLIST $fpgaFlist; set SKIP_COMPILE $skip; set UVM_TESTNAME $($r.test); set RUN_TAG _$t; set EXTRA_PLUSARGS {$plus}; do $uvm/run_uvm.do"
  Write-Host "=== RUN FPGA CROSS-CHECK: $t ($($r.test)) ==="
  $out = & $vsim -c -do $cmd 2>&1 | Out-String
  $out | Set-Content "$res\run_$t.log"
  $first = $false

  $ue = if ($out -match 'UVM_ERROR :\s+(\d+)') { [int]$Matches[1] } else { -1 }
  $uf = if ($out -match 'UVM_FATAL :\s+(\d+)') { [int]$Matches[1] } else { -1 }
  $errs = @([regex]::Matches($out, 'Errors:\s+(\d+),') | ForEach-Object { [int]$_.Groups[1].Value })
  $maxErr = if ($errs.Count -gt 0) { ($errs | Measure-Object -Maximum).Maximum } else { -1 }
  $pass = ($ue -eq 0) -and ($uf -eq 0) -and ($maxErr -eq 0)

  # Compare against Behavioral raw CSV
  $bFile = Join-Path $res $r.behavRaw
  $fFile = Join-Path $res "fpga_raw_$t.csv"
  if ((Test-Path $bFile) -and (Test-Path $fFile)) {
    $bRow = Import-Csv $bFile | Select-Object -First 1
    $fRow = Import-Csv $fFile | Select-Object -First 1
    $deltaCyc = [int]$fRow.cycles - [int]$bRow.cycles
    $sigMatch = ($bRow.signature -eq $fRow.signature)
    $cntMatch = ($bRow.instr_req -eq $fRow.instr_req) -and
                ($bRow.ic_hit -eq $fRow.ic_hit) -and
                ($bRow.ic_miss -eq $fRow.ic_miss) -and
                ($bRow.load_req -eq $fRow.load_req) -and
                ($bRow.store_req -eq $fRow.store_req) -and
                ($bRow.dc_rd_miss -eq $fRow.dc_rd_miss) -and
                ($bRow.dc_wr_miss -eq $fRow.dc_wr_miss) -and
                ($bRow.domino_fire -eq $fRow.domino_fire)
    $eqStatus = if ($pass -and ($deltaCyc -eq 0) -and $sigMatch -and $cntMatch) { 'IDENTICAL (100%)' } else { 'MISMATCH' }

    $compareRows += [pscustomobject]@{
      test          = $r.test
      behav_cycles  = [int]$bRow.cycles
      fpga_cycles   = [int]$fRow.cycles
      delta_cycles  = $deltaCyc
      behav_ifetch  = [int]$bRow.instr_req
      fpga_ifetch   = [int]$fRow.instr_req
      behav_loads   = [int]$bRow.load_req
      fpga_loads    = [int]$fRow.load_req
      behav_stores  = [int]$bRow.store_req
      fpga_stores   = [int]$fRow.store_req
      behav_ic_miss = [int]$bRow.ic_miss
      fpga_ic_miss  = [int]$fRow.ic_miss
      behav_dc_miss = [int]$bRow.dc_rd_miss
      fpga_dc_miss  = [int]$fRow.dc_rd_miss
      behav_sig     = $bRow.signature
      fpga_sig      = $fRow.signature
      UVM_ERROR     = $ue
      vsim_Errors   = $maxErr
      equivalence   = $eqStatus
    }
  }

  $summary += [pscustomobject]@{
    run         = $t
    test        = $r.test
    rtl_flist   = 'integration_fpga_rtl.f'
    UVM_ERROR   = $ue
    UVM_FATAL   = $uf
    vsim_Errors = $maxErr
    status      = $(if ($pass) {'PASS'} else {'FAIL'})
  }
}

$summary | Format-Table -AutoSize | Out-String | Tee-Object -FilePath "$res\u6_fpga_regression_summary.txt" | Write-Host

if ($compareRows.Count -gt 0) {
  $compareRows | Export-Csv "$res\fpga_crosscheck_comparison.csv" -NoTypeInformation
  Write-Host "=== U6-01 BEHAVIORAL SRAM vs FPGA BRAM CROSS-CHECK MATRIX ==="
  $compareRows | Format-Table -AutoSize | Out-String | Tee-Object -FilePath "$res\u6_crosscheck_summary.txt" | Write-Host
}

if ((Test-Path "$res\domino_wl_detail.csv") -and (Test-Path "$res\domino_wl_fpga.csv")) {
  Write-Host "=== DOMINO WORKLOADS: FPGA BRAM (domino_wl_fpga.csv) ==="
  Import-Csv "$res\domino_wl_fpga.csv" | Format-Table -AutoSize | Out-String | Write-Host
}
