# ĐẶC TẢ & KẾ HOẠCH XÁC THỰC UVM (UVM VERIFICATION SPECIFICATION & TESTPLAN)

> **Đề tài KLTN:** Thiết kế và tích hợp bộ nhớ đệm L1 Cache cho bộ vi xử lý RISC-V (`cv32e40p_with_cache`)  
> **Sinh viên thực hiện:** Nguyễn Hoàng Huy — MSSV: 22200074  
> **Vị trí tài liệu:** `C:\KLTN\work\uvm\specs_uvm.md`  
> **Trạng thái cập nhật:** Hoàn tất nghiệm thu toàn bộ **Pha U1, U2, U3, U4, U5 & U6** (`18/11/2026`, đạt **`61/61 = 100%` Functional Coverage** & **`100%` FPGA BRAM Cycle Equivalence**)

---

## PHẦN 1: MỤC TIÊU VÀ CÁC TIÊU CHUẨN XÁC THỰC UVM

### 1.1. Mục tiêu Xác thực (Verification Objectives)
Môi trường UVM tại `C:\KLTN\work\uvm\` được xây dựng nhằm xác thực toàn diện hệ thống SoC **RISC-V CV32E40P + L1 ICache + L1 HPDcache + Domino Temporal Prefetcher + L2 AXI4 Arbiter** (`cv32e40p_with_cache` — RTL đóng băng ngày `16/11/2026`) ở cả mức chức năng, giao thức, trường hợp biên và hiệu năng định lượng:

1. **Tính đúng đắn Kiến trúc & Nhất quán Dữ liệu (Functional & Data Coherency):**
   - Đảm bảo mọi lệnh `IFETCH`, `LOAD` (`LB/LBU/LH/LHU/LW`), `STORE` (`SB/SH/SW`) và truy cập lệch biên (misaligned 2-beat OBI) trả về dữ liệu khớp 100% với bộ nhớ tham chiếu (`Shadow Memory Scoreboard`) trong cả chế độ **Write-Back (`WB`)**, **Write-Through (`WT`)** và **Uncacheable/MMIO**.
   - Đảm bảo **Domino Prefetcher** (MHT-1, MHT-2 với 16-bit Tag Check, Multi-degree `MAX_EXTRA_DEGREE=3`, 128-bit Prefetched-Block Bit Tracker) không bao giờ làm sai lệch dữ liệu cache, kể cả khi đụng độ với `WBUF`, `MSHR`, hay tranh chấp Port 0/Port 1.
2. **Tuân thủ Giao thức Bus & Ngoại vi SoC (Protocol & Sideband Compliance):**
   - Kiểm chứng giao thức **OBI 32-bit** (Front-side L1) và **AXI4 Full 64-bit, 5-bit ID** (Back-side L2) dưới mọi điều kiện trễ bất đối xứng, backpressure `READY/VALID`, `R` beat interleaving (`RID[4]`), `B` out-of-order, và tiêm lỗi `SLVERR`/`DECERR`.
   - Kiểm chứng đầy đủ các cơ chế điều khiển SoC: Safe `ic_flush_req_i` (idle & mid-refill), `dc_wbuf_flush_i`, `WFI` + `irq_i[31:0]`, `debug_req_i` + `fetch_enable_i`, và phục hồi sạch khi `rst_ni` tác động giữa burst AXI.
3. **Đo lường Độ phủ & Hiệu năng Định lượng phục vụ Báo cáo KLTN & FPGA:**
   - Thu thập Functional Coverage (không dùng `covergroup`) và SVA Coverage xuất ma trận CSV.
   - Đo đạc định lượng **Cycles, Hit/Miss Rate, AMAT, Domino Miss Coverage, Prefetch Accuracy, Timeliness, Normalized Speedup** trên nhiều mức độ trễ L2 và đối chứng **Behavioral SRAM (`integration_rtl.f`) vs FPGA BRAM Macro (`integration_fpga_rtl.f`)**.

---

### 1.2. Các Tiêu chuẩn Kỹ thuật Bắt buộc (Verification Standards)

| Hạng mục | Tiêu chuẩn Áp dụng | Chi tiết & Lý do |
| :--- | :--- | :--- |
| **1. Đóng băng RTL** | **Read-Only RTL (`C:\KLTN\work\rtl\`)** | Tuyệt đối không sửa RTL trong quá trình làm UVM trừ khi phát hiện bug phần cứng có bằng chứng thực nghiệm và được phê duyệt. |
| **2. Tương thích QuestaSim Starter** | **Zero `vsim-1` (`uvm-1.1d` / `mtiUvm`)** | Không dùng `rand`/`randc`, `.randomize()`, `randcase`, `` `uvm_do ``, `covergroup`/`coverpoint`. Dùng `$urandom`/`$urandom_range(seed)`, `start_item()`/`finish_item()`, SVA `assert`/`cover property` và SV class associative-array counters. |
| **3. Quan sát Không xâm lấn** | **`bind` + Top-level Telemetry** | Dùng [`cv32e40p_soc_probe_if.sv`](file:///C:/KLTN/work/tb/integration/cv32e40p_soc_probe_if.sv) (`bind`) và 7 chân `evt_*_o` của DUT; giữ đường dẫn gọn để chạy được cả Behavioral lẫn FPGA BRAM macro. |
| **4. Chuẩn Firmware & FPGA** | **RISC-V GCC 15.2.0 `.hex`** | Chương trình test biên dịch từ C/ASM (`-march=rv32i_zicsr -mabi=ilp32 -O2`) ra `.hex`, dùng chung được cho cả UVM `tb_axi4_slave_mem` và FPGA `axi4_bram_l2_slave`. |
| **5. Chuẩn Scoreboard** | **Byte-Accurate Shadow Memory + `dir_init`** | Tôn trọng tối thiểu **64 chu kỳ `dir_init`** sau reset trước khi bật `fetch_enable`; đối chiếu mọi byte Load hợp lệ (`mismatch == 0`); kiểm tra `GOLDEN_SIG = 0x4921EA29` và `DONE = 0xACED0001`. |
| **6. Chuẩn Waveform & Log** | **Batch-Safe WLF & Zero-Error Gate** | Kết thúc test bằng `quit -f` (không dùng `dataset save` ghi đè sau `$finish` làm cụt WLF); mọi test đạt chuẩn phải có `Errors: 0`, `UVM_ERROR: 0`, `UVM_FATAL: 0`, `SVA Errors: 0`. |

---

## PHẦN 2: TESTPLAN CÁC PHASE UVM (CẬP NHẬT ĐẾN `17/11/2026`)

### 2.1. Tổng quan Tiến độ theo Phase (`U1 .. U6`)

| Phase | Tên Phase | Trạng thái | Mục tiêu Cốt lõi |
| :---: | :--- | :---: | :--- |
| **U1** | Hạ tầng UVM Skeleton, Interfaces, Monitors, Shadow Scoreboard & Sanity | **PASS (100%)** | Dựng trọn vẹn khung `C:\KLTN\work\uvm\`, biên dịch sạch `0 Errors` trên QuestaSim 2023.3, chạy pass `uvm_full_l1_basic_test` (`5,258` cyc, `187/187` load cmp, `0` mismatch). |
| **U2** | Active Sideband Control (`soc_ctrl_agent`) & AXI4 Stress Sequences | **PASS (100%)** | Đã triển khai `cv32_l1_ctrl_agent` (`sequencer` + `driver`) lái Sidebands (`Flush`, `IRQ`, `Debug`, `WB/WT`, `Uncacheable`, `Mid-Reset`) và stress AXI4 (`$urandom_range` delays, `R` interleave, `B` reorder, `SLVERR/DECERR`) đạt `100% PASS` trên cả 3 test `U2-01..U2-03`. |
| **U3** | Scoreboard Mở rộng, Functional Coverage Matrix & Perf/AMAT Collector | **PASS (100%)** | Mở rộng `cv32_l1_coverage` lên 61 bins (phủ **60/61 = 98.4%** sau 6 runs), nâng cấp `cv32_l1_perf_collector` đo AMAT thực/lý thuyết & Domino Accuracy/Timeliness (`97.14%` timely ratio), tự động xuất CSV/TXT qua `run_u3_regression.ps1`. |
| **U4** | Directed & Domino Prefetcher Verification (`uvm_p3_*`, `uvm_domino_*`) | **PASS (100%)** | Hoàn tất `U4-01..U4-04` (ICache 8-beat invariant, DCache 1/2/4B & even/odd lanes, Dual-Pass WB vs WT contrast `374/374` load cmp, ROB Ordering) và `U4-05` (`WL-1..WL-4` đạt `93.75%` & `87.50%` Miss Cov, `1.26x` Speedup, `100%` Timeliness). |
| **U5** | Multi-Seed SoC Corner Stress & Latency Sweep | **PASS (100%)** | Hoàn tất `U5-01` (quét 4 profile trễ AXI4 `NO_WAIT..RANDOM_WAIT`) và `U5-02` (3 seeds `$urandom` + pipelined WT/WB WBUF `b_reorder=18`), đóng kín **`61/61 (100.0%)`** functional coverage bins. |
| **U6** | FPGA Cross-Check (`integration_fpga_rtl.f`) & Chốt Số liệu Báo cáo KLTN | **PASS (100%)** | Hoàn tất `U6-01` (`run_u6_fpga_crosscheck.ps1`) trên 4 test đại diện dùng FPGA BRAM macro (`integration_fpga_rtl.f`): đạt `0 Errors`, `0 X/Z`, `delta_cycles = 0` (**100% IDENTICAL** với Behavioral SRAM). |

---

### 2.2. Bảng Chi tiết Testplan Từng Testcase

| Test ID | UVM Test Class (`+UVM_TESTNAME`) | Phase | Đối tượng & Kịch bản Kiểm thử | Tiêu chí Nghiệm thu (Pass Criteria) | Trạng thái |
| :--- | :--- | :---: | :--- | :--- | :---: |
| **`U1-01`** | `uvm_full_l1_basic_test` | **U1** | Chạy `test_int_suite_64b.hex` (`INT-001..005`), AXI fast, `PF=1`, `WB=1`. Kiểm tra 9 monitors, Shadow Scoreboard, SVA OBI/AXI. | `sig=0x4921EA29`, `done=1`, `load_cmp=187/187`, `mismatch=0`, `UVM_ERROR=0`, `Errors=0`. | **PASS** (`5,258` cyc) |
| **`U2-01`** | `uvm_p3_reset_basic_test` | **U2/U4** | Kiểm tra reset sạch, chờ `dir_init`, và mid-flight `rst_ni=0` giữa AXI burst + phục hồi chạy lại. | Phục hồi sạch về Idle, không `X/Z`, hoàn tất pass sau reset (`187/187` load cmp, `mismatch=0`). | **PASS** (`5,258` cyc post-rst) |
| **`U2-02`** | `uvm_soc_sideband_smoke_test` | **U2** | Lái `soc_ctrl_agent`: Uncacheable MMIO (`0x1000_0000` + `ext_uncacheable_i`), Safe ICache Flush (idle & mid-refill), `dc_wbuf_flush`, `IRQ11/16`, `Debug Halt 0x380`. | Đủ telemetry flush/irq/dbg/mmio (`18/18` bins, `r_err=33`, `b_err=2`, `dom_fire=30`), 0 lỗi SVA, `mismatch=0`. | **PASS** (`8,943` cyc) |
| **`U2-03`** | `uvm_axi4_stress_err_test` | **U2** | Tiêm `ar/r/aw/w/b` latency bất đối xứng (`$urandom_range`) + `R` interleave + `B` reorder trên `test_int_suite_64b.hex`. | `sig=0x4921EA29`, `r_interleaves=118`, `arb_contentions=11`, `load_cmp=187/187`, `mismatch=0`, `UVM_ERROR=0`. | **PASS** (`8,479` cyc) |
| **`U3-01`** | `uvm_p4_functional_coverage_test` | **U3** | Chạy tổ hợp kịch bản trên 61 bins (`cv32_l1_coverage`) & merge đa lượt (`run_u3_regression.ps1`); xuất CSV/TXT ma trận coverage. | In-run `57/61 (93.4%)` >= goal `70%`; Merged 6 runs đạt **`60/61 (98.4%)`** (chỉ còn `AXI_B_REORDER`), `UVM_ERROR=0`. | **PASS** (`98.4%` merged) |
| **`U3-02`** | `uvm_p5_perf_collector_test` | **U3** | Thu thập `AMAT`, Hit/Miss rate, `Prefetch Coverage`, `Accuracy`, `Timeliness` đối chứng `PF=0` vs `PF=1`; kiểm tra bất biến khớp `perf_if` & `scoreboard`. | `PF=0`: `ld_lat=5.588`, `dc_hit=59.18%`; `PF=1`: `ld_lat=5.257`, `dc_hit=62.34%`, `pred_acc=73.58%`, `timely_ratio=97.14%`, `UVM_ERROR=0`. | **PASS** (`PF=0` & `PF=1`) |
| **`U4-01`** | `uvm_p3_icache_directed_test` | **U4** | Kiểm chứng chuyên sâu ICache (Hit/Miss/Refill 8-beat/PLRU/Safe Flush). | `ifetch=1808`, `ic_ar=69`, `ic_r_beats=552` (`8x69`), `flush_ack=1`, `UVM_ERROR=0`. | **PASS** (`5,258` cyc) |
| **`U4-02`** | `uvm_p3_dcache_directed_test` | **U4** | Kiểm chứng DCache Load/Store 1B/2B/4B, Misaligned 2-beat, Even/Odd 64b lanes, RAW Hazard. | `loads=187`, `stores=129`, `load_cmp=187/187`, `mismatch=0`, đủ sub-word/lane bins. | **PASS** (`5,258` cyc) |
| **`U4-03`** | `uvm_p3_writeback_directed_test` | **U4** | Dual-Pass đối chứng **Write-Back (`WB=1`)** vs **Write-Through (`WB=0`)** + WBUF flush. | `WB`: `aw=49, w=392 (8x49)` vs `WT`: `aw=111, w=174`; `total_load_cmp=374/374`, `mismatch=0`. | **PASS** (Dual-Pass) |
| **`U4-04`** | `uvm_p3_corner_ordering_test` | **U4** | Kiểm tra bảo toàn thứ tự In-Order trên ROB `DEPTH=2` dưới trễ AXI bất đối xứng & interleave. | `r_interleave=98`, `arb_contention=4`, `load_cmp=187/187`, `mismatch=0`, `0` lỗi SVA. | **PASS** (`7,572` cyc) |
| **`U4-05`** | `uvm_domino_perf_test` | **U4** | Dual-Pass `WL-1..WL-4` (`test_domino_wl_64b.hex`, `PF=0` vs `PF=1`) theo IEEE CAL 2017. | `WL-1`: Cov `93.75%` (`1.13x`); `WL-2`: Cov `61.54%` (`1.05x`); `WL-3`: Cov `87.50%`, Acc `93.33%`, Speedup **`1.26x`**; `WL-4`: Over `0.00%`. | **PASS** (Dual-Pass) |
| **`U5-01`** | `uvm_p6_perf_test` | **U5** | Quét 4 profile độ trễ AXI4 (`NO_WAIT`, `FIXED_WAIT`, `LONG_WAIT`, `RANDOM_WAIT`) & đo AMAT. | Cả 4 profile đạt `sig=0x4921EA29`, `total_load_cmp=748/748`, `mismatch=0`, xuất `uvm_p6_latency_sweep.csv`. | **PASS** (4 Profiles) |
| **`U5-02`** | `uvm_p7_random_locality_test` | **U5** | Đa seed (`seed=1..3` qua `$urandom`) + Pipelined WT/WB WBUF (`b_reorder=18`) + R-interleave. | Cả 3 seed đạt `sig=0x4921EA29`, `b_reorder=18`, `total_load_cmp=561/561`, `mismatch=0`, phủ kín **`61/61 (100%)` bins**. | **PASS** (`100%` Cov) |
| **`U6-01`** | `uvm_fpga_crosscheck_suite` | **U6** | Chạy lại `U1-01`, `U2-02`, `U4-03`, `U4-05` với `RTL_FLIST=integration_fpga_rtl.f` (FPGA BRAM macro). | Kết quả & cycle đồng nhất 100% với Behavioral (`delta_cycles=0`, `0 X/Z`, `0 Errors`). | **PASS** (`100% Eq`) |

---

### 2.3. Ảnh chụp Kết quả Regression U1–U3 (`17/11/2026`)
- **Regression Script:** `C:\KLTN\work\uvm\run_u3_regression.ps1` → **6/6 PASS** (`0 UVM_ERROR`, `0 UVM_FATAL`, `0 UVM_WARNING`, `0 Errors`).
- **Performance / AMAT / Domino (`results/domino_compare.csv` trên `test_int_suite_64b.hex`):**
  - `PF=0`: `4,855` exec_cycles, `dc_rd_miss = 92`, `dc_hit_rate = 59.18%`, `ld_lat_avg = 5.588` cycles.
  - `PF=1`: `5,169` exec_cycles, `dc_rd_miss = 76` (**`17.39%`** miss coverage), `dc_hit_rate = 62.34%`, `ld_lat_avg = 5.257` cycles, `pf_pred_accuracy = 73.58%`, `pf_fetch_accuracy = 85.37%`, **`pf_timely_ratio = 97.14%`** (`34` timely, `1` late, `4` filtered).

### 2.4. Ảnh chụp Kết quả Regression Pha U4 (`18/11/2026`)
- **Regression Script:** `C:\KLTN\work\uvm\run_u4_regression.ps1` → **5/5 PASS** (`u4_icache`, `u4_dcache`, `u4_wb_wt`, `u4_ordering`, `u4_domino_wl`; `0 UVM_ERROR`, `0 UVM_FATAL`, `0 Errors`).
- **Functional Coverage Merged (`results/coverage_merged.txt`, 11 runs `U1..U4`):** **`60 / 61` bins (`98.4%`)** (`SYS 4/4`, `CORE 14/14`, `POLICY 5/5`, `ICACHE 5/5`, `DCACHE 11/11`, `DOMINO 6/6`, `CTRL 8/8`, `AXI4 7/8` — còn `AXI_B_REORDER` sẽ đóng kín ở Pha U5).
- **Domino Benchmark Suite (`results/domino_wl_detail.csv`, Dual-Pass `PF=0` vs `PF=1` trên `test_domino_wl_64b.hex`):**
  - **`WL-1_PointerChase`:** Cycles `2,501 → 2,215` (**`1.13x`**), Miss `16 → 1` (**`93.75%`** Coverage), Accuracy `88.24%`, Timeliness `100.00%`, `sig=0xb741ed1a`.
  - **`WL-2_DivergentMHT2`:** Cycles `2,152 → 2,056` (**`1.05x`**), Miss `13 → 5` (**`61.54%`** Coverage), Accuracy `61.54%`, Timeliness `100.00%`, `sig=0xbb0fde83`.
  - **`WL-3_HighLatDRAM`:** Cycles `3,921 → 3,123` (**`1.26x`**), Miss `16 → 2` (**`87.50%`** Coverage), Accuracy **`93.33%`**, Overpred **`6.25%`**, Timeliness `100.00%`, `sig=0xa7387bc3`.
  - **`WL-4_BaseControl`:** Cycles `811 → 811` (`1.00x`), Miss `8 → 8`, `pf_issued = 0`, Overpred **`0.00%`**, `sig=0xf00d0204`.

### 2.5. Ảnh chụp Kết quả Regression Pha U5 & Đóng kín 100% Functional Coverage (`18/11/2026`)
- **Regression Script:** `C:\KLTN\work\uvm\run_u5_regression.ps1` → **2/2 PASS** (`u5_p6_sweep`, `u5_p7_multiseed`; `0 UVM_ERROR`, `0 UVM_FATAL`, `0 Errors`).
- **4-Profile AXI4 Latency Sweep (`results/uvm_p6_latency_sweep.csv`, `total_load_cmp = 748/748`, `mismatch = 0`):**
  - `NO_WAIT` (`ar=0, r=0`): `5,258` cyc, `dc_hit = 62.34%`, `ld_lat_avg = 5.257`, `dc_refill_avg = 10.377`, `sig = 0x4921ea29`.
  - `FIXED_WAIT` (`ar=3, r=6`): `8,019` cyc, `dc_hit = 69.62%`, `ld_lat_avg = 6.663`, `dc_refill_avg = 19.076`, `sig = 0x4921ea29`.
  - `LONG_WAIT` (`ar=10, r=14`): `11,112` cyc, `dc_hit = 68.35%`, `ld_lat_avg = 8.854`, `dc_refill_avg = 26.759`, `sig = 0x4921ea29`.
  - `RANDOM_WAIT` (`$urandom_range`): `8,479` cyc, `dc_hit = 69.30%`, `ld_lat_avg = 9.033`, `dc_refill_avg = 28.235`, `sig = 0x4921ea29`.
- **Multi-Seed Stress & B-Channel Reorder (`results/uvm_p7_multiseed_summary.csv`, `total_load_cmp = 561/561`, `mismatch = 0`):**
  - `Seed 1 (WT_PIPELINED)`: `6,854` cyc, **`b_reorder_cnt = 18`**, `r_interleave_cnt = 52`, `domino_fire = 70`, `sig = 0x4921ea29`.
  - `Seed 2 (WB_STRESS)`: `8,479` cyc, `r_interleave_cnt = 162`, `domino_fire = 122`, `sig = 0x4921ea29`.
  - `Seed 3 (WB_STRESS)`: `8,479` cyc, `r_interleave_cnt = 66`, `domino_fire = 114`, `sig = 0x4921ea29`.
- **Functional Coverage Closure (`results/coverage_merged.txt`, 13 runs `U1..U5`):** **`61 / 61` bins (`100.0%`)** (`SYS 4/4`, `CORE 14/14`, `POLICY 5/5`, `ICACHE 5/5`, `DCACHE 11/11`, `DOMINO 6/6`, `AXI4 8/8`, `CTRL 8/8` — **0 Unhit Bins**).

### 2.6. Ảnh chụp Kết quả Regression Pha U6 — FPGA BRAM Cross-Check (`18/11/2026`)
- **Regression Script:** `C:\KLTN\work\uvm\run_u6_fpga_crosscheck.ps1` → **4/4 PASS** trên `RTL_FLIST = C:/KLTN/work/rtl/integration/integration_fpga_rtl.f` (`0 UVM_ERROR`, `0 UVM_FATAL`, `0 vsim_Errors`, `0 X/Z`).
- **Ma trận Đối chiếu Behavioral SRAM vs FPGA BRAM (`results/fpga_crosscheck_comparison.csv`):**
  - `uvm_full_l1_basic_test`: Behavioral `5,258` cyc vs FPGA `5,258` cyc (`delta = 0`), `ifetch = 1,808`, `loads = 187`, `stores = 129`, `ic_miss = 69`, `dc_miss = 76`, `sig = 0x4921ea29` → **`IDENTICAL (100%)`**.
  - `uvm_soc_sideband_smoke_test`: Behavioral `8,943` cyc vs FPGA `8,943` cyc (`delta = 0`), `ifetch = 3,160`, `loads = 252`, `stores = 162`, `ic_miss = 72`, `dc_miss = 101`, `sig = 0x4921ea29` → **`IDENTICAL (100%)`**.
  - `uvm_p3_writeback_directed_test`: Behavioral `4,594` cyc vs FPGA `4,594` cyc (`delta = 0`), `ifetch = 1,808`, `loads = 187`, `stores = 129`, `ic_miss = 69`, `dc_miss = 56`, `sig = 0x4921ea29` → **`IDENTICAL (100%)`**.
  - `uvm_domino_perf_test`: Behavioral `17,323` cyc vs FPGA `17,323` cyc (`delta = 0`), `ifetch = 8,670`, `loads = 522`, `stores = 113`, `ic_miss = 32`, `dc_miss = 253`, `sig = 0x4921ea29` → **`IDENTICAL (100%)`**.
- **Domino Workloads trên FPGA BRAM (`results/domino_wl_fpga.csv` vs `results/domino_wl_detail.csv`):** Khớp tuyệt đối 100% ở cả 4 workloads (`WL-1`: `2501 -> 2215` cyc, Cov `93.75%`, Speedup `1.13x`; `WL-2`: `2152 -> 2056` cyc, Cov `61.54%`, Speedup `1.05x`; `WL-3`: `3921 -> 3123` cyc, Cov `87.50%`, Acc `93.33%`, Speedup `1.26x`; `WL-4`: `811 -> 811` cyc, Overpred `0.00%`).

---

*Ghi chú mở rộng: Testplan này được thiết kế dạng module mở — có thể bổ sung thêm testcase mới (ví dụ SoC FPGA UART/GPIO MMIO test hoặc Corner Stress seed mới) trực tiếp vào bảng mục 2.2 ở các pha tiếp theo.*
