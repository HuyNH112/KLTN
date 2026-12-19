# Phase 2 QuestaSim Benchmark: CV32E40P No-Cache vs L1 Cache (PF=0 & PF=1)

- **Firmware:** `test_int_suite_64b.hex` (`INT-001..INT-005`, `GOLDEN_SIG = 0x4921ea29`)
- **Cache RTL:** `integration_fpga_rtl.f` (FPGA BRAM Macro SRAMs, 8 KB ICache + 8 KB HPDcache + Domino)
- **No-Cache RTL:** `nocache_rtl.f` (CV32E40P Core + `obi_to_axi4_lite64_bridge`)

| Profile | AXI Delay (AR+R) | No-Cache Cycles | Cache PF=0 Cycles | Cache PF=1 Cycles | Speedup (PF=0) | Speedup (PF=1) | No-Cache AR | Cache PF=0 AR (Reduction) | Cache PF=1 AR (Reduction) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **BRAM_0WAIT** | `0+0` | 5225 | 4879 | 5193 | **1.07x** | **1.01x** | 1922 | 161 (91.62%) | 207 (89.23%) |
| **FAST_L2** | `1+2` | 10440 | 5345 | 5564 | **1.95x** | **1.88x** | 1922 | 161 (91.62%) | 197 (89.75%) |
| **L2_SRAM** | `3+6` | 20842 | 8471 | 7954 | **2.46x** | **2.62x** | 1920 | 161 (91.61%) | 168 (91.25%) |
| **DE10_SDRAM** | `6+14` | 39911 | 10102 | 9338 | **3.95x** | **4.27x** | 1920 | 161 (91.61%) | 164 (91.46%) |
| **DDR3_EXT** | `10+20` | 57259 | 12735 | 11773 | **4.5x** | **4.86x** | 1920 | 161 (91.61%) | 164 (91.46%) |
