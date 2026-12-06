# CV32E40P + L1 Cache System Specification v3.0 (ĐẶC TẢ CHUẨN & TRẠNG THÁI ĐÓNG BĂNG)

> **Nền tảng Mục tiêu:** Intel MAX10 10M50DAF484C7G (DE10-Lite FPGA) & QuestaSim 2023.3  
> **Hệ thống mục tiêu:** CV32E40P (RV32IMC) + L1 ICache `8 KB` + L1 HPDcache `8 KB` + Domino Temporal Prefetcher + L2 64-bit AXI4 Arbiter (`cv32e40p_with_cache`)  
> **Trạng thái hiện tại (`20/11/2026`):** **ĐÃ ĐÓNG BĂNG RTL (`16/11/2026`) & NGHIỆM THU 100% PASS** toàn bộ Unit Tests (`IC-001..013`, `DC-001..008`), Integration (`INT-001..006`), Pre-UVM Smoke (`SMK-002..008`), Domino Benchmarks (`WL-1..WL-4`) và Full UVM (`U1..U6` — **`61/61 = 100.0%` Functional Coverage** & **`100%` FPGA BRAM Cross-Check**).  
> **Phiên bản Document:** `v3.0` — Đồng bộ 100% giữa Đặc tả, RTL đóng băng (`C:\KLTN\work\rtl\`) và Kết quả Xác thực đến `20/11/2026`.

---

## MỤC LỤC

1. **PHẦN 1: SPECIFICATION CỦA CV32E40P CPU CORE**
2. **PHẦN 2: SPECIFICATION CỦA L1 INSTRUCTION CACHE (ICache)**
3. **PHẦN 3: SPECIFICATION CỦA L1 DATA CACHE (HPDcache) & DOMINO PREFETCHER**
4. **PHẦN 4: KIẾN TRÚC TÍCH HỢP (`cv32e40p_with_cache`), XÁC THỰC UVM & SẴN SÀNG FPGA**

---

# PHẦN 1: SPECIFICATION CỦA CV32E40P CPU CORE

## 1.1 Tổng Quan Core

| Tham số | Giá trị Thực Tế (RTL Đóng Băng) | Ghi chú |
| :--- | :--- | :--- |
| **ISA** | **RV32IMC + Zicsr** (`FPU=0`) | FPU tắt trong cấu hình tích hợp SoC |
| **PULP Extensions** | `COREV_PULP=0`, `COREV_CLUSTER=0`, `NUM_MHPMCOUNTERS=1` | Dùng Register File Flip-Flop (`cv32e40p_register_file_ff.sv`) cho FPGA |
| **Độ sâu Pipeline** | 4 giai đoạn (`IF -> ID -> EX -> WB`) | In-order execution |
| **Cấu hình Core** | Single-core | Direct physical addressing (không MMU) |
| **Mục tiêu Clock** | 80–100 MHz | Tham chiếu simulation `100 MHz` (`10 ns`) / target FPGA `80 MHz` |

## 1.2 Giao Diện CPU OBI Thực Tế (`IF` & `LSU`)

### Kênh Instruction Fetch (`IF -> ICache`, 32-bit Native OBI)
- **Tín hiệu:** `instr_req_o`, `instr_addr_o[31:0]` (word-aligned `[31:2]`), `instr_gnt_i`, `instr_rvalid_i`, `instr_rdata_i[31:0]`.
- **Hợp đồng giao thức:** CPU giữ request ổn định đến cạnh rising `clk_i` có `instr_req_o && instr_gnt_i`. CPU không có `rready`; mỗi grant nhận đúng 1 pulse `instr_rvalid_i` theo đúng thứ tự (`prefetch_buffer` nội bộ CPU có `DEPTH=2`).
- **Xử lý lỗi lệnh:** ICache hỗ trợ trả lỗi AXI (`mem_err_i`) qua `ic_instr_err_o` ở top `cv32e40p_with_cache`.

### Kênh Data Load/Store (`LSU -> obi_to_hpdcache_adapter`, 32-bit Native OBI)
- **Tín hiệu:** `data_req_o`, `data_addr_o[31:0]`, `data_we_o`, `data_be_o[3:0]`, `data_wdata_o[31:0]`, `data_gnt_i`, `data_rvalid_i`, `data_rdata_i[31:0]`.
- **Đặc điểm LSU:**
  - Hỗ trợ **Misaligned Access 2-pass**: tự tách truy cập vượt biên word (`LW/SW/LH/SH`) thành 2 giao dịch OBI liên tiếp với `data_be_o[3:0]` tương ứng; tái ghép và sign/zero-extend thực hiện bên trong LSU.
  - Giao dịch tối đa 2 outstanding trên bus data, bắt buộc nhận response `data_rvalid_i` theo đúng thứ tự **in-order** cho **cả Load lẫn Store** (`need_rsp = 1'b1`).
  - **Truyền lỗi dữ liệu:** Do `cv32e40p_core.sv` nối cứng `data_err_i = 1'b0`, lỗi `SLVERR`/`DECERR` trên kênh dữ liệu AXI được `cv32e40p_with_cache` xuất trực tiếp ra cổng **`dc_data_err_o`**.

---

# PHẦN 2: SPECIFICATION CỦA L1 INSTRUCTION CACHE (ICache)

## 2.1 Tổng Quan Kiến Trúc (`C:\KLTN\work\rtl\icache\`)

| Tham số | Giá trị Thực Tế (Đóng Băng) | Ghi chú |
| :--- | :--- | :--- |
| **Loại Cache** | L1 Instruction Cache (Read-only) | Giao tiếp trực tiếp 32-bit Native OBI với CPU |
| **Dung lượng / Hình học** | **8 KB**, **2-way set-associative**, **64 sets**, **64 Bytes/line** (`128 lines`) | `16` words 32-bit/line = `8` words 64-bit/line |
| **Giải mã Địa chỉ** | `TAG [31:12]` (20b), `INDEX [11:6]` (6b), `OFFSET [5:0]` (6b) | Đồng nhất hình học với DCache |
| **Chính sách Thay thế** | **PLRU (Pseudo-LRU)** 1 bit/set | Invalid-first allocation, cập nhật mọi hit/install |
| **Mảng nhớ (SRAM/BRAM)** | `3_icache_data_array.sv` & `4_icache_tag_array.sv` | Đọc đồng bộ chuẩn FPGA Block RAM; hỗ trợ `flush_all_i` an toàn |
| **Refill & Sideband** | Bus 64-bit (`8 beats/line`, `ARLEN=7`, `AXI ID=5'b1_0000`), **`ic_flush_req_i` / `ic_flush_ack_o`**, `ic_instr_err_o` | Flush an toàn cả khi **idle** lẫn **mid-refill** (chờ nạp xong line đang dở rồi mới xóa tag) |

## 2.2 Timing & Trạng Thái Xác Minh L1 ICache (`20/11/2026` — 100% PASS)

- **Timing đo thực tế:** Warm Hit = **2 cycles**, Cold Miss (continuous 0-wait refill) = **12 cycles**; chịu được `ACK wait` và `beat gap` bất kỳ; atomicity install sau đủ 8 beats; hủy line dở sạch khi reset.
- **Tổ chức Project & Script Kiểm thử:** Đã đóng gói hoàn chỉnh tại `C:\KLTN\work\tb\icache\` gồm Project QuestaSim [`icache_integration.mpf`](file:///C:/KLTN/work/tb/icache/icache_integration.mpf), filelist [`icache_rtl.f`](file:///C:/KLTN/work/tb/icache/icache_rtl.f), và script hồi quy [`run_all_icache.do`](file:///C:/KLTN/work/tb/icache/run_all_icache.do).
- **Kết quả Thực chạy Mới nhất (`20/11/2026 00:29`, `13/13 PASS`, `0 Errors`):**
  - `IC-001 .. IC-011`: PASS toàn bộ kiểm tra cơ bản, ACK delay (`1,3,8` → `13,15,20` cyc), refill gaps (`20` cyc), busy backpressure, payload retention, accounting (`12` req/rsp, `8` hit/`4` miss), first-beat same-edge, final-beat atomic install (`13/16/20` cyc), 5 data patterns (`80/80` words), 2-way PLRU 2 hướng (`14` req/rsp), và reset mid-refill recovery.
  - **`IC-012` (CPU + ICache):** PASS `2` subrun (`sig=0x37`, `102` req/rsp, `98` hits = **`96.08%`**, `4` misses/`32` beats, `182/192` cycles).
  - **`IC-013` (Full 8 KB Capacity & All-Set PLRU):** PASS (`3,072` req/rsp, `2,432` hits, `640` misses, `5,120` beats, `128` cache lines, `2,048` words, `128` victims/subruns; CSV `ic013_capacity_coverage.csv` & `ic013_plru_coverage.csv`).
  - **Tích hợp SoC & UVM:** Flush an toàn, lỗi `ic_instr_err_o`, và UVM `ICACHE` (`5/5 bins = 100%`) đã PASS trong `SMK-004/005`, `U4-01`, `U6-01`.

---

# PHẦN 3: SPECIFICATION CỦA L1 DATA CACHE (HPDcache) & DOMINO PREFETCHER

## 3.1 Cấu Hình Thực Tế HPDcache (`CV32E40P_HPDCACHE_USER_CFG`)
Tệp nguồn: [`C:\KLTN\work\rtl\integration\cv32e40p_cache_pkg.sv`](file:///C:/KLTN/work/rtl/integration/cv32e40p_cache_pkg.sv)

| Tham số Cấu hình | Giá trị Đóng Băng | Vai trò & Ý nghĩa |
| :--- | :--- | :--- |
| **Dung lượng & Hình học** | **8 KB**, `ways=2`, `sets=64`, `clWords=8`, `wordWidth=64` (64B line) | Phân rã địa chỉ `[31:12]` Tag (20b), `[11:6]` Index (6b), `[5:0]` Offset (6b) |
| **Số cổng Requester** | `nRequesters = 2` (`Port 0`: CPU LSU, `Port 1`: Domino Prefetch) | Yêu cầu Demand từ CPU luôn ưu tiên cao hơn Prefetch |
| **MSHR & Hàng đợi** | `mshrSets=2 × mshrWays=2` (**`4` MSHR slots**), `cbufEntries=4`, **`refillFifoDepth=8`**, `rtabEntries=4` | `refillFifoDepth=8` triệt tiêu deadlock khi refill burst 8 beats liên tiếp |
| **Write Buffer & Flush** | `wbufDirEntries=4`, `wbufDataEntries=4`, `wbufWords=1`, `flushEntries=2`, `flushFifoDepth=4`, `cfg_wbuf_threshold_i=8'd4` | Hỗ trợ ghép/xả ghi `WBUF`; xả tường minh qua `dc_wbuf_flush_i / dc_wbuf_empty_o` |
| **Chính sách Ghi & Thay thế** | **`wtEn=1`, `wbEn=1`** (chuyển mạch động qua **`cfg_default_wb_i`**), `lowLatency=1`, **Victim PLRU**, `eccEn=0` | Hỗ trợ cả Write-Back (mặc định, dirty eviction 8-beat), Write-Through (single-beat + WBUF) và Uncacheable MMIO |
| **Khởi tạo SRAM sau Reset** | `dir_init` tự động ~64 chu kỳ sau `rst_ni=1` | Xóa sạch valid/tag thư mục; bản FPGA macro (`macros/fpga/`) loại bỏ async reset loop trên mảng dữ liệu |

## 3.2 Trạng Thái Xác Minh HPDcache Độc Lập (`DC-001 .. DC-008` — 8/8 PASS)
Tổ chức tại [`C:\KLTN\work\tb\dcache\`](file:///C:/KLTN/work/tb/dcache) (`dcache_integration.mpf`, `dcache_rtl.f`, `run_dc_001.do .. run_dc_008.do`):
- **`DC-001 .. DC-008` PASS 100% (`0 Errors`)**: Read Burst (`1,565 ns`), Word Offset Sweep (`87.5%` intra-line hit), Store Byte-Enables `1B/2B/4B/8B/Mixed/Cold WA` (`39/39`), RAW Hazard 5 kịch bản (`7/7`), Dirty WB Eviction (`3` WB `24 beats`), Clean Eviction Contrast (`7` clean = `0` writes, `0` X/Z), PLRU Policy (`23/23` checks), và Full 8 KB Capacity (`480/480` req, `256/256 dir_sram` checks).

## 3.3 Domino Temporal Prefetcher (`IEEE CAL 2017` — Đã Nâng Cấp & Đóng Băng)
Tệp nguồn: [`domino_pkg.sv`](file:///C:/KLTN/work/rtl/dcache/domino_pkg.sv), [`domino_prefetcher_top.sv`](file:///C:/KLTN/work/rtl/dcache/domino_prefetcher_top.sv), [`domino_mht_ram.sv`](file:///C:/KLTN/work/rtl/dcache/domino_mht_ram.sv), [`domino_hpdcache_bridge.sv`](file:///C:/KLTN/work/rtl/integration/domino_hpdcache_bridge.sv)

| Thành phần | Cấu hình Đóng Băng | Chức năng |
| :--- | :--- | :--- |
| **`MHT-1` & `MHT-2`** | `INDEX_WIDTH = 10` (`1,024` entries/bảng), **`TAG_WIDTH = 16`** | `MHT-1` lưu tag 16-bit XOR của `PreMiss`; `MHT-2` lưu tag kép `{Tag_Older[7:0], Tag_Newer[7:0]}` phân biệt luồng phân kỳ (`MHT-2 > MHT-1`). |
| **Multi-degree `MHT-2`** | `MAX_EXTRA_DEGREE = 3` (tổng **`degree <= 4`**) | Tự động tra nối tiếp tối đa +3 bước trên `MHT-2` khi rảnh trigger, che giấu độ trễ DRAM/AXI lớn. |
| **Prefetched-Block Bit Tracker** | **`128 bit`** (`pf_bit_q[64][2]` + `pf_tag_q[64][2]`) | Kích hoạt Domino cả khi Read Miss lẫn khi **CPU Port 0 đọc Hit lần đầu** vào dòng do Prefetcher nạp về (`hit_read_valid_o`). |
| **Port 1 FIFO & Lọc địa chỉ** | `FIFO_DEPTH = 8` + kiểm tra dải `[cfg_prefetch_base_i .. cfg_prefetch_limit_i]` (`0x0000_0400 .. 0x0001_FFC0`) | Hấp thụ burst `degree <= 4` không stall CPU; lọc địa chỉ trùng hoặc đã resident (`pf_bit==1`); chặn ngoài vùng nhớ hợp lệ. |

---

# PHẦN 4: KIẾN TRÚC TÍCH HỢP (`cv32e40p_with_cache`), XÁC THỰC UVM & SẴN SÀNG FPGA

## 4.1 Kiến Trúc Tích Hợp Thực Tế (`C:\KLTN\work\rtl\integration\`)
Thay thế hoàn toàn các adapter cũ bị lỗi (đã lưu trữ trong `rtl/archive/`) bằng **Kiến trúc Bus Hybrid (OBI 32-bit Front-side + AXI4 Full 64-bit Back-side)**:

1. **`obi_to_hpdcache_adapter.sv` (Adapter LSU -> HPDcache Port 0):**
   - **2-Slot Reorder Buffer (`DEPTH=2`):** Giữ ngữ cảnh `addr[2]` (chia nửa Low/High của word 64-bit) và bảo toàn **100% thứ tự in-order OBI** dù HPDcache xử lý *hit sau miss trước*.
   - **Stage-0 Combinational Bypass:** Đẩy thẳng request từ OBI lên HPDcache trong chu kỳ hiện tại khi hàng đợi trống, giúp **giảm 29.74% chu kỳ thực thi** (`PASS0_FAST`: `6,944 -> 4,879` cyc), đồng thời xuất `obi_gnt_o = rst_ni && !(&slot_valid_q)` dạng thanh ghi để triệt tiêu combinational loop với `hpdcache_ctrl_pe`.
   - Giải mã Uncacheable MMIO theo `UNCACHED_BASE_ADDR = 32'h1000_0000` (`MASK = 32'hF000_0000`) hoặc tín hiệu ngoài `ext_uncacheable_i`.
2. **`l2_axi_arbiter.sv` (Phân xử 2 L1 Masters -> 1 Cổng 64-bit AXI4 Full, `ID_WIDTH=5`):**
   - **ICache ID:** `5'b1_0000` (`ARPROT=3'b100`, Read-Only burst 8-beat `LEN=7`).
   - **DCache ID:** `{1'b0, mem_req_id[3:0]}` (`ARPROT=3'b000`, `LEN=7` cho refill/WB và `LEN=0` cho uncached/WT).
   - Bit `axi_rid_i[4]` tự động tách luồng dữ liệu Read hỗ trợ xen kẽ beat (`R` beat interleaving).
3. **`cv32e40p_with_cache.sv` (Top-level SoC):**
   - Mở đầy đủ Sidebands: `ic_flush_req/ack`, `dc_wbuf_flush/empty`, `cfg_prefetch_en/base/limit`, `cfg_default_wb_i`, `ext_uncacheable_i`, `ic_instr_err_o`, `dc_data_err_o`, `irq_i[31:0]`, `debug_req_i`, `fetch_enable_i`, và 7 ngõ telemetry `evt_*_o`.

## 4.2 Tổng Hợp Kết Quả Xác Thực Toàn Hệ Thống (`20/11/2026`)

| Giai đoạn Xác thực | Phạm vi & Kịch bản | Kết quả Thực Tế (`0 Errors`) | Tài liệu / Script Bằng chứng |
| :--- | :--- | :--- | :--- |
| **1. ICache Unit (`IC-001..013`)** | Smoke, ACK/Gap stalls, Data patterns, PLRU 64 sets, Reset, CPU+I$ | **13/13 PASS** (`IC-012` `sig=0x37`, `96.08%` hit; `IC-013` `3,072` req, `128` lines) | [`tb/icache/run_all_icache.do`](file:///C:/KLTN/work/tb/icache/run_all_icache.do) |
| **2. DCache Unit (`DC-001..008`)** | Read Burst, Offsets, Byte-Enables, RAW, Dirty/Clean Evict, PLRU, Full 8 KB | **8/8 PASS** (`DC-008`: `480/480` req, `256/256 dir_sram` checks) | [`tb/dcache/run_dc_001.do..008`](file:///C:/KLTN/work/tb/dcache) |
| **3. Integration (`INT-001..006`)** | Firmware C `test_int_suite.c`, Bypass Speedup, Mid-AXI Reset, AXI Stress | **`PASS0_FAST=4,879` cyc (-29.74%)**, `PASS1_STRESS=9,321` cyc (-18.22%), `sig=0x4921ea29` | [`tb/integration/run_integration_tb.do`](file:///C:/KLTN/work/tb/integration/run_integration_tb.do) |
| **4. Pre-UVM Smoke (`SMK-002..008`)** | MMIO, Asymmetric AXI, `SLVERR/DECERR`, Flush Idle/Busy, WBUF, IRQ/WFI, Debug, Domino | **100% PASS**, **22 SVA Assertions + 18 Cover Properties = 0 lỗi** | [`tb/integration/run_smoke_tb.do`](file:///C:/KLTN/work/tb/integration/run_smoke_tb.do) |
| **5. Domino Workloads (`WL-1..WL-4`)** | Dual-Pass `PF=0` vs `PF=1` trên `test_domino_wl.c` (Behav & FPGA) | `WL-1`: Cov **`93.75%`** (`1.13x`); `WL-2`: **`61.54%`** (`1.05x`); `WL-3`: Cov **`87.50%`**, Acc **`93.33%`**, **`1.26x`**; `WL-4`: `1.00x` | [`DOMINO_WORKLOAD_RESULTS.md`](file:///C:/KLTN/outputs/DOMINO_WORKLOAD_RESULTS.md) |
| **6. Full UVM (`U1 .. U6`)** | Active `ctrl_agent`, 9 Monitors, Shadow SB, Perf Collector, 4-Latency Sweep, 3-Seed `B`-reorder, FPGA BRAM | **14/14 Testplan PASS**, **`61/61 = 100.0%` Functional Coverage**, **`delta_cycles=0` FPGA BRAM Parity** | [`work/uvm/specs_uvm.md`](file:///C:/KLTN/work/uvm/specs_uvm.md) |

## 4.3 Sẵn Sàng Phần Cứng FPGA (Phạm Vi Chuẩn Bị & Phần Mở Rộng)
- **Đã chuẩn bị hoàn chỉnh ở mức RTL & UVM:**
  - Filelist tổng hợp riêng [`integration_fpga_rtl.f`](file:///C:/KLTN/work/rtl/integration/integration_fpga_rtl.f) (loại bỏ async reset array loops; dùng FPGA Block-RAM macros `rtl/dcache/common/macros/fpga/` + synchronous BRAM arrays cho ICache).
  - Bộ điều khiển bộ nhớ tổng hợp được [`axi4_bram_l2_slave.sv`](file:///C:/KLTN/work/rtl/integration/axi4_bram_l2_slave.sv) xác minh boot SoC `5,374` chu kỳ (`sig=0x4921ea29`).
  - **Pha U6 (`U6-01`):** Đối chiếu chéo 4 bộ test UVM đại diện giữa `integration_rtl.f` và `integration_fpga_rtl.f` cho kết quả **100% trùng khớp từng chu kỳ (`delta_cycles = 0`, `0 X/Z`)**.
- **Phần mở rộng sau khi hoàn thiện bản thảo Word (~60 trang):** Tổng hợp P&R trên Quartus Prime cho **Intel MAX10 DE10-Lite (`10M50DAF484C7G`)**, đo tài nguyên LUT/LE/M9K, Fmax thực tế và chạy kiểm chứng trên bo mạch FPGA thật.

---
**Phiên bản:** `v3.0` | **Cập nhật lần cuối:** `20/11/2026` | **Nguồn sự thật:** `C:\KLTN\work\rtl\`, `C:\KLTN\work\tb\`, `C:\KLTN\work\uvm\`.
