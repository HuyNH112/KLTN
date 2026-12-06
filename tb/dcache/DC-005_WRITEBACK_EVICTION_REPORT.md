# Báo Cáo Kỹ Thuật Nghiệm Thu Testcase DC-005: Write-Back Dirty Eviction

- **Dự án**: Nghiên cứu thiết kế và đánh giá tích hợp bộ nhớ Cache L1 cho RISC-V CV32E40P
- **Hạng mục**: Milestone M2 (Task DC-005)
- **Tên testcase**: `DC-005` (Write-Back Dirty Eviction & PLRU Victim Replacement Verification)
- **Thời gian hoàn thành**: 10/11/2026 16:46
- **Trạng thái**: **HOÀN THÀNH VÀ NGHIỆM THU (100% PASS - Questa 2023.3)**
- **Nhãn cam kết**: `Verified`

---

## 1. Mục Tiêu & Tiêu Chí Nghiệm Thu Của DC-005

`DC-005` xác minh cơ chế trục xuất dòng nhớ bẩn (**Dirty Cacheline Eviction / Write-Back**) kết hợp thuật toán thay thế **PLRU 2-way** và bộ điều khiển **Flush (`hpdcache_flush`)** trên hệ thống **HPDcache 8 KB Native** (64 sets × 2 ways × 64 bytes/line, Write-Back policy). Bài kiểm thử chứng minh khi một Set đầy cả 2 Way và phát sinh truy cập đến dòng nhớ thứ 3 cùng Set, dòng nhớ LRU mang cờ `dirty == 1` được đẩy nguyên vẹn 8 words (64 bytes) ra bộ nhớ chính qua kênh `mem_req_write_*` / `mem_req_write_data_*`, trong khi dòng nhớ sạch (`dirty == 0`) bị trục xuất âm thầm mà không phát sinh giao dịch ghi bộ nhớ dư thừa.

| Mã Yêu Cầu | Mục Tiêu Kiểm Thử | Kịch Bản Kích Thích | Tiêu Chí Đạt (Pass Criteria) | Trạng Thái |
| :--- | :--- | :--- | :--- | :---: |
| **REQ-01** | Single-Word Dirty Eviction (Set 2) | Nạp Line A (`0x8000_0080`, Way 0), ghi `0xCAFE_BABE_1122_3344` vào Word 0 (`dirty=1`); nạp Line B (`0x8000_1080`, Way 1, `dirty=0`); nạp Line C (`0x8000_2080`) cùng Set 2. | PLRU chọn Way 0 (Line A) làm victim; kích hoạt đúng 1 yêu cầu ghi bộ nhớ (`len=7`, 8 beats); cập nhật đúng Word 0 của Line A trong RAM và bảo toàn 7 words còn lại. | **Verified** |
| **REQ-02** | Clean Eviction & Memory Reload (Set 2) | Đọc lại Line A (`0x8000_0080`) sau khi đã bị trục xuất khỏi Set 2 (lúc này Set 2 chứa Line C ở Way 0 MRU và Line B sạch ở Way 1 LRU). | Trục xuất Line B sạch không sinh thêm lệnh ghi bộ nhớ (`mm_wr_reqs` giữ nguyên = 1); nạp lại Line A từ RAM và trả về đúng dữ liệu `0xCAFE_BABE_1122_3344`. | **Verified** |
| **REQ-03** | Multi-Word Dirty Eviction (Set 4) | Nạp Line D (`0x8000_0100`), ghi 3 words rời rạc (Word 0, Word 3, Word 7); nạp Line E (`0x8000_1100`) và Line F (`0x8000_2100`) cùng Set 4 để trục xuất Line D. | Kích hoạt yêu cầu ghi bộ nhớ thứ 2 (8 beats); cả 3 words sửa đổi và 5 words nguyên bản của Line D được ghi trả chính xác xuống RAM. | **Verified** |
| **REQ-04** | Chained Dirty Eviction & End-to-End Reload (Set 4) | Ghi 2 words (Word 2, Word 5) vào Line E (`0x8000_1100`), đọc chạm Line F để giữ Line F ở MRU, sau đó nạp Line G (`0x8000_3100`) để trục xuất tiếp Line E; cuối cùng nạp lại Line D và Line E từ RAM. | Kích hoạt yêu cầu ghi bộ nhớ thứ 3 (tổng cộng 3 write bursts = 24 beats); đọc lại Line D và Line E từ RAM khớp 100% với Scoreboard. | **Verified** |

---

## 2. Thông Số Kỹ Thuật Đo Lường Mô Phỏng

| Thông số đo lường | Giá trị thực tế | Giá trị kỳ vọng | Đánh giá |
| :--- | :---: | :---: | :---: |
| Tổng thời gian mô phỏng | **3,735 ns** | < 300 $\mu$s | **ĐẠT** |
| Số chu kỳ xung nhịp mô phỏng | **373.5 cycles** | — | **ĐẠT** |
| Tổng số transaction CPU (Port 0) | **17** (6 Stores + 11 Loads) | 17 | **ĐẠT** |
| Tổng số response CPU nhận được | **17** | 17 | **ĐẠT** |
| Số lần đối chiếu Shadow Model (Load Checks) | **11** | 11 | **ĐẠT** |
| Số lỗi Scoreboard (`sb_err_cnt`) | **0** | 0 | **ĐẠT** |
| Số mẫu tín hiệu Waveform bị Unknown (`wave_x_cnt`) | **0** | 0 | **ĐẠT** |
| Tổng số yêu cầu đọc bộ nhớ ngoài (`mem_req_read_*`) | **10** (80 beats refill) | 10 (80 beats) | **ĐẠT** |
| Tổng số yêu cầu ghi trục xuất (`mem_req_write_*`) | **3** (Line A, Line D, Line E) | 3 | **ĐẠT** |
| Tổng số beat dữ liệu ghi trục xuất (`mem_req_write_data_*`) | **24 beats** (3 × 8 beats) | 24 beats | **ĐẠT** |
| Trạng thái kết thúc kiểm thử | **PASS (0 Errors)** | PASS | **ĐẠT** |

---

## 3. Bằng Chứng Mô Phỏng Trên QuestaSim 2023.3

```text
# =======================================================
# [FINAL] Scoreboard Verification for DC-005
# =======================================================
# [DC-005] req=17 rsp=17 load_checked=11 errors=0
# [CHECK PASS @ 3735000 ns] Scoreboard reported 0 errors (got 0)
# [CHECK PASS @ 3735000 ns] All requests completed: req=17, rsp=17
# [CHECK PASS @ 3735000 ns] Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got 0)
# 
# =======================================================
#    DC-005 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Scenario 1 (Single-Word Dirty Eviction)    : PASS
#  - Scenario 2 (Memory Reload Verification)    : PASS
#  - Scenario 3 (Multi-Word Dirty Eviction)     : PASS
#  - Scenario 4 (Chained Dirty Eviction)        : PASS
#  - Total CPU Transactions Completed           : req=17, rsp=17
#  - Total Load Verifications Checked           : 11
#  - Total Cacheline Refills Issued             : 10 (Beats: 80)
#  - Total Dirty Write-Back Evictions Issued    : 3 (Beats: 24)
#  - Overall Scoreboard Errors                  : 0
# =======================================================
# >>> ALL DC-005 CHECKS PASSED SUCCESSFULLY! <<<
# Time: 3735 ns  Iteration: 1  Instance: /tb_dc_005_writeback_eviction
```
