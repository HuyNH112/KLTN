# DC-R08: Rà soát phụ thuộc ECC (`utils/ecc`) và nhánh biên dịch `eccEn = 0`

Ngày thực hiện: 04/11/2026.

## 1. Kết quả

* **Cấu hình Baseline (`dcache_tb_pkg.sv`):** `eccEn = 1'b0`, `eccScrubberEn = 1'b0` (`Verified`).
* **Include Path & Dependency trong [`dcache_rtl.f`](file:///c:/KLTN/work/tb/dcache/dcache_rtl.f):**
  * Khai báo `+incdir+C:/KLTN/work/rtl/dcache/utils/ecc` để giải quyết `` `include "prim_secded_inc.svh" `` trong 3 file `common/macros/behav/hpdcache_sram*_ecc_1rw.sv`.
  * Biên dịch [`prim_secded_pkg.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_pkg.sv) và 8 module encoder/decoder Hsiao (`prim_secded_{36_29,39_32,55_48,72_64}_{enc,dec}.sv`) trước các file SRAM macro.
  * **Không** biên dịch file `cv32e40p/vendor/pulp_platform_common_cells/src/ecc_pkg.sv` (package đó thuộc PULP common cells, không được HPDcache sử dụng).
* **Kiểm chứng Elaborate thực tế (`vsim -c -voptargs="+acc"`):**
  * Với `Cfg.u.eccEn = 1'b0`, toàn bộ 4 instance SRAM bên trong `u_dcache` (`gen_dir_sram[0]`, `gen_dir_sram[1]`, `gen_data_sram_row[0]/gen_data_sram_col[0]`, `mshr_mem`) đều đi vào nhánh `gen_sram` (không ECC).
  * Trong `hpdcache_memctrl.sv`, các nhánh `gen_noecc_data_err`, `gen_data_req_write_noecc`, `gen_err_rdata_noecc` được chọn; **không có bất kỳ instance `hpdcache_sram*_ecc_1rw` hay `prim_secded_*` nào sinh ra bên trong `u_dcache`**.

---

## 2. Sơ đồ phụ thuộc `utils/ecc` trong cây RTL HPDcache (`Verified`)

| Tầng RTL | File nguồn | Phụ thuộc khi `ECC_EN = 0` (Baseline) | Phụ thuộc khi `ECC_EN = 1` |
| :--- | :--- | :--- | :--- |
| **1. HPDcache Memory Control & MSHR** | [`hpdcache_memctrl.sv`](file:///c:/KLTN/work/rtl/dcache/hpdcache_memctrl.sv)<br>[`hpdcache_mshr.sv`](file:///c:/KLTN/work/rtl/dcache/hpdcache_mshr.sv) | Gọi `hpdcache_sram` và `hpdcache_sram_wbyteenable` với `.ECC_EN(HPDcacheCfg.u.eccEn)` = `1'b0`. Chọn nhánh `gen_noecc_data_err`, `gen_data_req_write_noecc`, `gen_err_rdata_noecc`. | Chọn nhánh `gen_ecc_data_err`, `gen_data_req_write_ecc`, `gen_err_rdata_ecc`. |
| **2. SRAM Wrappers** | [`hpdcache_sram.sv`](file:///c:/KLTN/work/rtl/dcache/common/hpdcache_sram.sv)<br>[`hpdcache_sram_wbyteenable.sv`](file:///c:/KLTN/work/rtl/dcache/common/hpdcache_sram_wbyteenable.sv)<br>[`hpdcache_sram_wmask.sv`](file:///c:/KLTN/work/rtl/dcache/common/hpdcache_sram_wmask.sv) | Nhánh `else begin : gen_sram` $\rightarrow$ gọi `hpdcache_sram_1rw`, `hpdcache_sram_wbyteenable_1rw`, `hpdcache_sram_wmask_1rw`. Gán `err_cor_o = '0`, `err_unc_o = '0`. | Nhánh `if (ECC_EN) begin : gen_sram_ecc` $\rightarrow$ gọi `hpdcache_sram*_ecc_1rw`. |
| **3. Behavioral ECC SRAM Macros** | [`hpdcache_sram_ecc_1rw.sv`](file:///c:/KLTN/work/rtl/dcache/common/macros/behav/hpdcache_sram_ecc_1rw.sv)<br>[`hpdcache_sram_wbyteenable_ecc_1rw.sv`](file:///c:/KLTN/work/rtl/dcache/common/macros/behav/hpdcache_sram_wbyteenable_ecc_1rw.sv)<br>[`hpdcache_sram_wmask_ecc_1rw.sv`](file:///c:/KLTN/work/rtl/dcache/common/macros/behav/hpdcache_sram_wmask_ecc_1rw.sv) | Không được instantiate trong `u_dcache`, nhưng khi có mặt trong `dcache_rtl.f` cần `+incdir+.../utils/ecc`, `prim_secded_pkg.sv` và `prim_secded_*_{enc,dec}.sv` để `vlog` biên dịch sạch. | Gọi `` `SECDED_INST_ENC `` và `` `SECDED_INST_DEC `` theo `DATA_SIZE` (`29`, `32`, `48`, `64`). |
| **4. OpenTitan SECDED Primitives** | [`prim_secded_inc.svh`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_inc.svh)<br>[`prim_secded_pkg.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_pkg.sv)<br>`prim_secded_{36_29,39_32,55_48,72_64}_{enc,dec}.sv` | Chỉ biên dịch vào thư viện `work`, không nằm trong hierarchy `u_dcache` sau khi elaborate. | Được instantiate bên trong `gen_ecc_enc_dec` của `hpdcache_sram*_ecc_1rw`. |

---

## 3. Kiểm chứng Hierarchy thực tế của `u_dcache` khi `eccEn = 0` (`Verified`)

Kết quả truy vấn `find instances -r /tb_dc_r07_sram_check/u_dcache/*` và `find blocks -r /tb_dc_r07_sram_check/u_dcache/*` trên Questa 2023.3:

| Đường dẫn Instance / Generate Block trong `u_dcache` | Module / Nhánh được chọn | Trạng thái |
| :--- | :--- | :---: |
| `u_dcache/hpdcache_ctrl_i/hpdcache_memctrl_i/gen_dir_sram[0]/dir_sram/gen_sram/i_sram` | `hpdcache_sram_1rw` (Non-ECC Behavioral) | **Đạt** (`Verified`) |
| `u_dcache/hpdcache_ctrl_i/hpdcache_memctrl_i/gen_dir_sram[1]/dir_sram/gen_sram/i_sram` | `hpdcache_sram_1rw` (Non-ECC Behavioral) | **Đạt** (`Verified`) |
| `u_dcache/hpdcache_ctrl_i/hpdcache_memctrl_i/gen_data_sram_row[0]/gen_data_sram_col[0]/data_sram/gen_sram/ram_i` | `hpdcache_sram_wbyteenable_1rw` (Non-ECC Behavioral) | **Đạt** (`Verified`) |
| `u_dcache/hpdcache_miss_handler_i/hpdcache_mshr_i/gen_mshr_wbyteenable/gen_mshr_sram/mshr_mem/gen_sram/ram_i` | `hpdcache_sram_wbyteenable_1rw` (Non-ECC Behavioral) | **Đạt** (`Verified`) |
| `u_dcache/hpdcache_ctrl_i/hpdcache_memctrl_i/gen_noecc_data_err` | Nhánh tắt ECC cho lỗi đọc Data SRAM | **Đạt** (`Verified`) |
| `u_dcache/hpdcache_ctrl_i/hpdcache_memctrl_i/gen_data_req_write_noecc` | Nhánh tắt ECC cho ghi Data SRAM | **Đạt** (`Verified`) |
| `u_dcache/hpdcache_ctrl_i/hpdcache_memctrl_i/gen_err_rdata_noecc` | Nhánh tắt ECC cho đường đọc dữ liệu lỗi | **Đạt** (`Verified`) |

---

## 4. Danh sách 10 file trong `rtl/dcache/utils/ecc` và mã băm SHA-256 (`Verified`)

| STT | File | Vai trò | SHA-256 |
| :---: | :--- | :--- | :--- |
| 1 | [`prim_secded_inc.svh`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_inc.svh) | Macro `SECDED_INST_ENC` / `SECDED_INST_DEC` (cần `+incdir+.../utils/ecc`) | `EC253C14180E29C35D43CAC4D13B30682683EE38F09D0E415D6EA10EABBF1D53` |
| 2 | [`prim_secded_pkg.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_pkg.sv) | Package hàm `get_synd_width`, `get_full_width`, `is_width_valid` | `5EC03842914CD31ACBFBFA1526DBC1B64F4296521AB04308553D6F6350EC8E0C` |
| 3 | [`prim_secded_36_29_enc.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_36_29_enc.sv) | Encoder Hsiao (36, 29) | `4E2053FAD666E029EC99E19395A89D6828E0D86DB385767418FBB6DBE44ECCA0` |
| 4 | [`prim_secded_36_29_dec.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_36_29_dec.sv) | Decoder Hsiao (36, 29) | `0C3FB5221A5BCB645E3CA23A552136C14257E29FDF3B2CC2344576B49825B78B` |
| 5 | [`prim_secded_39_32_enc.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_39_32_enc.sv) | Encoder Hsiao (39, 32) | `31B80E9AEFE5CC6DF99FE7134A39C417809536B29DE6892E6382A9EC3374B4C7` |
| 6 | [`prim_secded_39_32_dec.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_39_32_dec.sv) | Decoder Hsiao (39, 32) | `13CBE5FDAC6EFEBA3E92CBDDC5C77EFA68477996C616984D87F7ABE438C2C61E` |
| 7 | [`prim_secded_55_48_enc.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_55_48_enc.sv) | Encoder Hsiao (55, 48) | `B1EB2F2AD4936F7C28B8952C8139B3D0FD48EC7EA2546AFE9774D3A543BDCFC1` |
| 8 | [`prim_secded_55_48_dec.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_55_48_dec.sv) | Decoder Hsiao (55, 48) | `388AEF13F5C3DA74332130FC78DCEF9466A997E504CA04B1117B65961FEF6F76` |
| 9 | [`prim_secded_72_64_enc.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_72_64_enc.sv) | Encoder Hsiao (72, 64) | `71C2C5924CF277FD978AB40CCC5EEC939F609894DDF8ADB3F81144BAAA774755` |
| 10 | [`prim_secded_72_64_dec.sv`](file:///c:/KLTN/work/rtl/dcache/utils/ecc/prim_secded_72_64_dec.sv) | Decoder Hsiao (72, 64) | `B706646195E58396CFF43B5256F25A474A180EA18EB483499CB85C649F5EE532` |

## 5. Ranh giới kết quả

* Điều kiện hoàn thành của `DC-R08` (*"Compile không thiếu include/kiểu/module ở nhánh đang dùng"*) đã đạt (`Verified`).
* Đây là bước xác nhận dependency biên dịch/elaboration với `eccEn = 0`, chưa phải kết quả simulation PASS của `DC-001`.
