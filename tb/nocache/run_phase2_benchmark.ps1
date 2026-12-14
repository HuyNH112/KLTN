# =============================================================================
# run_phase2_benchmark.ps1
# 1-Click Phase 2 Benchmark Runner: No-Cache vs With-Cache (PF=0 & PF=1)
# Sweeps 5 AXI4 memory latency profiles on QuestaSim 2023.3 and generates:
#   - results/nocache_sweep.csv
#   - results/cache_sweep.csv
#   - results/phase2_comparison_summary.csv
#   - results/phase2_comparison_report.md
# =============================================================================

$ErrorActionPreference = "Stop"

$vsim = "C:\intelFPGA\23.1std\questa_fse\win64\vsim.exe"
$baseDir = "C:\KLTN\work\tb\nocache"
$resDir  = Join-Path $baseDir "results"
New-Item -ItemType Directory -Force -Path $resDir | Out-Null

Write-Host "=== [1/3] Running No-Cache 5-Profile Latency Sweep ===" -ForegroundColor Cyan
& $vsim -c -l (Join-Path $resDir "nocache_bench.log") -do "do C:/KLTN/work/tb/nocache/run_nocache_bench.do"
if ($LASTEXITCODE -ne 0) { throw "No-Cache benchmark failed!" }

Write-Host "`n=== [2/3] Running With-Cache (PF=0 & PF=1) 5-Profile Latency Sweep ===" -ForegroundColor Cyan
& $vsim -c -l (Join-Path $resDir "cache_bench.log") -do "do C:/KLTN/work/tb/nocache/run_cache_bench.do"
if ($LASTEXITCODE -ne 0) { throw "With-Cache benchmark failed!" }

Write-Host "`n=== [3/3] Aggregating CSV & Generating Comparison Report ===" -ForegroundColor Cyan
$ncRows = Import-Csv (Join-Path $resDir "nocache_sweep.csv")
$cRows  = Import-Csv (Join-Path $resDir "cache_sweep.csv")

$profiles = @("BRAM_0WAIT", "FAST_L2", "L2_SRAM", "DE10_SDRAM", "DDR3_EXT")
$summary = @()

foreach ($p in $profiles) {
    $nc  = $ncRows | Where-Object { $_.profile -eq $p } | Select-Object -First 1
    $pf0 = $cRows  | Where-Object { $_.arch -eq "CACHE_PF0" -and $_.profile -eq $p } | Select-Object -First 1
    $pf1 = $cRows  | Where-Object { $_.arch -eq "CACHE_PF1" -and $_.profile -eq $p } | Select-Object -First 1

    $ncCyc  = [double]$nc.cycles
    $pf0Cyc = [double]$pf0.cycles
    $pf1Cyc = [double]$pf1.cycles

    $sp0 = [math]::Round($ncCyc / $pf0Cyc, 2)
    $sp1 = [math]::Round($ncCyc / $pf1Cyc, 2)

    $ncAr  = [double]$nc.axi_ar
    $pf0Ar = [double]$pf0.axi_ar
    $pf1Ar = [double]$pf1.axi_ar
    $arRed0 = [math]::Round(100.0 * (1.0 - ($pf0Ar / $ncAr)), 2)
    $arRed1 = [math]::Round(100.0 * (1.0 - ($pf1Ar / $ncAr)), 2)

    $summary += [PSCustomObject]@{
        Profile          = $p
        Latency_AR_R     = "$($nc.ar_delay)+$($nc.r_latency)"
        NoCache_Cycles   = [int]$ncCyc
        Cache_PF0_Cycles = [int]$pf0Cyc
        Cache_PF1_Cycles = [int]$pf1Cyc
        Speedup_PF0      = "${sp0}x"
        Speedup_PF1      = "${sp1}x"
        NoCache_AXI_AR   = [int]$ncAr
        Cache_PF0_AXI_AR = [int]$pf0Ar
        Cache_PF1_AXI_AR = [int]$pf1Ar
        AR_Red_PF0_Pct   = "${arRed0}%"
        AR_Red_PF1_Pct   = "${arRed1}%"
        Signature        = $nc.signature
    }
}

$sumCsv = Join-Path $resDir "phase2_comparison_summary.csv"
$summary | Export-Csv -NoTypeInformation -Path $sumCsv

$mdLines = @(
    "# Phase 2 QuestaSim Benchmark: CV32E40P No-Cache vs L1 Cache (PF=0 & PF=1)",
    "",
    "- **Firmware:** ``test_int_suite_64b.hex`` (``INT-001..INT-005``, ``GOLDEN_SIG = 0x4921ea29``)",
    "- **Cache RTL:** ``integration_fpga_rtl.f`` (FPGA BRAM Macro SRAMs, 8 KB ICache + 8 KB HPDcache + Domino)",
    "- **No-Cache RTL:** ``nocache_rtl.f`` (CV32E40P Core + ``obi_to_axi4_lite64_bridge``)",
    "",
    "| Profile | AXI Delay (AR+R) | No-Cache Cycles | Cache PF=0 Cycles | Cache PF=1 Cycles | Speedup (PF=0) | Speedup (PF=1) | No-Cache AR | Cache PF=0 AR (Reduction) | Cache PF=1 AR (Reduction) |",
    "| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |"
)

foreach ($row in $summary) {
    $mdLines += "| **$($row.Profile)** | ``$($row.Latency_AR_R)`` | $($row.NoCache_Cycles) | $($row.Cache_PF0_Cycles) | $($row.Cache_PF1_Cycles) | **$($row.Speedup_PF0)** | **$($row.Speedup_PF1)** | $($row.NoCache_AXI_AR) | $($row.Cache_PF0_AXI_AR) ($($row.AR_Red_PF0_Pct)) | $($row.Cache_PF1_AXI_AR) ($($row.AR_Red_PF1_Pct)) |"
}

$mdPath = Join-Path $resDir "phase2_comparison_report.md"
$mdLines | Set-Content -Encoding UTF8 -Path $mdPath

Write-Host "`n=== PHASE 2 SUMMARY TABLE ===" -ForegroundColor Green
$summary | Format-Table -AutoSize
Write-Host "Saved CSV : $sumCsv"
Write-Host "Saved MD  : $mdPath"
