# BÁO CÁO ĐÁNH GIÁ HIỆU NĂNG DOMINO TEMPORAL PREFETCHER (WL-1 .. WL-4)

> **Tài liệu tham chiếu:** Bakhshalipour et al., *"An Efficient Temporal Data Prefetcher for L1 Caches"*, IEEE Computer Architecture Letters, 2017 (`C:\KLTN\word\bakhshalipour2017.pdf`)  
> **Kế hoạch thực nghiệm:** [`C:\KLTN\outputs\domino_prefetcher.md`](file:///C:/KLTN/outputs/domino_prefetcher.md)  
> **Testbench & Firmware:** [`tb_domino_workloads.sv`](file:///C:/KLTN/work/tb/integration/tb_domino_workloads.sv), [`test_domino_wl.c`](file:///C:/KLTN/work/tb/integration/programs/test_domino_wl.c), [`run_domino_wl.do`](file:///C:/KLTN/work/tb/integration/run_domino_wl.do)  
> **Log mô phỏng thực tế:** [`domino_wl_tb.log`](file:///C:/KLTN/work/tb/integration/domino_wl_tb.log) (QuestaSim 2023.3, `356,765 ns`, `0 Errors`)

---

## 1. Cấu hình Kiến trúc Domino Đã Kiểm chứng (Sau Phần 1)

| Thành phần | Cấu hình Phần cứng | Vai trò theo IEEE CAL 2017 |
| :--- | :--- | :--- |
| **Bảng lịch sử `MHT-1` & `MHT-2`** | `1,024` entries/bảng (`INDEX_WIDTH = 10`, `TAG_WIDTH = 16`) | `MHT-1` lưu tag 16-bit của `PreMiss`; `MHT-2` lưu tag kép `{Tag_Older[7:0], Tag_Newer[7:0]}` của `(Pre2Miss, PreMiss)`; ưu tiên **`MHT-2 > MHT-1`** |
| **Multi-degree `MHT-2`** | `MAX_EXTRA_DEGREE = 3` (tổng **`degree <= 4`**) | Sau dự đoán đầu tiên, tra nối tiếp tối đa `+3` bước trên `MHT-2` để đẩy sớm các dòng tiếp theo trước khi CPU cần |
| **Prefetched-Block Bit Tracker** | **`128 bit`** (`64 sets × 2 ways`) + `pf_tag_q[64][2]` | Đánh dấu `pf_bit = 1` khi Port 1 nạp prefetch; khi CPU Port 0 đọc Hit vào dòng có `pf_bit == 1` lần đầu tiên sẽ kích hoạt Domino và xóa `pf_bit = 0` |
| **Port 1 Prefetch FIFO & Filter** | Hàng đợi `FIFO_DEPTH = 8` entries | Hấp thụ toàn bộ chuỗi burst 4 địa chỉ từ Multi-degree `MHT-2`, lọc bỏ địa chỉ trùng lặp hoặc đã có `pf_bit == 1` |

---

## 2. Bảng Kết quả Đo Đạc Thực Nghiệm (`PF = 0` vs `PF = 1`)

| Mã Workload | Mô tả Kịch bản | Chu kỳ (`PF=0` → `PF=1`) | L1-D Read Miss (`PF=0` → `PF=1`) | Prefetch Đã Phát (`PF_Iss`) | Prefetch Hữu Ích (`Useful`) | Miss Coverage (%) | Prefetch Accuracy (%) | Overprediction (%) | Timeliness (%) | Speedup (`PF0/PF1`) | Golden Signature |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`WL-1`** | Irregular Pointer-Chasing Linked List (`16` nút nhảy bất quy tắc) | `2,502 → 2,216` | **`16 → 1`** | `17` | `15` | **`93.8%`** | **`88.2%`** | `12.5%` | **`100.0%`** | **`1.13x`** (`+12.9%`) | `0xb741ed1a` |
| **`WL-2`** | Divergent Temporal Streams (`A1→B→C1..C4` vs `A2→B→D1..D4`) | `2,153 → 2,057` | **`13 → 5`** | `13` | `8` | **`61.5%`** | **`61.5%`** | `38.5%` | **`100.0%`** | **`1.05x`** (`+4.7%`) | `0xbb0fde83` |
| **`WL-3`** | High-Latency DRAM/AXI Stress (`ar_delay=14, r_lat=10, gap=1`) | `3,922 → 3,124` | **`16 → 2`** | `15` | `14` | **`87.5%`** | **`93.3%`** | **`6.2%`** | **`100.0%`** | **`1.26x`** (`+25.5%`) | `0xa7387bc3` |
| **`WL-4`** | Baseline Mixed Control (Sequential Store/Load + ALU + MMIO) | `812 → 812` | `8 → 8` | `0` | `0` | `0.0%` | `100.0%` | `0.0%` | `100.0%` | **`1.00x`** (`0.0%`) | `0xf00d0204` |

---

## 3. Phân tích Kỹ thuật & Đối chiếu với Bài báo IEEE CAL 2017

1. **Khả năng bắt mẫu bất quy tắc (`WL-1` — Pointer-Chasing):**
   - Với danh sách liên kết 16 nút nhảy qua các set ngẫu nhiên (`4..34`), khi tắt Domino (`PF=0`) CPU bị miss toàn bộ `16/16` nút.
   - Khi bật Domino (`PF=1`), ngay sau miss ở nút gốc `L0`, cơ chế **Multi-degree `MHT-2` (`degree <= 4`)** kết hợp **Prefetched-Bit Trigger (`128-bit`)** tự động nối chuỗi nạp trước toàn bộ `15` nút kế tiếp, giảm miss từ **`16` xuống `1`** (**`93.8%` Coverage**, **`100.0%` Timeliness**).
2. **Chứng minh ưu thế `MHT-2 > MHT-1` trên luồng phân kỳ (`WL-2`):**
   - Hai luồng cùng đi qua nút giao `B` (`0x0001_1240`). Sau khi huấn luyện cả hai luồng, `MHT-1[B]` bị ghi đè bởi luồng sau (`C1`), nhưng `MHT-2` giữ nguyên cả hai cặp khóa băm `(A2, B) -> D1` và `(A1, B) -> C1`.
   - Khi chạy lại luồng `B` rồi luồng `A`, `MHT-2` phân biệt chính xác ngữ cảnh trước `B` và giảm số lần miss từ **`13` xuống `5`** (**`61.5%` Coverage**).
3. **Hiệu quả che giấu độ trễ DRAM/DDR lớn (`WL-3` — High-Latency AXI):**
   - Dưới độ trễ đọc L2/DRAM cao (`ar_delay=14, r_latency=10, beat_gap=1`), Domino đạt **`87.5%` Miss Coverage**, **`93.3%` Accuracy**, chỉ **`6.2%` Overpredictions**, rút ngắn thời gian thực thi từ `3,922` xuống **`3,124` chu kỳ** (tăng tốc **`1.26x` = `+26%`**, tương đồng sát với con số trung bình **87% opportunity / +26% speedup** trong bài báo gốc!).
4. **Tính an toàn trên tải hỗn hợp chuẩn (`WL-4`):**
   - Không phát sinh prefetch rác (`PF_Iss = 0`), không gây ô nhiễm cache và giữ nguyên chu kỳ thực thi (`812` cycles, `1.00x`) cùng toàn bộ chữ ký kiểm tra (`sig` khớp 100% giữa `PF=0` và `PF=1`).
