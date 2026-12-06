# Báo Cáo Kỹ Thuật Nghiệm Thu Testcase DC-003: Store & Byte-Enables (1B/2B/4B/8B)

- **Dự án**: Nghiên cứu thiết kế và đánh giá tích hợp bộ nhớ Cache L1 cho RISC-V CV32E40P
- **Hạng mục**: Milestone M2 (Task DC-003)
- **Tên testcase**: `DC-003` (Store & Byte-Enables Verification across 1B/2B/4B/8B Granularities)
- **Thời gian hoàn thành**: 10/11/2026 16:12
- **Trạng thái**: **HOÀN THÀNH VÀ NGHIỆM THU (100% PASS - Questa 2023.3)**
- **Nhãn cam kết**: `Verified`

---

## 1. Mục Tiêu & Tiêu Chí Nghiệm Thu Của DC-003

`DC-003` xác minh tính chính xác của cơ chế mặt nạ ghi theo từng byte (**Byte-Enables / Byte-Strobes: `be[7:0]`**) trên hệ thống **HPDcache 8 KB Native** (64 sets × 2 ways × 64 bytes/line, Write-Back policy). Bài kiểm thử chứng minh mọi lệnh ghi từ kích thước 1 Byte (`sb`), 2 Bytes (`sh`), 4 Bytes (`sw`) đến 8 Bytes (`sd`) đều cập nhật chính xác các byte được chỉ định và bảo toàn tuyệt đối các byte không ghi lân cận.

| Mã Yêu Cầu | Mục Tiêu Kiểm Thử | Kịch Bản Kích Thích | Tiêu Chí Đạt (Pass Criteria) | Trạng Thái |
| :--- | :--- | :--- | :--- | :---: |
| **REQ-01** | SB Sweep (1-Byte Stores) | Ghi lần lượt 8 byte độc lập (`be = 8'h01..8'h80`, `size=3'b000`) trên Word 0 (`0x8000_1000`). | Mỗi lần ghi chỉ cập nhật đúng 1 byte tương ứng; 7 byte còn lại giữ nguyên; kết quả cuối cùng đạt `0x3322_11EE_DDCC_BBAA`. | **Verified** |
| **REQ-02** | SH Sweep (2-Byte Stores) | Ghi lần lượt 4 halfwords 16-bit (`be = 8'h03, 0C, 30, C0`, `size=3'b001`) trên Word 1 (`0x8000_1008`). | Cập nhật chính xác từng cặp 2 bytes; kết quả cuối cùng đạt `0xDEF0_9ABC_5678_1234`. | **Verified** |
| **REQ-03** | SW Sweep (4-Byte Stores) | Ghi nửa dưới 32-bit (`be=8'h0F`) và nửa trên 32-bit (`be=8'hF0`, `size=3'b010`) trên Word 2 (`0x8000_1010`). | Nửa 32-bit không ghi được bảo toàn nguyên vẹn; kết quả ghép đạt `0xCAFE_BABE_DEAD_BEEF`. | **Verified** |
| **REQ-04** | SD Full Store (8-Byte Store) | Ghi trọn vẹn 64-bit (`be=8'hFF`, `size=3'b011`) trên Word 3 (`0x8000_1018`). | Toàn bộ 8 bytes được cập nhật thành `0x0123_4567_89AB_CDEF`. | **Verified** |
| **REQ-05** | Mixed Mask & Word Isolation | Ghi đè đan xen `sd` $\rightarrow$ `sb` (byte 2) $\rightarrow$ `sh` (bytes [5:4]) trên Word 4 (`0x8000_1020`), kiểm tra Word 5 kế cận. | Word 4 hợp nhất chuẩn xác thành `0xAAAA_7788_CC55_DDDD`; Word 5 (`0x8000_1028`) hoàn toàn không bị ảnh hưởng. | **Verified** |
| **REQ-06** | Cold Write-Allocate with SB | Ghi 1 Byte (`sb`, `be=8'h08`) vào dòng nhớ lạnh chưa nạp (`0x8000_5003`). | Kích hoạt Write-Allocate nạp 8 beats từ memory; hợp nhất đúng Byte 3 (`0xF5`) và giữ nguyên toàn bộ 63 bytes còn lại của dòng nhớ. | **Verified** |

---

## 2. Thông Số Kỹ Thuật Đo Lường Mô Phỏng

| Thông số đo lường | Giá trị thực tế | Giá trị kỳ vọng | Đánh giá |
| :--- | :---: | :---: | :---: |
| Tổng thời gian mô phỏng | **3,395 ns** | < 300 $\mu$s | **ĐẠT** |
| Số chu kỳ xung nhịp mô phỏng | **339.5 cycles** | — | **ĐẠT** |
| Tổng số transaction CPU (Port 0) | **39** (19 Stores + 20 Loads) | 39 | **ĐẠT** |
| Tổng số response CPU nhận được | **39** | 39 | **ĐẠT** |
| Số lần đối chiếu Shadow Model (Load Checks) | **20** | 20 | **ĐẠT** |
| Số lỗi Scoreboard (`sb_err_cnt`) | **0** | 0 | **ĐẠT** |
| Tổng số yêu cầu đọc bộ nhớ ngoài (`mem_req_read_*`) | **2** (Line A Warmup + Line B Write-Allocate) | 2 | **ĐẠT** |
| Tổng số beat dữ liệu Refill từ bộ nhớ ngoài | **16 beats** (2 × 8 beats) | 16 beats | **ĐẠT** |
| Tổng số yêu cầu ghi bộ nhớ ngoài (`mem_req_write_*`) | **0** (Write-Back giữ dữ liệu trong SRAM) | 0 | **ĐẠT** |
| Trạng thái kết thúc kiểm thử | **PASS (0 Errors, 0 Warnings)** | PASS | **ĐẠT** |

---

## 3. Bằng Chứng Mô Phỏng Trên QuestaSim 2023.3

```text
# =======================================================
# [FINAL] Scoreboard Verification for DC-003
# =======================================================
# [DC-003] req=39 rsp=39 load_checked=20 errors=0
# [CHECK PASS @ 3395000 ns] Scoreboard reported 0 errors (got 0)
# [CHECK PASS @ 3395000 ns] All requests completed: req=39, rsp=39
# 
# =======================================================
#    DC-003 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Scenario 1 (SB 1-Byte Sweep 8 Lanes)       : PASS
#  - Scenario 2 (SH 2-Byte Sweep 4 Lanes)       : PASS
#  - Scenario 3 (SW 4-Byte Sweep 2 Lanes)       : PASS
#  - Scenario 4 (SD 8-Byte Full Doubleword)     : PASS
#  - Scenario 5 (Mixed Byte-Enables & Isolation): PASS
#  - Scenario 6 (Cold Write-Allocate 1B Merge)  : PASS
#  - Total CPU Transactions Completed           : req=39, rsp=39
#  - Total Load Verifications Checked           : 20
#  - Total Cacheline Refills Issued             : 2 (Expected: 2)
#  - Total Memory Writes Issued (WB Policy)     : 0 (Expected: 0)
#  - Overall Scoreboard Errors                  : 0
# =======================================================
# >>> ALL DC-003 CHECKS PASSED SUCCESSFULLY! <<<
# Time: 3395 ns  Iteration: 1  Instance: /tb_dc_003_store_bytes
```
