# Kế hoạch Tinh chỉnh & Đo Hiệu năng Domino Prefetcher (Theo Bài báo IEEE CAL 2017)

> **Tài liệu tham chiếu:** *An Efficient Temporal Data Prefetcher for L1 Caches* (Bakhshalipour et al., IEEE CAL 2017)  
> **Phạm vi RTL:** `C:\KLTN\work\rtl\dcache\domino_*.sv`, `C:\KLTN\work\rtl\integration\domino_hpdcache_bridge.sv`, `cv32e40p_with_cache.sv`

---

## 1. Đối chiếu RTL Hiện tại với Bài báo Gốc (Các điểm cần tinh chỉnh)

| Hạng mục | Thiết kế trong Bài báo (IEEE CAL 2017) | RTL Hiện tại (`domino_prefetcher_top.sv` + `bridge`) | Hành động Tinh chỉnh Đề xuất |
| :--- | :--- | :--- | :--- |
| **1. Cấu trúc MHT1 & MHT2** | MHT1 (1 miss trước) + MHT2 (XOR hash 2 miss trước), ưu tiên `MHT2 > MHT1`. | Đã có `MHT1`, `MHT2` (1,024 entries/bảng), `domino_xor_hash`, ưu tiên `MHT2 > MHT1`. | **Giữ nguyên**; kiểm tra lại bit tag lưu trong `domino_mht_ram` để giảm aliasing. |
| **2. Triggering Events** | Trigger khi **L1-D Read Miss** **VÀ** khi **CPU hit vào block đã được prefetch** (dùng 1 bit `prefetched` cho mỗi cacheline để nối tiếp chuỗi). | Mới chỉ trigger trên `evt_cache_read_miss_i` (Demand Read Miss). | *(Tùy chọn nâng cấp)* Thêm bảng 1-bit `prefetched_bit` (64 sets × 2 ways = 128 bit) theo dõi line do Port 1 nạp về; khi CPU hit vào line này thì kích hoạt trigger + xóa bit. |
| **3. Prefetching Degree** | Dùng **MHT-2** bắn nối tiếp tối đa **+3 extra prefetches** (degree ≤ 4) để tăng **Timeliness** (tránh late prefetch). | Hiện bắn **1 prefetch / trigger** (`PF_IDLE → PF_REQ → PF_STAGE1_HOLD`). | *(Nên cân nhắc)* Thêm bộ đếm `degree_cnt` (1..3) trong `domino_prefetcher_top` / `bridge` để tra tiếp `MHT2` với địa chỉ vừa dự đoán, giúp nạp kịp trước khi CPU cần. |
| **4. Replay vs Record** | Ưu tiên **Replay** (critical path) trước **Record**. | Đọc & ghi cùng chu kỳ trên `domino_mht_ram` (có bypass). | **Giữ nguyên**; đảm bảo không ghi đè mất entry trước khi lookup xong. |
| **5. Lọc biên & MMIO** | Không yêu cầu (mô phỏng server). | Đã có `prefetch_base_i .. prefetch_limit_i` (`0x400..0x1FFC0`) và `!miss_uncacheable_i`. | **Giữ nguyên** (rất cần thiết cho SoC thật & FPGA). |

---

## 2. Kế hoạch Xây dựng Workload Đo Hiệu năng

Để thể hiện đúng sức mạnh của **Temporal Prefetcher** (thay vì spatial/sequential đơn thuần), cần chạy đối chứng trên **2 chế độ** (`cfg_prefetch_en_i = 0` vs `cfg_prefetch_en_i = 1`) với 4 nhóm workload C/ASM:

1. **WL-1 — Irregular / Pointer-Chasing (Linked-List / Graph):**
   - Duyệt danh sách liên kết hoặc mảng gián tiếp `A[idx[i]]` có bước nhảy ngẫu nhiên qua lại giữa các cacheline (Pass 1 học lịch sử → Pass 2, Pass 3 đo mức giảm miss).
2. **WL-2 — Divergent Temporal Streams (Chứng minh MHT2 > MHT1):**
   - Tạo 2 luồng phân kỳ dùng chung nút giữa `B`: Luồng 1 `A → B → C`, Luồng 2 `X → B → D`. Xác minh MHT2 đoán đúng `C` và `D` thay vì đoán nhầm như MHT1.
3. **WL-3 — High-Latency AXI Stress (`PASS1_STRESS`):**
   - Chạy với độ trễ L2 lớn (ví dụ `ar_delay = 10..40` cycles, giống truy cập DRAM/DDR trên FPGA) để làm nổi bật lợi ích giảm stall của Domino.
4. **WL-4 — Baseline Control (`INT-001..005` & `SMK-008`):**
   - Đảm bảo không làm chậm hoặc tăng nhiễu ở các bài test chuẩn.

---

## 3. Bộ Chỉ số Đo đạc (Evaluation Metrics)

Thu thập trực tiếp từ telemetry (`evt_dc_read_miss_o`, `evt_domino_fire_o`, `evt_dc_prefetch_req_o`) và AXI4/Core counters:

1. **Miss Coverage (%):**
   $$\text{Coverage} = \frac{\text{Miss}_{\text{no\_pf}} - \text{Miss}_{\text{domino}}}{\text{Miss}_{\text{no\_pf}}} \times 100\%$$
2. **Overpredictions / Bandwidth Overhead (%):**
   - Số lần prefetch **không được CPU sử dụng** trước khi bị evict, chuẩn hóa theo $\text{Miss}_{\text{no\_pf}}$ (giống Fig. 5 trong bài báo).
3. **Prefetch Accuracy (%):**
   $$\text{Accuracy} = \frac{\text{Useful Prefetches}}{\text{Total Prefetches Issued}} \times 100\%$$
4. **Timeliness (Kịp thời):**
   - Tỷ lệ **Timely Prefetch** (line đã vào cache trước khi CPU Load) vs **Late Prefetch** (CPU Load đụng đúng lúc MSHR đang nạp).
5. **Normalized Performance (Speedup & AMAT):**
   $$\text{Speedup} = \frac{\text{Cycles}_{\text{no\_pf}}}{\text{Cycles}_{\text{domino}}}$$

---

## 4. Quy trình Chốt & Đóng băng RTL Lần cuối

1. **Bước 1:** Tinh chỉnh `domino_prefetcher_top.sv` / `domino_hpdcache_bridge.sv` (nếu bổ sung *prefetched-bit trigger* hoặc *multi-degree MHT2*).
2. **Bước 2:** Chạy đo đạc 4 workload trên `tb_cv32e40p_with_cache` (so sánh `PF=0` vs `PF=1`), xuất bảng số liệu & lưu log vào `C:\KLTN\outputs\`.
3. **Bước 3:** Chạy lại toàn bộ regression (`DC-001..008`, `INT-001..006`, `SMK-002..008`) trên cả `integration_rtl.f` và `integration_fpga_rtl.f` → xác nhận **0 Errors**, giữ nguyên `GOLDEN_SIG = 0x4921EA29`.
4. **Bước 4:** Cập nhật `KLTN_UVM_HANDOFF_MEMORY.md` (nếu có thay đổi số liệu), backup sang `D:\BACKUP\`, và **chính thức đóng băng RTL** để chuyển sang triển khai UVM tại `C:\KLTN\work\uvm\`.
