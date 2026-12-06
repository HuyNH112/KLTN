# IC-012: CPU executes a program through ICache

## Run in Questa 2023.3

```tcl
do C:/KLTN/work/tb/run_icache_cpu_integration.do
```

The script compiles the real CV32E40P core, its FF register file, simulation
clock gate, ICache and IC-012 in a separate library. No RISC-V toolchain is needed
to use the supplied image. No compilation/simulation was performed during file
creation; PASS requires a successful user run and evidence review.

## Topology and scope

* CPU instruction OBI -> actual `icache_top` -> 64-bit instruction memory model.
* CPU data OBI -> testbench signature memory (one response per accepted store).
* No DCache, AXI, Domino or full-system integration is claimed by this case.
* The existing `cv32e40p_with_cache.sv` is not compiled: its refill ports are
  tied off and instruction responses have multiple sources.
* No internal CPU/cache state is forced or written by the testbench.
* CPU fetches may be speculative. Every accepted fetch is checked against its
  image address; fetch count is not an instruction-retirement count.

## Program and expected result

`ic012_program.S` documents a program starting exactly at `0x100` (as implemented
by the local IF-stage boot PC). It initializes registers and jumps from the
`0x100` line to a loop in the `0x140` line. The loop adds integers 1 through 10.
The CPU then stores `55` (`0x37`) at `0x1000`, stores DONE=`1` at `0x1004`, and
executes WFI. A defensive self-loop follows WFI. Remaining image words are NOP.

`ic012_program.hex` contains 64 little-endian instruction words, with element 0
at byte address `0x100`. Within each 64-bit beat, the lower-addressed word is in
bits [31:0]. `ic012_program_map.txt` lists byte addresses and encodings.

The independent architectural expected signature is `10 * 11 / 2 = 55`.
The test fails on missing/wrong signature, DONE before signature, extra stores,
incorrect instruction data, unsolicited responses, bad refill order, partial
install, unknown controls, payload changes before grant, or watchdog expiry.

## Two independent runs

| Run | ACK wait edges per refill | Invalid response edges between beats 3 and 4 |
|---|---:|---:|
| 0 | 0 | 0 |
| 1 | 3 | 2 |

Reset is held for four cycles before each run. Clock is `clk_i`, period 12.5 ns;
reset is active-low `rst_ni`. Watchdog is 5000 cycles per run. WFI must put the
CPU to sleep, both buses must drain, and four guard cycles must pass. The
testbench does not mask requests to manufacture a drained bus. Required
coverage includes two program lines installed, repeated loop-target fetches,
hits and misses, exact ACK/gap counts and eight accepted beats per refill.

The log must contain two `SUBRUN_PASS` messages and one final `[IC-012] PASS`.
Request and hit counts are reported from actual handshakes, not predetermined.
Log: `C:/KLTN/work/tb/icache_cpu_integration.log`.
Waveform: `C:/KLTN/work/tb/icache_cpu_integration.wlf`.

## CPU port repairs needed for this harness

The local CPU RTL contained mismatches between declarations (`clk_i`, often
`rst_ni`) and child connections (`.clk`, `.rst_n`), as well as undeclared `clk`
references inside modules whose input was `clk_i`. Preparation normalized these
identifiers on the CPU dependencies used here. The core's internal gated clock
named `clk` is preserved; only its named child ports are corrected.

Changed file list: `ic012_cpu_port_changes.json`.
Original changed files: `ic012_original_cpu_rtl/` (preserved on regeneration).
Preparation source: `ic012_prepare_sources.py`; it generates the image and
copies the existing licensed simulation clock gate from
`C:/KLTN/main/cv32e40p-master/bhv/cv32e40p_sim_clock_gate.sv`.
The existing ICache RTL and the incomplete system integration module were not
modified by IC-012 preparation.

These repairs have been written but have not yet been compile-verified.
