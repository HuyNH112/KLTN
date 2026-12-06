# Thiết kế và Tích hợp Bộ nhớ đệm L1 cho Bộ vi xử lý RISC-V CV32E40P

**Khóa luận Tốt nghiệp Cử nhân — Ngành Kỹ thuật Điện tử - Viễn thông (Chuyên ngành Điện tử)**  
Trường Đại học Khoa học Tự nhiên, ĐHQG-HCM  
- **Sinh viên thực hiện:** Nguyễn Hoàng Huy (MSSV: 22200074)
- **Người hướng dẫn khoa học:** ThS. Nguyễn Duy Mạnh Thi

---

## 1. Tóm tắt kiến trúc & kết quả chính

Hệ thống tích hợp phân hệ bộ nhớ đệm mức L1 (Harvard) vào lõi **RISC-V CV32E40P** (`RV32IMC + Zicsr`, không chỉnh sửa mã nguồn lõi):

| Hạng mục | Cấu hình / Kết quả đã kiểm chứng |
|---|---|
| **L1 I-Cache** | 8 KB, 2-way set-associative, 64 sets, 64 B/line, PLRU, nạp cụm 8 nhịp AXI4, hỗ trợ xả an toàn giữa pha `REFILL` |
| **L1 D-Cache (HPDcache)** | 8 KB, 2-way, 64 sets, 64 B/line, PLRU, phi chặn (4 MSHR, 4 WBUF, 4 RTAB, 8 Refill FIFO), Write-Back mặc định + chuyển động Write-Through + MMIO uncached |
| **Cầu nối OBI–HPDcache** | 2-Slot ROB bảo toàn thứ tự phản hồi OBI + **Stage-0 Combinational Bypass** giúp giảm **29,74%** chu kỳ thực thi (`6.944 → 4.879` chu kỳ) |
| **Domino Prefetcher** | Tích hợp vào Port 1 HPDcache, `MHT-1`/`MHT-2` (1.024 mục/bảng, thẻ 16 bit), bậc 4; trên tải con trỏ độ trễ cao (`WL-3`) giảm trượt đọc từ `16 → 2` (**87,50%** miss coverage, **93,33%** accuracy), tăng tốc **1,26×** |
| **Giao diện L2 AXI4 Full** | 64-bit, 5-bit ID (MSB phân luồng I-Cache/D-Cache), hỗ trợ xen kẽ kênh `R` theo từng nhịp, kèm mô hình `axi4_bram_l2_slave.sv` (64 KB) |
| **Kiểm chứng UVM 1.1d + SVA** | **13/13** unit test I-Cache, **8/8** unit test D-Cache, **14/14** bài kiểm thử UVM 1.1d, **0** lỗi trên **21** khẳng định SVA, **61/61 (100,0%)** độ phủ chức năng, tương đương **100%** từng chu kỳ với mô hình **FPGA BRAM** (`integration_fpga_rtl.f`) |

---

## 2. Sơ đồ Kiến trúc Kiểm chứng (I-Cache, HPDcache + Domino & SoC UVM 1.1d)

### 2.1. L1 I-Cache Verification Architecture (`IC-001` – `IC-013`)
![L1 I-Cache Verification Architecture](docs/figures/tb_arch_icache.png)

### 2.2. L1 D-Cache (HPDcache + Domino) Verification Architecture (`DC-001` – `DC-008` & `WL-1` – `WL-4`)
![L1 D-Cache Verification Architecture](docs/figures/tb_arch_hpdcache.png)

### 2.3. SoC-Level UVM 1.1d + SVA Verification Architecture (`U1` – `U6`)
![SoC UVM Verification Architecture](docs/figures/tb_arch_uvm.png)

---

## 3. Cấu trúc thư mục

```text
.
├── docs/
│   ├── 2026 08 BC KL 22200074 ... .pdf       # Báo cáo khóa luận bản hoàn chỉnh (88 trang)
│   ├── 2026 08 BC KL 22200074 ... .docx      # Bản Word gốc (đồng bộ Mục lục/Hình/Bảng)
│   ├── specs.md                              # Đặc tả kỹ thuật hệ thống
│   ├── ICache_Testplan.xlsx                  # Kế hoạch kiểm thử đơn vị I-Cache
│   ├── HPdcache_testplan.xlsx                # Kế hoạch kiểm thử đơn vị D-Cache
│   ├── UVM_Testplan.xlsx                     # Kế hoạch kiểm thử hệ thống UVM 1.1d (U1–U6, 61/61 bins)
│   ├── KẾT QUẢ MÔ PHỎNG CÁC TESTCASE *.docx  # Báo cáo kết quả kiểm thử đơn vị
│   ├── figures/                              # Toàn bộ sơ đồ kiến trúc, biểu đồ & 9 ảnh waveform
│   └── reports/                              # Ghi chú thiết kế & kết quả Domino Prefetcher
├── rtl/
│   ├── cv32e40p/                             # Lõi RISC-V CV32E40P
│   ├── icache/                               # L1 I-Cache 8 KB (9 tệp RTL)
│   ├── dcache/                               # L1 D-Cache HPDcache 8 KB + Domino Prefetcher
│   └── integration/                          # cv32e40p_with_cache.sv, ROB adapter, L2 arbiter, BRAM L2
├── tb/
│   ├── icache/                               # 13 testbench đơn vị L1 I-Cache
│   ├── dcache/                               # 8 testbench đơn vị L1 D-Cache & báo cáo DC-001..008
│   └── integration/                          # Thư viện SVA (sva_obi_axi_protocol.sv), bind probe & programs/
└── uvm/
    ├── pkg/, if/, txn/, monitors/, env/      # Môi trường kiểm chứng UVM 1.1d (cv32_l1_env)
    ├── seq/, phase3_directed/, tests/, tb/   # 14 bài kiểm thử UVM (U1–U6)
    ├── run_uvm.do, run_u3..u6_*.ps1          # Kịch bản chạy QuestaSim 2023.3 & hồi quy tự động
    └── results/                              # Báo cáo độ phủ (61/61), hồi quy U4–U6 & CSV hiệu năng
```

---

## 4. Hướng dẫn chạy lại mô phỏng (QuestaSim 2023.3)

```powershell
# Chạy một bài kiểm thử UVM đơn lẻ (mặc định dùng integration_rtl.f)
vsim -c -do "set UVM_TESTNAME uvm_p3_icache_directed_test; do uvm/run_uvm.do"

# Chạy hồi quy tự động pha U4, U5 và đối chứng FPGA BRAM (U6)
powershell -ExecutionPolicy Bypass -File uvm/run_u4_regression.ps1
powershell -ExecutionPolicy Bypass -File uvm/run_u5_regression.ps1
powershell -ExecutionPolicy Bypass -File uvm/run_u6_fpga_crosscheck.ps1
```
