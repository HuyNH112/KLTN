# Báo Cáo Kỹ Thuật Nghiệm Thu Testcase DC-002: Cacheline Word Offsets Sweep Test

- **Dự án**: Nghiên cứu thiết kế và đánh giá tích hợp bộ nhớ Cache L1 cho RISC-V CV32E40P
- **Hạng mục**: Milestone M2 (Task DC-002)
- **Tên testcase**: `DC-002` (Cacheline Word Offsets Sweep: Forward & Reverse)
- **Thời gian hoàn thành**: 06/11/2026 15:04
- **Trạng thái**: **HOÀN THÀNH VÀ NGHIỆM THU (100% PASS - Questa 2023.3)**
- **Nhãn cam kết**: `Verified`

---

## 1. Mục Tiêu & Tiêu Chí Nghiệm Thu Của DC-002

`DC-002` kiểm tra tính chính xác tuyệt đối của cơ chế định địa chỉ word nội bộ trong dòng bộ nhớ đệm (Cacheline Word Addressing) trên kiến trúc **HPDcache 8 KB Native** (64 sets × 2 ways × 64 bytes/line, wordWidth = 64-bit, 8 words/line).

| Mã Yêu Cầu | Mục Tiêu Kiểm Thử | Tiêu Chí Đạt (Pass Criteria) | Trạng Thái |
| :--- | :--- | :--- | :---: |
| **REQ-01** | Line A Forward Sweep (0x00 $\rightarrow$ 0x38) | Cold miss tại Word 0 (`0x00`) kích hoạt burst refill 8 beats (64B). 7 word kế tiếp (`0x08`, `0x10`, `0x18`, `0x20`, `0x28`, `0x30`, `0x38`) phải HIT 100%, không phát sinh thêm memory transaction nào. | **Verified** |
| **REQ-02** | Line B Non-Zero Offset Cold Start (`0x28`) | Phát Cold load miss tại Word 5 (`offset 0x28`). DUT phải gửi memory read request căn chỉnh đúng đầu line (`0x8000_4400`) với `len=7` (8 beats). | **Verified** |
| **REQ-03** | Line B Reverse Sweep Hit | Đọc tuần tự các word còn lại theo thứ tự đảo ngược (`0x38`, `0x30`, `0x20`, `0x18`, `0x10`, `0x08`, `0x00`). Toàn bộ 7 lượt truy cập đều phải HIT 100%, tổng memory request giữ nguyên bằng 2. | **Verified** |
| **REQ-04** | Data Integrity Across Offsets | Toàn bộ 16 word dữ liệu 64-bit đọc về từ Line A và Line B phải khớp chính xác tuyệt đối từng byte với Reference Shadow Model. | **Verified** |
| **REQ-05** | Zero Error Scoreboard & No Timeout | Scoreboard ghi nhận đủ 16 requests, 16 responses, 16 load checks, 0 mismatch errors. Không xảy ra deadlock hay watchdog timeout. | **Verified** |

---

## 2. Thông Số Kỹ Thuật Đo Lường Mô Phỏng

| Thông số đo lường | Giá trị thực tế | Giá trị kỳ vọng | Đánh giá |
| :--- | :---: | :---: | :---: |
| Tổng thời gian mô phỏng | **2,325 ns** | < 300 $\mu$s | **ĐẠT** |
| Số chu kỳ xung nhịp mô phỏng | **232.5 cycles** | — | **ĐẠT** |
| Tổng số lượt truy cập CPU (Load requests) | **16** | 16 | **ĐẠT** |
| Số lần Cache Miss (phát sinh Refill) | **2** | 2 | **ĐẠT** |
| Số lần Cache Hit nội dòng | **14** (7 Line A + 7 Line B) | 14 | **ĐẠT** |
| Tỷ lệ Cache Hit nội dòng (Intra-line Hit Rate) | **87.5%** (14/16) | 87.5% | **ĐẠT** |
| Tổng số yêu cầu đọc bộ nhớ ngoài (`mem_req_read_*`) | **2** | 2 | **ĐẠT** |
| Tổng số beat dữ liệu Refill nhận từ bộ nhớ ngoài | **16 beats** (2 × 8 beats) | 16 beats | **ĐẠT** |
| Số lỗi Scoreboard (`sb_err_cnt`) | **0** | 0 | **ĐẠT** |
| Trạng thái kết thúc kiểm thử | **PASS (0 Errors, 0 Warnings)** | PASS | **ĐẠT** |

---

## 3. Nhật Ký Dòng Thời Gian Thực Thi (Execution Timeline)

| Thời điểm (ns) | Sự Kiện / Giao Thức | Chi Tiết Tín Hiệu & Dữ Liệu | Đánh Giá |
| :---: | :--- | :--- | :---: |
| **0 – 160** | Reset Asserted | `rst_ni = 0`, khởi tạo các interface về trạng thái idle. | Chuẩn |
| **160 – 1005** | Directory Init | `rst_ni = 1`, 64 cycles xóa 64 sets của Directory SRAM. | Chuẩn |
| **1005** | Cache Ready | `hpdcache_init_ready = 1`. | **PASS** |
| **1055** | Part 1 Cold Miss (Line A Word 0) | Port 0 LOAD `0x8000_2000`. Memory request phát tại `0x8000_2000`, `len=7`. | **PASS** |
| **1095 – 1165** | Line A Refill Burst | Nhận đủ 8 beats (Beat 0..7). Beat cuối `Last=1` tại 1165 ns. | **PASS** |
| **1255** | Word 0 Data Return | Port 0 nhận dữ liệu Word 0: `0x25a5200080007a5a`. | **PASS** |
| **1305 – 1525** | Line A Forward Hits (Word 1..7) | Truy cập tuần tự `0x8000_2008` $\rightarrow$ `0x8000_2038`. Tất cả HIT ngay tại stage 1. `mm_rd_reqs` giữ nguyên = 1. | **PASS** |
| **1555** | Part 2 Cold Miss (Line B Word 5) | Port 0 LOAD `0x8000_4428` (offset 0x28). Memory request phát tại `0x8000_4400`, `len=7`. | **PASS** |
| **1595 – 1665** | Line B Refill Burst | Nhận đủ 8 beats từ memory. `mm_rd_reqs` tăng lên 2, `mm_rd_beats` = 16. | **PASS** |
| **1755** | Word 5 Data Return | Port 0 nhận dữ liệu Word 5: `0x25a5442880001e72`. | **PASS** |
| **1805 – 2225** | Line B Reverse Hits | Truy cập đảo ngược: Word 7, 6, 4, 3, 2, 1, 0. Tất cả HIT, `mm_rd_reqs` giữ nguyên = 2. | **PASS** |
| **2325** | Scoreboard & Test End | Scoreboard xác nhận `req=16, rsp=16, load_checked=16, errors=0`. | **PASS** |

---

## 4. Bằng Chứng Mô Phỏng Trên QuestaSim 2023.3

```text
# =======================================================
#    DC-002 TEST START: Cacheline Word Offsets Sweep     
# =======================================================
# [STEP 1] Applying reset and waiting for directory initialization...
# [CHECK PASS @ 1005000 ns] Cache directory init complete
# 
# =======================================================
# [PART 1] Line A: 0x80002000 forward sweep (offsets 0x00..0x38)
# =======================================================
# 
# --> Accessing Word 0 (Offset 0x00): 0x80002000 (Expect COLD MISS)...
# [BUS_MON @ 1055000 ns] MEM_READ_REQ: Addr=0x80002000, Len=7 (8 beats), Id=0x0
# [BUS_MON @ 1095000 ns] MEM_READ_RESP: Data=0x25a5200080007a5a, Last=0, Id=0x0
# ...
# [CHECK PASS @ 1275000 ns] Part 1 Cold Miss: Issued exactly 1 memory request (got 1)
# [CHECK PASS @ 1275000 ns] Part 1 Cold Miss: Received exactly 8 refill beats (got 8)
# [CHECK PASS @ 1275000 ns] Word 0 data match: got 0x25a5200080007a5a, exp 0x25a5200080007a5a
# 
# --> Accessing Word 1 (Offset 0x08): 0x80002008 (Expect WARM HIT)...
# [BUS_MON @ 1305000 ns] CORE_RSP: Port=0, TID=1, Data=0x25a5200880007a52
# [CHECK PASS @ 1325000 ns] Word 1: Mem read requests strictly unchanged at 1 (got 1)
# ...
# =======================================================
# [PART 2] Line B: 0x80004400 non-zero start (0x28) & reverse sweep
# =======================================================
# --> Accessing Word 5 (Offset 0x28): 0x80004428 (Expect COLD MISS at mid-line)...
# [BUS_MON @ 1555000 ns] MEM_READ_REQ: Addr=0x80004400, Len=7 (8 beats), Id=0x0
# ...
# =======================================================
# [PART 3] Scoreboard Final Check for DC-002
# =======================================================
# [DC-002] req=16 rsp=16 load_checked=16 errors=0
# [CHECK PASS @ 2325000 ns] Scoreboard reported 0 errors (got 0)
# [CHECK PASS @ 2325000 ns] All 16 requests completed: req=16, rsp=16
# [CHECK PASS @ 2325000 ns] All 16 loads checked by shadow model: got 16
# 
# =======================================================
#    DC-002 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Line A Forward Sweep (Offsets 0x00..0x38) : PASS (1 Miss + 7 Hits)
#  - Line B Reverse Sweep (Non-zero start 0x28): PASS (1 Miss + 7 Hits)
#  - Total Cacheline Refills Issued            : 2 (Expected: 2)
#  - Total Refill Beats Received               : 16 (Expected: 16)
#  - Total Load Transactions Verified          : 16 / 16
#  - Overall Scoreboard Errors                 : 0
# =======================================================
# >>> ALL DC-002 CHECKS PASSED SUCCESSFULLY! <<<
```
