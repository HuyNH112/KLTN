# DC-R07: filelist chuc nang, chi SRAM behavioral

Ngay: 04/11/2026.

## Ket qua
* Filelist: `dcache_rtl.f` (57 file, thu tu compile dung, gom `dcache_tb_pkg.sv`). Dung `vlog -sv -svinputport=relaxed -suppress 13314 -f dcache_rtl.f <tb>.sv`.
* `common/macros/blackbox/*` (6 file, module rong `(* black_box *)` trung ten) KHONG co trong filelist; `macros/behav/*` (6 file, gom 3 ban ECC) duoc chon.
* ECC tat (eccEn=0); cac module `prim_secded_*` va bien the SRAM ECC van compile de `hpdcache_sram*` wrapper resolve du.
* Compile: 0 Error, 0 Warning. Khong co file thieu, khong redefinition.
* `tb_dc_r07_sram_check.sv`: dung `hpdcache_sram_wbyteenable_1rw` (module duy nhat trong thu vien, cung ban DUT dung), ghi 64b roi ghi byte-enable 0x01, doc lai = a5a51234deadbecc (PASS, 72 ns).

## Ranh gioi
Day la bang chung chon dung SRAM co hanh vi doc/ghi, chua phai simulation PASS cua DC-001. Chua kiem tra SRAM trong hierarchy `u_dcache` trong luc chay (se thay khi chay smoke DC-001).
