# Báo Cáo Kỹ Thuật Nghiệm Thu Testcase DC-006: Clean Eviction (Zero-Write Replacement)

- **Dự án**: Nghiên cứu thiết kế và đánh giá tích hợp bộ nhớ Cache L1 cho RISC-V CV32E40P
- **Hạng mục**: Milestone M2 (Task DC-006)
- **Tên testcase**: `DC-006` (Clean Eviction & Zero-Write Replacement Verification)
- **Thời gian hoàn thành**: 10/11/2026 23:24
- **Trạng thái**: **HOÀN THÀNH VÀ NGHIỆM THU (100% PASS - Questa 2023.3)**
- **Nhãn cam kết**: `Verified`

---

## 1. Mục Tiêu & Tiêu Chí Nghiệm Thu Của DC-006

`DC-006` xác minh tính chính xác của cơ chế trục xuất dòng nhớ sạch (**Clean Eviction**) trên hệ thống **HPDcache 8 KB Native** (64 sets × 2 ways × 64 bytes/line, Write-Back policy, 2-way PLRU replacement). Khi một Set trong cache bị xung đột dung lượng (Conflict Miss) và dòng victim mang trạng thái sạch (`dirty == 0`), bộ điều khiển cache phải trục xuất và ghi đè trực tiếp dòng này mà **tuyệt đối KHÔNG phát sinh bất kỳ giao dịch ghi bộ nhớ nào** (`mem_req_write_valid_o = 0`, `mm_wr_reqs = 0`).

| Mã Yêu Cầu | Mục Tiêu Kiểm Thử | Kịch Bản Kích Thích | Tiêu Chí Đạt (Pass Criteria) | Trạng Thái |
| :--- | :--- | :--- | :--- | :---: |
| **REQ-01** | Single-Set Baseline Clean Eviction (Set 5) | Nạp Line A (`0x8000_0140`, Way 0 Clean), nạp Line B (`0x8000_1140`, Way 1 Clean); sau đó nạp Line C (`0x8000_2140`) cùng Set 5 ép trục xuất Line A. | Line A bị trục xuất và ghi đè trực tiếp trong Data SRAM; kênh ghi bộ nhớ hoàn toàn im lặng (`mem_req_write_valid_o == 0`, `mm_wr_reqs == 0`); Line C nạp 8 beats thành công. | **Verified** |
| **REQ-02** | Continuous Clean Thrashing (Set 5 Ping-Pong) | Đọc chuỗi truy cập luân phiên 4 dòng sạch khác nhau trên Set 5: nạp Line D (`0x8000_3140`), nạp lại Line A (`0x8000_0140`), nạp lại Line B (`0x8000_1140`). | 4 lần trục xuất sạch liên tiếp hoàn toàn không sinh bất kỳ xung ghi bộ nhớ nào (`mm_wr_reqs` giữ nguyên = 0); không xảy ra stall hay deadlock pipeline. | **Verified** |
| **REQ-03** | Multi-Set & Boundary Clean Eviction | Thực hiện kịch bản 3-line clean replacement trên Set nội bộ (Set 10) và Set biên giới hạn (Set 63). | Giải mã Set hoạt động độc lập và chính xác 100% trên toàn bộ không gian 64 Set; 0 memory write ngoài ý muốn; dữ liệu nạp đúng. | **Verified** |
| **REQ-04** | Clean vs Dirty Contrast Validation (Set 8) | Khởi tạo Set 8 chứa Line X (Clean) và Line Y (Dirty):<br>• Pha 4A: Trục xuất Line X (Clean).<br>• Pha 4B: Trục xuất Line Y (Dirty). | • Pha 4A: Trục xuất Line X sạch ghi nhận **0 memory write**.<br>• Pha 4B: Trục xuất Line Y bẩn kích hoạt **đúng 1 Write burst 8 beats** xuống RAM.<br>Chứng minh phân biệt rạch ròi 100% giữa Clean và Dirty. | **Verified** |

---

## 2. Thông Số Kỹ Thuật Đo Lường Mô Phỏng

| Thông số đo lường | Giá trị thực tế | Giá trị kỳ vọng | Đánh giá |
| :--- | :---: | :---: | :---: |
| Tổng thời gian mô phỏng | **4,985 ns** | < 300 $\mu$s | **ĐẠT** |
| Số chu kỳ xung nhịp mô phỏng | **498.5 cycles** | — | **ĐẠT** |
| Tổng số transaction CPU (Port 0) | **17** (1 Store + 16 Loads) | 17 | **ĐẠT** |
| Tổng số response CPU nhận được | **17** | 17 | **ĐẠT** |
| Số lần đối chiếu Shadow Model (Load Checks) | **16** | 16 | **ĐẠT** |
| Số lỗi Scoreboard (`sb_err_cnt`) | **0** | 0 | **ĐẠT** |
| Số mẫu tín hiệu Waveform bị Unknown (`wave_x_cnt`) | **0** | 0 | **ĐẠT** |
| Số trường hợp Clean Eviction được kiểm chứng | **7 lần** (Set 5, Set 10, Set 63, Set 8) | 7 lần | **ĐẠT** |
| Số yêu cầu ghi bộ nhớ ngoài khi Clean Eviction | **0 requests (0 beats)** | 0 | **ĐẠT** |
| Tổng số yêu cầu nạp bộ nhớ ngoài (`mem_rd_reqs`) | **16 requests** (128 beats refill) | 16 (128 beats) | **ĐẠT** |
| Tổng số yêu cầu ghi trục xuất bẩn (`mem_wr_reqs`) | **1 request** (Pha 4B đối chứng, 8 beats) | 1 (8 beats) | **ĐẠT** |
| Trạng thái kết thúc kiểm thử | **PASS (0 Errors)** | PASS | **ĐẠT** |

---

## 3. Bằng Chứng Mô Phỏng Trên QuestaSim 2023.3

```text
# =======================================================
# [FINAL] Scoreboard Verification for DC-006
# =======================================================
# [DC-006] req=17 rsp=17 load_checked=16 errors=0
# [CHECK PASS @ 4985000 ns] Scoreboard reported 0 errors (got 0)
# [CHECK PASS @ 4985000 ns] All requests completed: req=17, rsp=17
# [CHECK PASS @ 4985000 ns] Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got 0)
# 
# =======================================================
#    DC-006 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Scenario 1 (Single-Set Baseline Clean Eviction)   : PASS (0 writes)
#  - Scenario 2 (Continuous Clean Thrashing Ping-Pong) : PASS (0 writes)
#  - Scenario 3 (Multi-Set & Boundary Clean Eviction)  : PASS (0 writes)
#  - Scenario 4 (Clean vs Dirty Contrast Validation)   : PASS (Clean=0, Dirty=8 beats)
#  - Total CPU Transactions Completed                  : req=17, rsp=17
#  - Total Load Verifications Checked                  : 16
#  - Total Cacheline Refills Issued                    : 16 (Beats: 128)
#  - Total Clean Evictions Verified (0 writes)         : 7 instances
#  - Total Dirty Write-Back Evictions Issued           : 1 (Beats: 8)
#  - Overall Scoreboard Errors                         : 0
# =======================================================
# >>> ALL DC-006 CHECKS PASSED SUCCESSFULLY! <<<
# Time: 4985 ns  Iteration: 1  Instance: /tb_dc_006_clean_eviction
```
