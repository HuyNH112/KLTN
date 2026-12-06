# DC-R02: Chốt cấu hình 8 KB và package typedef duy nhất cho HPDcache native

Ngày thực hiện: 04/11/2026.

## Kết quả

Đã tạo [`C:/KLTN/work/tb/dcache/dcache_tb_pkg.sv`](file:///c:/KLTN/work/tb/dcache/dcache_tb_pkg.sv) làm **nguồn định nghĩa duy nhất (Single Source of Truth)** cho:
1. `HPDcacheUserCfg` (`hpdcache_user_cfg_t`) và `Cfg` (`hpdcache_cfg_t = hpdcacheBuildConfig(HPDcacheUserCfg)`).
2. Toàn bộ 19 type parameter của `hpdcache` cùng `hpdcache_nline_t`, khớp trực tiếp với [`dcache_native_dut.svh`](file:///c:/KLTN/work/tb/dcache/dcache_native_dut.svh) ở `DC-R01`.
3. Các hằng số kiến trúc (`DCACHE_LINE_BYTES = 64`, `DCACHE_CAPACITY_BYTES = 8192`, `DCACHE_REFILL_BEATS = 8`, `REQ_PORT_DEMAND = 0`, `REQ_PORT_PREFETCH = 1`) và hàm tách địa chỉ 32-bit (`addr_to_tag`, `addr_to_req_offset`, `addr_to_nline`).

Đã kiểm chứng biên dịch và elaborate thực tế bằng Questa (`vlog` + `vsim -c`) với [`dcache_native_dut.svh`](file:///c:/KLTN/work/tb/dcache/dcache_native_dut.svh) và toàn bộ cây RTL `hpdcache` (bật đầy đủ assertion, không define `HPDCACHE_ASSERT_OFF`): **0 Error, 0 Warning**.

---

## 1. Bảng tham số `HPDcacheUserCfg` (`Verified`)

| Tham số | Giá trị cũ (`cv32e40p_dcache_wrapper.sv`) | Giá trị chốt (`dcache_tb_pkg.sv`) | Đơn vị | Lý do kỹ thuật & mục liên quan |
| :--- | :---: | :---: | :---: | :--- |
| `nRequesters` | `1` | **`2`** | port | Port 0 cho CPU demand (`SID=0`), Port 1 dự phòng cho Domino PF (`SID=1`, giữ `valid=0` ở baseline) |
| `paWidth` | `32` | **`32`** | bit | Địa chỉ vật lý 32-bit của hệ CV32E40P (`specs.md` Mục 3.1) |
| `wordWidth` | `64` | **`64`** | bit | Độ rộng word nội bộ của HPDcache |
| `sets` | `64` | **`64`** | set | Giữ nguyên 64 set (`specs.md` Mục 3.1, `DC-R02`) |
| `ways` | `2` | **`2`** | way | Giữ nguyên 2-way set-associative (`specs.md` Mục 3.1, `DC-R02`) |
| `clWords` | `8` | **`8`** | word | `8 × 64 bit = 512 bit = 64 byte/line` $\rightarrow$ **`64 × 2 × 64 = 8192 byte (8 KB)`** |
| `reqWords` | `8` (512b) | **`1`** (64b) | word | Giảm request data channel từ 512b xuống 64b để thỏa `memDataWidth >= reqDataWidth` (`DC-R03`) |
| `reqTransIdWidth` | `2` | **`2`** | bit | 2-bit Transaction ID (`tid`) |
| `reqSrcIdWidth` | `1` | **`1`** | bit | 1-bit Source ID (`sid`: `1'b0` cho port 0, `1'b1` cho port 1) |
| `victimSel` | `1` | **`HPDCACHE_VICTIM_PLRU`** | enum | Chính sách thay thế PLRU (`specs.md` Mục 3.1) |
| `dataWaysPerRamWord` | `2` | **`2`** | way | Gộp 2 way trên mỗi từ SRAM (`Y_CUTS = 2/2 = 1`) |
| `dataSetsPerRam` | `16` | **`64`** | set | Đồng bộ với `sets = 64` |
| `dataRamByteEnable` | `1` | **`1'b1`** | bit | Dùng SRAM write byte-enable (`hpdcache_sram_wbyteenable`) |
| `accessWords` | `8` | **`1`** | word | Đồng bộ array access width = 64 bit (`reqWords <= accessWords <= clWords`, `DC-R03`) |
| `mshrSets` | `16` | **`2`** | set | Giảm từ 16 xuống 2 set (`DC-R04`) |
| `mshrWays` | `4` | **`2`** | way | `2 set × 2 way = 4 MSHR entries` $\le 2^4 - 1 = 15$ (`DC-R04`) |
| `mshrWaysPerRamWord` | `2` | **`2`** | way | Đồng bộ geometry với `mshrWays = 2` (`DC-R04`) |
| `mshrSetsPerRam` | `8` | **`2`** | set | Đồng bộ geometry với `mshrSets = 2` (`DC-R04`) |
| `mshrRamByteEnable` | `1` | **`1'b1`** | bit | Dùng byte-enable cho MSHR SRAM |
| `mshrUseRegbank` | `0` | **`1'b0`** | bit | Dùng SRAM macro (`hpdcache_sram_wbyteenable`) |
| `cbufEntries` | `4` | **`4`** | entry | 4 entry cho coalesce buffer |
| `refillCoreRspFeedthrough` | `1` | **`1'b1`** | bit | Cho phép feedthrough response từ refill |
| `refillFifoDepth` | `2` | **`2`** | entry | Độ sâu FIFO refill = 2 |
| `wbufDirEntries` | `16` | **`4`** | entry | Giảm từ 16 xuống 4 để thỏa `2^(memIdWidth-1) = 8 >= 4` (`DC-R05`) |
| `wbufDataEntries` | `16` | **`4`** | entry | Đồng bộ 4 data entry trong Write Buffer (`DC-R05`) |
| `wbufWords` | `8` | **`1`** | word | `wbufDataWidth = reqDataWidth * wbufWords = 64 * 1 = 64 bit <= memDataWidth (64)` (`DC-R05`) |
| `wbufTimecntWidth` | `8` | **`8`** | bit | 8-bit timer counter cho Write Buffer (`wbuf_timecnt_t`) |
| `rtabEntries` | `16` | **`4`** | entry | 4 entry cho Replay Table (`RTAB`) |
| `flushEntries` | `8` | **`2`** | entry | Giảm từ 8 xuống 2 để thỏa `2^(memIdWidth-1) = 8 >= flushEntries + 1 = 3` (`DC-R06`) |
| `flushFifoDepth` | `4` | **`4`** | entry | Độ sâu FIFO flush = 4 |
| `memAddrWidth` | `32` | **`32`** | bit | Địa chỉ bộ nhớ 32-bit |
| `memIdWidth` | `4` | **`4`** | bit | 4-bit Memory ID (`DC-R04`, `DC-R05`, `DC-R06`) |
| `memDataWidth` | `256` | **`64`** | bit | 64-bit memory bus (8 beat × 64-bit cho mỗi cache line 64B, `DC-R03`) |
| `wtEn` | `1` | **`1'b1`** | bit | Hỗ trợ khả năng Write-Through (`DC-R05`) |
| `wbEn` | `1` | **`1'b1`** | bit | Hỗ trợ khả năng Write-Back (`DC-R06`) |
| `lowLatency` | `1` | **`1'b1`** | bit | Load hit 1 chu kỳ |
| `eccEn` | `0` | **`1'b0`** | bit | Tắt ECC cho baseline (`DC-R08`) |
| `eccScrubberEn` | `0` | **`1'b0`** | bit | Tắt ECC Scrubber cho baseline (`DC-R08`) |

---

## 2. Các tham số dẫn xuất trong `Cfg = hpdcacheBuildConfig(HPDcacheUserCfg)` (`Verified`)

| Trường trong `Cfg` | Công thức trong `hpdcache_pkg.sv` | Giá trị | Ý nghĩa |
| :--- | :--- | :---: | :--- |
| `Cfg.clWidth` | `clWords * wordWidth = 8 * 64` | **`512`** | Độ rộng cache line (512 bit = 64 byte) |
| `Cfg.clOffsetWidth` | `$clog2(clWidth / 8) = $clog2(64)` | **`6`** | Số bit byte-offset trong line (`addr[5:0]`) |
| `Cfg.clWordIdxWidth` | `$clog2(clWords) = $clog2(8)` | **`3`** | Số bit chỉ số word 64-bit trong line (`addr[5:3]`) |
| `Cfg.wordByteIdxWidth` | `$clog2(wordWidth / 8) = $clog2(8)` | **`3`** | Số bit byte-offset trong 1 word 64-bit (`addr[2:0]`) |
| `Cfg.wayIndexWidth` | `$clog2(ways) = $clog2(2)` | **`1`** | Số bit chỉ số way (2 ways) |
| `Cfg.setWidth` | `$clog2(sets) = $clog2(64)` | **`6`** | Số bit chỉ số set (`addr[11:6]`) |
| `Cfg.nlineWidth` | `paWidth - clOffsetWidth = 32 - 6` | **`26`** | Độ rộng địa chỉ dòng cache (`addr[31:6]`) |
| `Cfg.tagWidth` | `nlineWidth - setWidth = 26 - 6` | **`20`** | Độ rộng Tag (`addr[31:12]`, sửa lỗi 19-bit cũ ở wrapper) |
| `Cfg.reqWordIdxWidth` | `$clog2(reqWords) = $clog2(1)` | **`0`** | Chỉ số word trong 1 request |
| `Cfg.reqOffsetWidth` | `paWidth - tagWidth = 32 - 20` | **`12`** | Độ rộng `addr_offset` trong `hpdcache_req_t` (`addr[11:0]`) |
| `Cfg.reqDataWidth` | `reqWords * wordWidth = 1 * 64` | **`64`** | Độ rộng dữ liệu mỗi request (64 bit) |
| `Cfg.reqDataBytes` | `reqDataWidth / 8` | **`8`** | Số byte mỗi request (8 byte) |
| `Cfg.mshrSetWidth` | `$clog2(mshrSets) = $clog2(2)` | **`1`** | Số bit set của MSHR |
| `Cfg.mshrWayWidth` | `$clog2(mshrWays) = $clog2(2)` | **`1`** | Số bit way của MSHR |
| `Cfg.cbufEntryWidth` | `$clog2(cbufEntries) = $clog2(4)` | **`2`** | Số bit chỉ số Coalesce Buffer |
| `Cfg.wbufDataWidth` | `reqDataWidth * wbufWords = 64 * 1` | **`64`** | Độ rộng dữ liệu mỗi entry Write Buffer (64 bit) |
| `Cfg.wbufDirPtrWidth` | `$clog2(wbufDirEntries) = $clog2(4)` | **`2`** | Số bit con trỏ directory Write Buffer |
| `Cfg.wbufDataPtrWidth` | `$clog2(wbufDataEntries) = $clog2(4)` | **`2`** | Số bit con trỏ data Write Buffer |
| `Cfg.accessWidth` | `accessWords * wordWidth = 1 * 64` | **`64`** | Độ rộng truy cập mảng Data SRAM (64 bit) |
| `Cfg.accessBytes` | `accessWidth / 8` | **`8`** | Số byte truy cập mảng Data SRAM (8 byte) |

---

## 3. Kiểm tra 12 Assertion cấu hình trong `hpdcache.sv:1291-1331` (`Verified`)

| # | Tên Assertion trong `hpdcache.sv` | Điều kiện hợp lệ | Giá trị thực tế với `Cfg` | Kết quả |
| :---: | :--- | :--- | :--- | :---: |
| 1 | `gen_word_width_assertion` | `wordWidth inside {32, 64}` | `64 inside {32, 64}` | **Đạt** |
| 2 | `gen_req_data_width_assertion` | `reqWords <= accessWords` | `1 <= 1` | **Đạt** |
| 3 | `gen_access_width_assertion` | `accessWords <= clWords` | `1 <= 8` | **Đạt** |
| 4 | `gen_cacheline_words_assertion` | `clWords > 1` | `8 > 1` | **Đạt** |
| 5 | `gen_cacheline_mem_data_assertion` | `clWidth >= memDataWidth` | `512 >= 64` | **Đạt** |
| 6 | `gen_mem_data_width_assertion` | `memDataWidth >= reqDataWidth` | `64 >= 64` (`DC-R03`) | **Đạt** |
| 7 | `gen_mem_id_mshr_width_assertion` | `2^memIdWidth - 1 >= mshrWays * mshrSets` | `15 >= 2 * 2 = 4` (`DC-R04`) | **Đạt** |
| 8 | `gen_mem_id_wbuf_width_assertion` | `!wtEn \|\| (2^(memIdWidth-1) >= wbufDirEntries)` | `8 >= 4` (`DC-R05`) | **Đạt** |
| 9 | `gen_mem_data_wbuf_width_assertion` | `!wtEn \|\| (wbufDataWidth <= memDataWidth)` | `64 <= 64` (`DC-R05`) | **Đạt** |
| 10 | `gen_mem_id_flush_width_assertion` | `!wbEn \|\| (2^(memIdWidth-1) >= flushEntries + 1)` | `8 >= 2 + 1 = 3` (`DC-R06`) | **Đạt** |
| 11 | `gen_write_policy_assertion` | `wtEn \|\| wbEn` | `1'b1 \|\| 1'b1` | **Đạt** |
| 12 | `gen_latency_and_ecc_assertion` | `lowLatency \|\| !eccEn` | `1'b1 \|\| !1'b0` | **Đạt** |

---

## 4. Cách sử dụng với `dcache_native_dut.svh`

```systemverilog
module tb_dcache_smoke;
    timeunit 1ns;
    timeprecision 1ps;

    import hpdcache_pkg::*;
    import dcache_tb_pkg::*;

    `include "dcache_native_dut.svh"
    // ...
endmodule
```

* Lưu ý khi biên dịch bằng Questa (`vlog`/`vsim`): cần truyền cờ `-svinputport=relaxed` (và tùy chọn `-suppress 13314`) do RTL `hpdcache` sử dụng các port kiểu unpacked array / struct typedef.
* File tóm tắt JSON và mã băm SHA-256 được lưu tại: [`C:/KLTN/outputs/dc_r02_20261104/dcache_cfg_summary.json`](file:///c:/KLTN/outputs/dc_r02_20261104/dcache_cfg_summary.json).
