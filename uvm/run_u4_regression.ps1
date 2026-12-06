# =============================================================================
# run_u4_regression.ps1
# Phase U4 Regression: Directed ICache/DCache/WB-vs-WT/Corner-Ordering + Domino WL Suite
# =============================================================================
param([switch]$SkipCompile)

$vsim = "C:\intelFPGA\23.1std\questa_fse\win64\vsim.exe"
$uvm  = "C:/KLTN/work/uvm"
$res  = "$uvm/results"
New-Item -ItemType Directory -Force -Path $res | Out-Null

$runs = @(
  @{ tag='u4_icache';    test='uvm_p3_icache_directed_test';    extra='' },
  @{ tag='u4_dcache';    test='uvm_p3_dcache_directed_test';    extra='' },
  @{ tag='u4_wb_wt';     test='uvm_p3_writeback_directed_test'; extra='' },
  @{ tag='u4_ordering';  test='uvm_p3_corner_ordering_test';    extra='' },
  @{ tag='u4_domino_wl'; test='uvm_domino_perf_test';           extra="+uvm_domino_wl_csv_file=$res/domino_wl_detail.csv" }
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

$summary | Format-Table -AutoSize | Out-String | Tee-Object -FilePath "C:\KLTN\work\uvm\results\u4_regression_summary.txt" | Write-Host

if (Test-Path "C:\KLTN\work\uvm\results\domino_wl_detail.csv") {
  Write-Host "=== DOMINO WL-1..WL-4 BENCHMARK DETAIL ==="
  Import-Csv "C:\KLTN\work\uvm\results\domino_wl_detail.csv" | Format-Table -AutoSize | Out-String | Write-Host
}

# Merge functional coverage across all U1..U4 runs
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
$covFiles = @(Get-ChildItem "C:\KLTN\work\uvm\results\cov_*.csv").Count
$lines = @("MERGED functional coverage across $covFiles runs (U1..U4): $hit / $tot bins ($([math]::Round(100.0*$hit/[math]::Max($tot,1),1))%)")
$rows | Group-Object category | ForEach-Object {
  $h = @($_.Group | Where-Object { $_.covered -eq 1 }).Count
  $lines += ("  {0,-8} {1} / {2}" -f $_.Name, $h, $_.Count)
}
$lines += "UNHIT BINS:"
$rows | Where-Object { $_.covered -eq 0 } | ForEach-Object { $lines += "  - $($_.bin) ($($_.category))" }
$lines | Set-Content "C:\KLTN\work\uvm\results\coverage_merged.txt"
$lines | Write-Host
