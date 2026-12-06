# Báo Cáo Kỹ Thuật Nghiệm Thu Testcase DC-007: PLRU Replacement Policy (2-Way Tree-PLRU)

- **Dự án**: Nghiên cứu thiết kế và đánh giá tích hợp bộ nhớ Cache L1 cho RISC-V CV32E40P
- **Hạng mục**: Milestone M2 (Task DC-007)
- **Tên testcase**: `DC-007` (2-Way Pseudo-LRU Replacement Policy Verification)
- **Thời gian hoàn thành**: 11/11/2026 17:39
- **Trạng thái**: **HOÀN THÀNH VÀ NGHIỆM THU (100% PASS - Questa 2023.3)**
- **Nhãn cam kết**: `Verified`

---

## 1. Mục Tiêu & Tiêu Chí Nghiệm Thu Của DC-007

`DC-007` xác minh tính chính xác tuyệt đối của thuật toán thay thế **Pseudo-LRU (PLRU)** trong mô-đun `hpdcache_victim_plru` thuộc hệ thống **HPDcache 8 KB Native** (64 sets × 2 ways × 64 bytes/line, `victimSel = HPDCACHE_VICTIM_PLRU`). Với kiến trúc 2-way Set-Associative, mỗi Set lưu trữ vector trạng thái `plru_q[set][1:0]`, trong đó bit bằng `1` biểu thị Way vừa được truy cập gần nhất (**MRU**) và bit bằng `0` biểu thị Way ít được dùng gần đây nhất (**LRU — ứng viên bị trục xuất kế tiếp**).

Testbench kiểm chứng trực tiếp cả 6 kịch bản cập nhật và lựa chọn của PLRU thông qua truy vấn phân cấp RTL (`plru_q[set]`) với 23 điểm đối chiếu trực tiếp, kết hợp giám sát lựa chọn victim (`miss_mshr_alloc_victim_way`) và cổng bộ nhớ:

| Mã Yêu Cầu | Mục Tiêu Kiểm Thử | Kịch Bản Kích Thích | Tiêu Chí Đạt (Pass Criteria) | Trạng Thái |
| :--- | :--- | :--- | :--- | :---: |
| **REQ-01** | Reset State & Sequential Fill Order (`Set 6`) | • Reset hệ thống (`plru_q[6] == 2'b00`).<br>• Nạp Line A (`0x8000_0180`, Cold Miss 1) và Line B (`0x8000_1180`, Cold Miss 2). | • Cold Miss 1 cấp phát vào Way 0 (`plru_q[6] == 2'b01`).<br>• Cold Miss 2 cấp phát vào Way 1 (`plru_q[6] == 2'b10`).<br>• Đúng 2 lần Refill (16 beats), 0 lỗi dữ liệu. | **Verified** |
| **REQ-02** | MRU Protection by Load Hit (`Set 6`) | • Trạng thái đầu: Way 0 = Line A (LRU), Way 1 = Line B (MRU) (`plru_q[6] == 2'b10`).<br>• Thực hiện **Load Hit** vào Line A (`0x8000_0180`), sau đó nạp Line C (`0x8000_2180`). | • Load Hit trên Line A đảo bit `plru_q[6]` từ `2'b10` sang `2'b01` (Way 0 thành MRU, Way 1 thành LRU).<br>• Khi nạp Line C, **Way 1 (Line B)** bị chọn làm victim.<br>• Đọc lại Line A đạt **Cache Hit** (`0` refill); đọc lại Line B bị Miss và nạp lại vào Way 1. | **Verified** |
| **REQ-03** | Bit-Flip Ping-Pong & Idempotency (`Set 13`) | • Nạp Line A (`0x8000_0340`, Way 0) và Line B (`0x8000_1340`, Way 1) trên Set 13.<br>• Thực hiện chuỗi 6 lần Load Hit đan xen và lặp lại: `A -> B -> B -> B -> A -> A`. | • Truy cập đan xen đảo chính xác `plru_q[13]` giữa `2'b01` và `2'b10`.<br>• Truy cập lặp lại liên tiếp cùng một Way giữ nguyên giá trị `plru_q[13]` (**Idempotent**, không bị toggle nhầm như FIFO/Round-Robin).<br>• Cả 6 lần đọc đều đạt **Cache Hit** (`0` extra refills). | **Verified** |
| **REQ-04** | Store Hit Updates PLRU (`Set 7`) | • Nạp Line A (`0x8000_01C0`, Way 0) và Line B (`0x8000_11C0`, Way 1) trên Set 7 (`plru_q[7] == 2'b10`).<br>• Thực hiện **Store Hit** ghi `0xABCD_EF01_2345_6789` vào Line A (Way 0), sau đó nạp Line C (`0x8000_21C0`). | • Store Hit trên Line A kích hoạt `ctrl_updt_plru_o`, đảo `plru_q[7]` từ `2'b10` sang `2'b01` (bảo vệ Way 0).<br>• Khi nạp Line C, **Way 1 (Line B, Clean)** bị chọn làm victim với **0 memory writes**.<br>• Đọc lại Line A đạt **Cache Hit** với đúng dữ liệu vừa ghi (`0xABCD_EF01_2345_6789`). | **Verified** |
| **REQ-05** | Dirty-Agnostic Victim Selection (`Set 9`) | • Nạp Line A (`0x8000_0240`, Way 0), ghi **Store Hit** làm bẩn Line A (`0xFEED_BABE_CAFE_BEEF`), sau đó nạp Line B (`0x8000_1240`, Way 1 Clean, MRU -> `plru_q[9] == 2'b10`).<br>• Nạp Line C (`0x8000_2240`). | • Do thứ tự ưu tiên RTL là `unused > plru > clean > dirty`, bộ chọn victim chọn **Way 0 (Dirty, LRU)** thay vì Way 1 (Clean, MRU).<br>• Kích hoạt đúng **1 giao dịch Write-Back (8 beats)** xuống RAM và cập nhật chính xác bộ nhớ ngoài. | **Verified** |
| **REQ-06** | Per-Set PLRU Independence (`Set 11` vs `Set 12`) | • Điền đầy `Set 11` (`0x8000_02C0`, `0x8000_12C0`) và `Set 12` (`0x8000_0300`, `0x8000_1300`) giống hệt nhau (`plru_q[11] = 2'b10`, `plru_q[12] = 2'b10`).<br>• Chỉ chạm **Load Hit** vào Way 0 của `Set 11` (`plru_q[11] -> 2'b01`), sau đó nạp Line C vào cả hai Set. | • `Set 11` trục xuất **Way 1 (`2'b10`)** trong khi `Set 12` trục xuất **Way 0 (`2'b01`)**.<br>• Hai thanh ghi `plru_q[11]` và `plru_q[12]` hoạt động hoàn toàn độc lập, không xuyên nhiễu. | **Verified** |

---

## 2. Thông Số Kỹ Thuật Đo Lường Mô Phỏng

| Thông số đo lường | Giá trị thực tế | Giá trị kỳ vọng | Đánh giá |
| :--- | :---: | :---: | :---: |
| Tổng thời gian mô phỏng | **7,055 ns** | < 300 $\mu$s | **ĐẠT** |
| Số chu kỳ xung nhịp mô phỏng | **705.5 cycles** | — | **ĐẠT** |
| Tổng số transaction CPU (Port 0) | **30** (2 Stores + 28 Loads) | 30 | **ĐẠT** |
| Tổng số response CPU nhận được | **30** | 30 | **ĐẠT** |
| Số lần đối chiếu Shadow Model (Load Checks) | **28** | 28 | **ĐẠT** |
| Số lần kiểm tra trực tiếp thanh ghi RTL `plru_q[set]` | **23 / 23 PASS** | 23 | **ĐẠT** |
| Số lỗi Scoreboard (`sb_err_cnt`) | **0** | 0 | **ĐẠT** |
| Số mẫu tín hiệu Waveform bị Unknown (`wave_x_cnt`) | **0** | 0 | **ĐẠT** |
| Tổng số yêu cầu nạp bộ nhớ ngoài (`mem_rd_reqs`) | **18 requests** (144 beats refill) | 18 (144 beats) | **ĐẠT** |
| Tổng số yêu cầu ghi trục xuất bẩn (`mem_wr_reqs`) | **1 request** (REQ-05 Way 0 Dirty LRU, 8 beats) | 1 (8 beats) | **ĐẠT** |
| Trạng thái kết thúc kiểm thử | **PASS (0 Errors)** | PASS | **ĐẠT** |

---

## 3. Bằng Chứng Mô Phỏng Trên QuestaSim 2023.3

```text
# =======================================================
# [FINAL] Scoreboard Verification for DC-007
# =======================================================
# [DC-007] req=30 rsp=30 load_checked=28 errors=0
# [CHECK PASS @ 7055000 ns] Scoreboard reported 0 errors (got 0)
# [CHECK PASS @ 7055000 ns] All requests completed: req=30, rsp=30
# [CHECK PASS @ 7055000 ns] Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got 0)
# 
# =======================================================
#    DC-007 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Scenario 1 (Reset State & Fill Order)         : PASS
#  - Scenario 2 (MRU Protection by Load Hit)       : PASS
#  - Scenario 3 (Bit-Flip Ping-Pong & Idempotency) : PASS
#  - Scenario 4 (Store Hit Updates PLRU)           : PASS
#  - Scenario 5 (PLRU is Dirty-Agnostic)           : PASS
#  - Scenario 6 (Per-Set PLRU Independence)        : PASS
#  - Total CPU Transactions Completed              : req=30, rsp=30
#  - Total Load Verifications Checked              : 28
#  - Total Direct PLRU Register Checks Passed      : 23
#  - Total Cacheline Refills Issued                : 18 (Beats: 144)
#  - Total Dirty Write-Back Evictions Issued       : 1 (Beats: 8)
#  - Overall Scoreboard Errors                     : 0
# =======================================================
# >>> ALL DC-007 CHECKS PASSED SUCCESSFULLY! <<<
# Time: 7055 ns  Iteration: 1  Instance: /tb_dc_007_plru_replacement
```
