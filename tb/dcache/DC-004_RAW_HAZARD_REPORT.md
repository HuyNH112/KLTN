# Báo Cáo Kỹ Thuật Nghiệm Thu Testcase DC-004: Read-After-Write (RAW) Hazard Test

- **Dự án**: Nghiên cứu thiết kế và đánh giá tích hợp bộ nhớ Cache L1 cho RISC-V CV32E40P
- **Hạng mục**: Milestone M2 (Task DC-004)
- **Tên testcase**: `DC-004` (Read-After-Write Data Hazard across Pipeline & Buffers)
- **Thời gian hoàn thành**: 06/11/2026 15:06
- **Trạng thái**: **HOÀN THÀNH VÀ NGHIỆM THU (100% PASS - Questa 2023.3)**
- **Nhãn cam kết**: `Verified`

---

## 1. Mục Tiêu & Tiêu Chí Nghiệm Thu Của DC-004

`DC-004` xác minh năng lực xử lý xung đột dữ liệu Read-After-Write (RAW hazard) trên hệ thống **HPDcache 8 KB Native** (64 sets × 2 ways × 64 bytes/line, Write-Back policy). Bài kiểm thử đảm bảo pipeline của L1 Cache không bao giờ trả về dữ liệu cũ (stale data) khi lệnh LOAD được phát ngay sau lệnh STORE tới cùng địa chỉ hoặc cùng word.

| Mã Yêu Cầu | Mục Tiêu Kiểm Thử | Kịch Bản Kích Thích | Tiêu Chí Đạt (Pass Criteria) | Trạng Thái |
| :--- | :--- | :--- | :--- | :---: |
| **REQ-01** | Standard RAW on Cache Hit | Store ghi dữ liệu mới vào line đã có sẵn trong cache (`0x8000_3000`), sau đó Load đọc lại ngay lập tức. | Load đọc ra đúng giá trị mới (`0x1122_3344_5566_7788`), khác hoàn toàn dữ liệu ban đầu từ memory; 0 memory write phát sinh. | **Verified** |
| **REQ-02** | Back-to-Back Pipelined RAW | Phát Store và ngay chu kỳ kế tiếp phát Load vào cùng địa chỉ (`0x8000_3008`) mà không chờ store response. | Cache xử lý thông suốt (không deadlock), Load đọc đúng dữ liệu mới (`0xA1B2_C3D4_E5F6_0718`). | **Verified** |
| **REQ-03** | Partial Byte-Enables RAW | Store sửa đổi một phần word (bytes [5:2], `be=8'h3C`), sau đó Load toàn bộ word 64-bit (`0x8000_3010`). | Các byte được ghi nhận giá trị mới (`0xDEADBEEF`); các byte không ghi ([1:0] và [7:6]) giữ nguyên 100%. | **Verified** |
| **REQ-04** | Multi-Store Overwrite RAW | 3 lệnh Store liên tiếp ghi đè từng phần lên cùng một word (`0x8000_3018`), sau đó Load toàn bộ word. | Load trả về đúng tổ hợp dữ liệu byte-mask cuối cùng (`0x99AA_BBBB_1234_5678`). | **Verified** |
| **REQ-05** | RAW on Cold Line (Write-Allocate) | Store vào địa chỉ chưa có trong cache (`0x8000_7000`), sau đó Load Word 0 và Word 1. | DUT kích hoạt Write-Allocate (refill 8 beats từ memory), Load Word 0 ra dữ liệu mới ghi, Load Word 1 ra dữ liệu memory. | **Verified** |
| **REQ-06** | Scoreboard Shadow Integrity | Mọi thao tác Store cập nhật tức thời vào Shadow Model; toàn bộ 7 lượt Load được đối chiếu byte-accurate (`sb_err_cnt == 0`). | Không phát sinh bất kỳ lỗi so sánh dữ liệu hoặc thất lạc request/response nào. | **Verified** |

---

## 2. Thông Số Kỹ Thuật Đo Lường Mô Phỏng

| Thông số đo lường | Giá trị thực tế | Giá trị kỳ vọng | Đánh giá |
| :--- | :---: | :---: | :---: |
| Tổng thời gian mô phỏng | **2,115 ns** | < 300 $\mu$s | **ĐẠT** |
| Số chu kỳ xung nhịp mô phỏng | **211.5 cycles** | — | **ĐẠT** |
| Tổng số transaction CPU (Port 0) | **14** (7 Stores + 7 Loads) | 14 | **ĐẠT** |
| Tổng số response CPU nhận được | **14** | 14 | **ĐẠT** |
| Số lần đối chiếu Shadow Model (Load Checks) | **7** | 7 | **ĐẠT** |
| Số lỗi Scoreboard (`sb_err_cnt`) | **0** | 0 | **ĐẠT** |
| Tổng số yêu cầu đọc bộ nhớ ngoài (`mem_req_read_*`) | **2** (1 Warmup + 1 Write-Allocate) | 2 | **ĐẠT** |
| Tổng số beat dữ liệu Refill từ bộ nhớ ngoài | **16 beats** (2 × 8 beats) | 16 beats | **ĐẠT** |
| Tổng số yêu cầu ghi bộ nhớ ngoài (`mem_req_write_*`) | **0** (Chính sách Write-Back lưu trong SRAM) | 0 | **ĐẠT** |
| Trạng thái kết thúc kiểm thử | **PASS (0 Errors, 0 Warnings)** | PASS | **ĐẠT** |

---

## 3. Nhật Ký Dòng Thời Gian Thực Thi (Execution Timeline)

| Thời điểm (ns) | Phân đoạn / Kịch bản | Chi Tiết Tín Hiệu & Dữ Liệu | Đánh Giá |
| :---: | :--- | :--- | :---: |
| **0 – 160** | Reset Asserted | Khởi tạo toàn bộ tín hiệu harness về trạng thái idle. | Chuẩn |
| **160 – 1005** | Directory Init | 64 cycles xóa bảng thư mục Directory SRAM (`hpdcache_init_ready = 1`). | Chuẩn |
| **1055 – 1255** | Warmup Line `0x8000_3000` | Cold load Word 0, refill 8 beats, nạp line vào cache ở trạng thái Clean. | **PASS** |
| **1305 – 1375** | Scenario 1: Standard Hit RAW | Store `0x1122_3344_5566_7788` $\rightarrow$ Load nhận ngay giá trị mới tại 1375 ns. 0 memory write. | **PASS** |
| **1405 – 1445** | Scenario 2: Back-to-Back RAW | Lái Store và Load liên tiếp ở 2 cạnh clock liền kề mà không đợi store response. Load nhận `0xA1B2_C3D4_E5F6_0718`. | **PASS** |
| **1475 – 1525** | Scenario 3: Partial Byte RAW | Store bytes [5:2] = `0xDEADBEEF` (`be=8'h3C`). Load 64-bit kiểm tra: bytes [1:0] và [7:6] được bảo toàn nguyên vẹn. | **PASS** |
| **1545 – 1675** | Scenario 4: Multi-Store Overwrite | 3 lần Store liên tiếp (Word đầy đủ $\rightarrow$ 4B thấp $\rightarrow$ byte 7). Load nhận giá trị ghép: `0x99AA_BBBB_1234_5678`. | **PASS** |
| **1725 – 2015** | Scenario 5: Cold Write-Allocate | Store `0x8000_7000` (miss) $\rightarrow$ DUT phát memory read refill 8 beats $\rightarrow$ Store commit $\rightarrow$ Load Word 0 và Word 1 đều HIT. | **PASS** |
| **2115** | Scoreboard & Test End | `req=14, rsp=14, load_checked=7, errors=0`. Kết thúc mô phỏng. | **PASS** |

---

## 4. Bằng Chứng Mô Phỏng Trên QuestaSim 2023.3

```text
# =======================================================
#    DC-004 TEST START: Read-After-Write (RAW) Hazard    
# =======================================================
# [STEP 1] Applying reset and waiting for directory initialization...
# [CHECK PASS @ 1005000 ns] Cache directory init complete
# 
# [WARMUP] Bringing line 0x8000_3000 into cache via Cold Load Word 0...
# [BUS_MON @ 1055000 ns] MEM_READ_REQ: Addr=0x80003000, Len=7, Id=0x0
# ...
# =======================================================
# [SCENARIO 1] Standard RAW on Cache Hit (0x8000_3000)
# =======================================================
# --> Step 1.1: Store new value 0x1122334455667788 to 0x80003000...
# [BUS_MON @ 1325000 ns] CORE_RSP: Port=0, TID=1, Data=0x25a5300080006a5a
# [CHECK PASS @ 1325000 ns] Store response TID matches 1
# --> Step 1.2: Load immediately from 0x80003000 (RAW verification)...
# [BUS_MON @ 1355000 ns] CORE_RSP: Port=0, TID=2, Data=0x1122334455667788
# [CHECK PASS @ 1375000 ns] Scenario 1 RAW PASS: got 0x1122334455667788 (matches written value)
# [CHECK PASS @ 1375000 ns] Scenario 1: Verified Load did NOT return stale memory data
# [CHECK PASS @ 1375000 ns] Scenario 1: In WB mode, Store Hit issued 0 memory write requests
# [CHECK PASS @ 1375000 ns] Scenario 1: Memory read requests strictly unchanged at 1
# ...
# =======================================================
# [SCENARIO 2] Back-to-Back Pipelined RAW (0x8000_3008)
# =======================================================
# --> Step 2.1: Driving Store and Load back-to-back without idle cycles...
# [CHECK PASS @ 1445000 ns] Scenario 2 B2B RAW PASS: got 0xa1b2c3d4e5f60718
# ...
# =======================================================
# [SCENARIO 5] RAW on Cold Line (Write Miss / Write-Allocate)
# =======================================================
# --> Step 5.1: Cold Store to unallocated line 0x80007000...
# [BUS_MON @ 1725000 ns] MEM_READ_REQ: Addr=0x80007000, Len=7, Id=0x0
# [BUS_MON @ 1835000 ns] MEM_READ_RESP: Data=0x25a5703880002a62, Last=1, Id=0x0
# [CHECK PASS @ 1905000 ns] Scenario 5: Write allocate triggered memory refill (total rd_reqs=2)
# [CHECK PASS @ 1905000 ns] Scenario 5: Total refill beats = 16 (got 16)
# --> Step 5.2: Load immediately from written word 0x80007000...
# [BUS_MON @ 1945000 ns] CORE_RSP: Port=0, TID=1, Data=0xcafef00dfeedcafe
# [CHECK PASS @ 1965000 ns] Scenario 5 Cold Store RAW PASS: got 0xcafef00dfeedcafe
# ...
# =======================================================
# [SCENARIO 6] Scoreboard Final Check for DC-004
# =======================================================
# [DC-004] req=14 rsp=14 load_checked=7 errors=0
# [CHECK PASS @ 2115000 ns] Scoreboard reported 0 errors (got 0)
# 
# =======================================================
#    DC-004 TEST EXECUTION SUMMARY                       
# =======================================================
#  - Scenario 1 (Hit RAW Same Word)             : PASS
#  - Scenario 2 (Back-to-Back Pipelined RAW)    : PASS
#  - Scenario 3 (Partial Byte-Enables RAW)      : PASS
#  - Scenario 4 (Multi-Store Overwrite RAW)     : PASS
#  - Scenario 5 (Cold Line Write-Allocate RAW)  : PASS
#  - Total CPU Transactions Completed           : req=14, rsp=14
#  - Total Load Verifications Checked           : 7
#  - Scoreboard Data Integrity Check            : PASS (0 errors)
# =======================================================
# >>> ALL DC-004 CHECKS PASSED SUCCESSFULLY! <<<
```
