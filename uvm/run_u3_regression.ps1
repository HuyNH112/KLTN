# =============================================================================
# run_u3_regression.ps1
# Phase U3 regression: runs the UVM tests, merges per-run functional coverage,
# and compares Domino prefetch OFF vs ON.
#   powershell -ExecutionPolicy Bypass -File C:\KLTN\work\uvm\run_u3_regression.ps1
# Outputs (C:\KLTN\work\uvm\results\):
#   cov_<run>.csv/.txt, perf_<run>.csv, amat_<run>.log, run_<run>.log
#   coverage_merged.csv / coverage_merged.txt, domino_compare.csv, regression_summary.txt
# =============================================================================
param([switch]$SkipCompile)

$vsim = "C:\intelFPGA\23.1std\questa_fse\win64\vsim.exe"
$uvm  = "C:/KLTN/work/uvm"
$res  = "$uvm/results"
New-Item -ItemType Directory -Force -Path $res | Out-Null

$runs = @(
  @{ tag='int_pf1';   test='uvm_full_l1_basic_test';          extra='+prefetch_en=1' },
  @{ tag='smoke';     test='uvm_p4_functional_coverage_test'; extra='' },
  @{ tag='stress';    test='uvm_axi4_stress_err_test';        extra='' },
  @{ tag='reset';     test='uvm_p3_reset_basic_test';         extra='' },
  @{ tag='perf_pf0';  test='uvm_p5_perf_collector_test';      extra='+prefetch_en=0' },
  @{ tag='perf_pf1';  test='uvm_p5_perf_collector_test';      extra='+prefetch_en=1' }
)

$summary = @()
$first = -not $SkipCompile
foreach ($r in $runs) {
  $t = $r.tag
  $plus = "+uvm_phase4_coverage_csv_file=$res/cov_$t.csv +uvm_phase4_coverage_summary_file=$res/cov_$t.txt " +
          "+uvm_p5_summary_csv_file=$res/perf_$t.csv +uvm_amat_log_file=$res/amat_$t.log " +
          "+uvm_perf_csv_file=$res/raw_$t.csv +uvm_transaction_csv_file=$res/txn_$t.csv $($r.extra)"
  $skip = if ($first) { 0 } else { 1 }
  $cmd  = "set SKIP_COMPILE $skip; set UVM_TESTNAME $($r.test); set RUN_TAG _$t; set EXTRA_PLUSARGS {$plus}; do $uvm/run_uvm.do"
  Write-Host "=== RUN $t ($($r.test)) ==="
  $out = & $vsim -c -do $cmd 2>&1 | Out-String
  $out | Set-Content "C:\KLTN\work\uvm\results\run_$t.log"
  $first = $false

  $ue = if ($out -match 'UVM_ERROR :\s+(\d+)') { [int]$Matches[1] } else { -1 }
  $uf = if ($out -match 'UVM_FATAL :\s+(\d+)') { [int]$Matches[1] } else { -1 }
  $errs = @([regex]::Matches($out, 'Errors:\s+(\d+),') | ForEach-Object { [int]$_.Groups[1].Value })
  $maxErr = if ($errs.Count -gt 0) { ($errs | Measure-Object -Maximum).Maximum } else { -1 }
  $pass = ($ue -eq 0) -and ($uf -eq 0) -and ($maxErr -eq 0)
  $summary += [pscustomobject]@{ run=$t; test=$r.test; UVM_ERROR=$ue; UVM_FATAL=$uf; vsim_Errors=$maxErr; status=$(if ($pass) {'PASS'} else {'FAIL'}) }
}

# ---- Merge functional coverage across runs --------------------------------
$merged = @{}
$order  = New-Object System.Collections.ArrayList
Get-ChildItem "C:\KLTN\work\uvm\results\cov_*.csv" | ForEach-Object {
  Import-Csv $_.FullName | ForEach-Object {
    if (-not $merged.ContainsKey($_.bin)) { $merged[$_.bin] = @{ cat=$_.category; hits=0 }; [void]$order.Add($_.bin) }
    $merged[$_.bin].hits += [int]$_.hits
  }
}
$rows = foreach ($b in $order) { [pscustomobject]@{ bin=$b; category=$merged[$b].cat; hits=$merged[$b].hits; covered=[int]($merged[$b].hits -gt 0) } }
$rows | Export-Csv "C:\KLTN\work\uvm\results\coverage_merged.csv" -NoTypeInformation
$tot = @($rows).Count; $hit = @($rows | Where-Object { $_.covered -eq 1 }).Count
$lines = @("MERGED functional coverage across $((Get-ChildItem 'C:\KLTN\work\uvm\results\cov_*.csv').Count) runs: $hit / $tot bins ($([math]::Round(100.0*$hit/[math]::Max($tot,1),1))%)")
$rows | Group-Object category | ForEach-Object {
  $h = @($_.Group | Where-Object { $_.covered -eq 1 }).Count
  $lines += ("  {0,-8} {1} / {2}" -f $_.Name, $h, $_.Count)
}
$lines += "UNHIT BINS:"
$rows | Where-Object { $_.covered -eq 0 } | ForEach-Object { $lines += "  - $($_.bin) ($($_.category))" }
$lines | Set-Content "C:\KLTN\work\uvm\results\coverage_merged.txt"

# ---- Domino OFF vs ON ------------------------------------------------------
$p0f = "C:\KLTN\work\uvm\results\perf_perf_pf0.csv"; $p1f = "C:\KLTN\work\uvm\results\perf_perf_pf1.csv"
if ((Test-Path $p0f) -and (Test-Path $p1f)) {
  $a = Import-Csv $p0f; $b = Import-Csv $p1f
  $m0 = [int]$a.dc_rd_miss; $m1 = [int]$b.dc_rd_miss
  $c0 = [int]$a.exec_cycles; $c1 = [int]$b.exec_cycles
  $cmp = [pscustomobject]@{
    dc_rd_miss_pf0 = $m0; dc_rd_miss_pf1 = $m1
    miss_coverage_pct = [math]::Round(100.0 * ($m0 - $m1) / [math]::Max($m0,1), 2)
    exec_cycles_pf0 = $c0; exec_cycles_pf1 = $c1
    speedup = [math]::Round($c0 / [math]::Max($c1,1), 4)
    ld_lat_pf0 = $a.ld_lat_avg; ld_lat_pf1 = $b.ld_lat_avg
    amat_data_meas_pf0 = $a.amat_data_meas; amat_data_meas_pf1 = $b.amat_data_meas
    pf_pred_accuracy = $b.pf_pred_accuracy; pf_fetch_accuracy = $b.pf_fetch_accuracy
    pf_timely = $b.pf_timely; pf_late = $b.pf_late; pf_filtered_used = $b.pf_filtered_used
    axi_ar_dc_pf0 = $a.axi_ar_dc; axi_ar_dc_pf1 = $b.axi_ar_dc
  }
  $cmp | Export-Csv "C:\KLTN\work\uvm\results\domino_compare.csv" -NoTypeInformation
  $cmp | Format-List | Out-String | Write-Host
}

$summary | Format-Table -AutoSize | Out-String | Tee-Object -FilePath "C:\KLTN\work\uvm\results\regression_summary.txt" | Write-Host
$lines | Write-Host
