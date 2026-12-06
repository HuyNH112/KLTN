# DC-R01: chốt DUT DCache cho harness native

Ngày thực hiện: 02/11/2026.

## Kết quả

Chọn module `hpdcache` trong
`C:/KLTN/work/rtl/dcache/hpdcache.sv` làm DUT thực.
Lõi đã có RTL. DC-R01 không yêu cầu viết lại logic cache.

Đã tạo `dcache_native_dut.svh`: khai báo tín hiệu và instantiate trực tiếp
`hpdcache`, nối đủ 57 port và 19 type parameter theo đúng source hiện tại.
Tên instance là `u_dcache`. File này là scaffold để dùng trong testbench sau khi
có package cấu hình/typedef ở DC-R02, chưa phải testbench chạy độc lập.

## Đường kiểm thử được chọn

```text
Requester BFM port 0 ------+
                          +--> hpdcache u_dcache --> memory model native
Port 1 giữ valid = 0 ------+
```

Requester 0 dành cho demand. Requester 1 dự kiến dành cho Domino ở bước sau.
Số requester thực tế sẽ được xác định trong Cfg tại DC-R02. Cấu hình 2 requester
giữ port 1 idle cho baseline giúp so sánh bật/tắt Domino về sau.

Không dùng wrapper CPU hiện có làm DUT cho bước native này. Wrapper gọi
`hpdcache_wrapper` và `cv32e40p_to_hpdcache_adapter` chưa có trong work/rtl.
`obi_to_hpdcache_adapter.sv` hiện trả response echo theo countdown, chưa dùng
response cache thật. Top hệ thống `cv32e40p_with_cache.sv` còn dùng các port l1_*
không thuộc interface của hpdcache hiện tại.

## Hợp đồng interface cho testbench

| Nhóm | Port và quy tắc |
|---|---|
| Clock/reset | clk_i, rst_ni. Reset active-low bất đồng bộ. Testbench dự kiến clock 12,5 ns. |
| Request | core_req_valid_i[k], core_req_ready_o[k], core_req_i[k]. Chỉ nhận tại cạnh valid && ready. |
| SID/TID | sid bằng index requester. tid được giữ để đối chiếu response. |
| Physical request | Với phys_indexed=1, addr_tag và PMA nằm trong request struct. Không dùng một tag riêng cố định sai chiều rộng. |
| Phase phụ | core_req_abort_i/tag_i/pma_i vẫn được nối. Ban đầu dùng physical request, không abort; các input không được để X/Z. |
| Response | core_rsp_valid_o[k], core_rsp_o[k]. Không có response-ready. need_rsp=1 yêu cầu đúng một response. |
| Read memory | mem_req_read_valid_o/ready_i + mem_req_read_o; phản hồi valid_i/ready_o + mem_resp_read_i. |
| Write memory | Address/request và write data là các kênh riêng; write response có ID/error. Memory model phải xử lý đúng dù smoke đầu chỉ đọc. |
| Invalidation | Smoke đầu không kích invalidation. Drive mem_resp_read_inval_i=0 và nline_i=0. |
| Runtime config | Nối đủ cfg_* có giá trị xác định, policy chốt ở bước cấu hình. Không giả ready khi cache chưa sẵn sàng. |
| Monitoring | Có các output read/write miss, prefetch, stall, rollback và wbuf_empty. Thu nhận trong harness; không dùng event miss thay cho CPU response. |

Kiểu request/response và memory structs phải lấy từ
`C:/KLTN/work/rtl/dcache/include/hpdcache_typedef.svh` và
`C:/KLTN/work/rtl/dcache/hpdcache_pkg.sv`.

## Cách dùng scaffold sau DC-R02

Include file bên trong module testbench, sau các import/package cấu hình:

```systemverilog
module tb_dcache_smoke;
  // timeunit/timeprecision, import hpdcache_pkg và package cấu hình ở DC-R02
  // Package đó cung cấp Cfg, wbuf_timecnt_t và các hpdcache_* typedef.
  `include "dcache_native_dut.svh"
  // Clock/reset, runtime cfg, requester BFM, memory model và scoreboard bổ sung sau.
endmodule
```

Không thêm .svh này như một compilation unit riêng trong project Questa.
Không compile/elaborate chỉ hpdcache với HPDcacheCfg='0 và các type mặc định
logic: đó là giá trị mặc định chưa được cấu hình, không phải DUT 8 KB hợp lệ.

## Các khối có sẵn trong đường DUT

Lõi dùng requester arbiter, controller/memory control, miss handler/MSHR,
write buffer, uncached handler, CMO, flush handler, memory request arbiters và
các utility/SRAM. Những file này sẽ được chọn thành filelist chức năng ở DC-R07/
DC-R14. SRAM behavioral và blackbox trùng tên phải được chọn một biến thể.

## Trạng thái và bước kế tiếp

* Đã xác định DUT thật, interface native và tạo điểm instantiate đủ port.
* Chưa compile, elaborate hoặc mô phỏng harness.
* Không ghi DCache PASS. Điều kiện của hàng DC-R01 về hoạt động thực vẫn cần
  bằng chứng elaborate và scoreboard sau khi hoàn tất các prerequisite.
* Bước tiếp theo: DC-R02, tạo nguồn cấu hình/typedef duy nhất, giữ
  64 set x 2 way x 64 byte = 8192 byte, đồng thời giải quyết các ràng buộc
  request/memory width, MSHR/ID, write-buffer và flush đã được ghi trong bảng.

Đối chiếu interface/hash source:
`C:/KLTN/outputs/dc_r01_20261102/native_dut_interface.json`.
