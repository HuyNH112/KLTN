# DC-R11 / DC-R12: Memory Model & Scoreboard

| Item | File | Status |
| :--- | :--- | :--- |
| DC-R11 memory model | `dcache_memory_model.svh` | Verified (Questa 2023.3) |
| DC-R12 scoreboard | `dcache_scoreboard.svh` | Verified (positive path only) |
| Check TB | `tb_dc_r11_r12_check.sv` | PASS, 0 Err / 0 Warn |

Run: `vlog -sv -svinputport=relaxed -suppress 13314 -f tb/dcache/dcache_rtl.f tb/dcache/tb_dc_r11_r12_check.sv` then `vsim -c -do "run -all; quit -f" work.tb_dc_r11_r12_check`

## Observed (Verified)
- Cold load 0x80001238: 1 read req (addr 0x80001200, len=7, INCR from line base), 8 beats, data == default pattern.
- Warm loads same line: 0 extra refill. Store hit then load returns 0xCAFEBABEDEADBEEF. Second line: 2nd refill.
- Scoreboard: req=6 rsp=6 load_checked=5 errors=0.

## FINDING: refillFifoDepth=2 deadlocks (Verified in simulation)
`hpdcache_miss_handler.sv:705-722`: refill meta is pushed only on the LAST beat and the refill FSM starts only when meta is present,
so the data FIFO must buffer the whole line (clWords=8 beats of 64-bit). With depth 2, `mem_resp_read_ready_o` dropped after 2 beats and
the core response never arrived. Fixed in TB config (`dcache_tb_pkg.sv`: refillFifoDepth 2 -> 8).
`rtl/dcache/cv32e40p_dcache_wrapper.sv:125` still has `refillFifoDepth: 2` (RTL untouched) -> Need decision before DC top integration (M3/M6).

## Limits
- Memory model: no atomics, no error injection, INCR refill assumed (matches observed).
- Scoreboard: port 0, LOAD/STORE <=8B only; negative (mutation) test not yet run.
