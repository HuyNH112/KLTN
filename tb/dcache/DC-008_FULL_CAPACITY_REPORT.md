# Báo Cáo Kỹ Thuật Nghiệm Thu Testcase DC-008: Full Capacity 8 KB Stress Test

- **Dự án**: Nghiên cứu thiết kế và đánh giá tích hợp bộ nhớ Cache L1 cho RISC-V CV32E40P
- **Hạng mục**: Milestone M2 (Task DC-008 — Bài kiểm thử khóa sổ 100% Milestone M2)
- **Tên testcase**: `DC-008` (Full Capacity 8 KB Stress & Rollover Verification)
- **Thời gian hoàn thành**: 11/11/2026 18:35
- **Trạng thái**: **HOÀN THÀNH VÀ NGHIỆM THU (100% PASS - Questa 2023.3)**
- **Nhãn cam kết**: `Verified`

---

## 1. Mục Tiêu & Tiêu Chí Nghiệm Thu Của DC-008

`DC-008` là bài kiểm thử chịu tải toàn dung lượng (**Full Capacity 8 KB Stress**) xác minh hệ thống **HPDcache 8 KB Native** (`64 sets × 2 ways × 64 bytes/line = 8,192 bytes`, Write-Back, 2-Way PLRU) có khả năng cấp phát, lưu trú đồng thời, đọc/ghi không xuyên nhiễu trên toàn bộ **128 dòng nhớ (`1,024` words 64-bit)** và xử lý tràn dung lượng (`> 8 KB` rollover) chính xác tuyệt đối.

Bài kiểm thử kết hợp kiểm tra giao thức CPU/Memory (Black-box) với thanh tra trực tiếp (White-box Inspection) toàn bộ 128 mục trong mảng **Directory SRAM** (`gen_dir_sram[0..1]`) và 64 thanh ghi trạng thái **PLRU** (`plru_q[0..63]`):

| Mã Yêu Cầu | Mục Tiêu Kiểm Thử | Kịch Bản Kích Thích | Tiêu Chí Đạt (Pass Criteria) | Trạng Thái |
| :--- | :--- | :--- | :--- | :---: |
| **REQ-01** | Full 8 KB Cold Population (`64 Sets × 2 Ways = 128 Lines`) | • Quét tuần tự `Set 0` → `Set 63`:<br>  1. Nạp **Way 0** (`Tag = 20'h80000`, `0x8000_0000 .. 0x8000_0FC0`, 4 KB).<br>  2. Nạp **Way 1** (`Tag = 20'h80001`, `0x8000_1000 .. 0x8000_1FC0`, 4 KB). | • Phát sinh đúng **128 Read Refills** (`1,024 beats`), **0 memory writes**.<br>• Bộ đếm `resident_valid_lines` tăng bậc thang từ `0 → 64 → 128`.<br>• Kiểm tra White-box 128 mục Directory SRAM: `valid = 1`, `dirty = 0`, `tag` khớp 100%, `plru_q[0..63] = 2'b10`. | **Verified** |
| **REQ-02** | Full 8 KB Residency & Zero-Miss Read Sweep (`128 Warm Hits`) | • Đọc lại toàn bộ **128 dòng nhớ đang cư trú** tại các word offset biến thiên (`0..7`). | • **100% Cache Hit Rate (`128/128 Hits`)**: `mm_rd_reqs` giữ nguyên ở `128` (`0` refill mới).<br>• Toàn bộ 128 words 64-bit khớp 100% với Shadow Model. | **Verified** |
| **REQ-03** | Full-Capacity Checkerboard Store Modification (`64 Dirty Lines`) | • Thực hiện **64 lệnh Store Hit** theo mẫu bàn cờ (Checkerboard) trên 64 Sets:<br>  - Set chẵn (`0, 2, ..., 62`): Ghi vào **Way 0**.<br>  - Set lẻ (`1, 3, ..., 63`): Ghi vào **Way 1**. | • Cả 64 lệnh Store đều đạt **Cache Hit** (`mm_rd_reqs = 128`, `mm_wr_reqs = 0` do Write-Back).<br>• Kiểm tra White-box 128 mục Directory SRAM: đúng **64 dòng mang `dirty = 1`** và **64 dòng giữ `dirty = 0`** theo đúng mẫu bàn cờ. | **Verified** |
| **REQ-04** | Full 128-Line Dirty/Clean Coexistence Readback | • Đọc lại toàn bộ **128 dòng nhớ** (`64 dòng Dirty` + `64 dòng Clean`).<br>• Ở mỗi Set, đọc dòng Dirty trước rồi đọc dòng Clean sau để đưa dòng Clean lên MRU và dòng Dirty về LRU. | • Cả **128 lượt đọc** đều đạt **Cache Hit** (`0` refills, `0` writes).<br>• 64 dòng Dirty trả về đúng dữ liệu mới vừa ghi; 64 dòng Clean trả về đúng dữ liệu gốc của bộ nhớ. | **Verified** |
| **REQ-05** | Capacity Overflow (`> 8 KB` Rollover) & End-to-End Write-Back | • Nạp 16 dòng mới thuộc trang 4 KB thứ ba (`Tag = 20'h80002`, `Set 0..15`), vượt ngưỡng 8 KB.<br>• Sau đó đọc lại cả 16 dòng Dirty vừa bị trục xuất từ RAM. | • Trục xuất chính xác **16 dòng Dirty LRU**, kích hoạt đúng **16 Write-Back bursts (`128 beats`)** xuống RAM (`resident_dirty_lines` giảm từ `64` xuống `48`).<br>• Khi nạp lại 16 dòng từ RAM, dữ liệu đọc ra khớp 100% với giá trị đã sửa đổi ở `REQ-03`. | **Verified** |

---

## 2. Thông Số Kỹ Thuật Đo Lường Mô Phỏng

| Thông số đo lường | Giá trị thực tế | Giá trị kỳ vọng | Đánh giá |
| :--- | :---: | :---: | :---: |
| Tổng thời gian mô phỏng | **57,785 ns** (`57.785 us`) | < 300 $\mu$s | **ĐẠT** |
| Số chu kỳ xung nhịp mô phỏng | **5,778.5 cycles** | — | **ĐẠT** |
| Dung lượng Cache cư trú đồng thời tối đa | **128 lines = 1,024 words = 8,192 B (100%)** | 128 lines (8 KB) | **ĐẠT** |
| Tổng số transaction CPU (Port 0) | **480** (64 Stores + 416 Loads) | 480 | **ĐẠT** |
| Tổng số response CPU nhận được | **480** | 480 | **ĐẠT** |
| Số lần đối chiếu Shadow Model (Load Checks) | **416** | 416 | **ĐẠT** |
| Số phép kiểm tra trực tiếp Directory SRAM (`dir_sram_chk_cnt`) | **256 / 256 PASS** | 256 | **ĐẠT** |
| Số lỗi Scoreboard (`sb_err_cnt`) | **0** | 0 | **ĐẠT** |
| Số mẫu tín hiệu Waveform bị Unknown (`wave_x_cnt`) | **0** | 0 | **ĐẠT** |
| Tổng số yêu cầu nạp bộ nhớ ngoài (`mem_rd_reqs`) | **160 requests** (`1,280 beats` refill) | 160 (`1,280 beats`) | **ĐẠT** |
| Tổng số yêu cầu ghi trục xuất bẩn (`mem_wr_reqs`) | **16 requests** (`128 beats` write-back) | 16 (`128 beats`) | **ĐẠT** |
| Trạng thái kết thúc kiểm thử | **PASS (0 Errors)** | PASS | **ĐẠT** |

---

## 3. Bằng Chứng Mô Phỏng Trên QuestaSim 2023.3

```text
# =======================================================
# [FINAL] Scoreboard Verification for DC-008
# =======================================================
# [DC-008] req=480 rsp=480 load_checked=416 errors=0
# [CHECK PASS @ 57785000 ns] Scoreboard reported 0 errors (got 0)
# [CHECK PASS @ 57785000 ns] All requests completed: req=480, rsp=480
# [CHECK PASS @ 57785000 ns] Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got 0)
# 
# =======================================================
#    DC-008 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Scenario 1 (Full 8 KB Cold Population - 128 Lines): PASS
#  - Scenario 2 (Full 8 KB Zero-Miss Read Sweep)       : PASS (128/128 Hits)
#  - Scenario 3 (64-Set Checkerboard Store Hit)        : PASS (64 Dirty, 64 Clean)
#  - Scenario 4 (128-Line Dirty/Clean Coexistence)     : PASS (128/128 Hits)
#  - Scenario 5 (>8 KB Overflow & 16x Write-Back)      : PASS (16 WB bursts, 16 Reloads)
#  - Total CPU Transactions Completed                  : req=480, rsp=480
#  - Total Load Verifications Checked                  : 416
#  - Total Direct Directory SRAM Entry Checks          : 256
#  - Total Cacheline Refills Issued                    : 160 (Beats: 1280)
#  - Total Dirty Write-Back Evictions Issued           : 16 (Beats: 128)
#  - Overall Scoreboard Errors                         : 0
# =======================================================
# >>> ALL DC-008 CHECKS PASSED SUCCESSFULLY! <<<
# Time: 57785 ns  Iteration: 1  Instance: /tb_dc_008_full_capacity
```
