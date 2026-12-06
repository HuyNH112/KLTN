# IC-013: full capacity, all sets/ways and PLRU

## Run

In Questa 2023.3 Transcript:

```tcl
do C:/KLTN/work/tb/run_icache_full_capacity_plru.do
```

Python must be on PATH (it is used for source/evidence hashes and CSV checks).
No RISC-V compiler is needed: this is a standalone ICache testcase.
The new testcase has not been compiled or simulated during file creation.

## Prerequisite gate

The script first verifies the fresh IC-001..IC-012 regression in
`C:/KLTN/outputs/icache_regression_20261026_153527`: PASS results, independent
waveform audit, presence of evidence, and matching current source hashes.
If RTL or an earlier testbench changed, the gate stops and requires a new
complete regression. It does not silently use an old PASS. For a newer regression
with the same evidence format, set `ic013_regression_dir` before running do.
`ic013_run_manifest.json` records prerequisites, configuration and source hashes.
The helper checks the hashes again after simulation. These are traceability
checks, not a cryptographically signed certification of the old regression.

## Configuration and address plan

* Actual `icache_top`, 8192 data bytes, 64 sets, 2 ways, 64-byte line.
* CPU request address [31:2], 32-bit response, one outstanding request.
* Refill is eight 64-bit beats, little-endian word packing.
* `clk_i` period 12.5 ns; asynchronous active-low `rst_ni`.
* `A(s)=0x10000+64*s`, `B(s)=A(s)+0x1000`, `C(s)=A(s)+0x2000`.
* `W(address)=0xA5000000 XOR (address>>2)`; every tested word is distinct.
* ACK is immediate and memory beats are continuous. Earlier tests cover stalls.

## Three phases

1. **Fill:** reset once; fetch A and B for every set. Expect 128 misses,
   128 installs, 128 refill ACKs and 1024 accepted beats. Every set must have two
   different resident lines. Invalid-way allocation must preserve existing data.
2. **Readback:** without any reset, read all 16 words of all A lines, then all B
   lines. Expect 2048 hits, correct data, two-cycle hit latency and no new memory
   request. The combined fill/readback epoch has 2176 requests/responses.
3. **PLRU sweep:** for every set, reset and run each sequence independently:
   direction 0 = A,B,A,C,A,C,B (C replaces B/way1);
   direction 1 = A,B,B,C,B,C,A (C replaces A/way0).
   Every seven-request subrun has three hits, four misses/refills, 32 beats,
   two invalid allocations and two full replacements. There are 128 subruns.

Reference state uses arithmetic mapping and access timestamps, not DUT decoding
or the DUT PLRU bit. It predicts hit/victim before looking at the DUT. All-set
tag/valid/data checks at falling edges catch corruption outside the selected set.
PLRU checks allow its existing sequential update pipeline; there are no arbitrary
settling delays. Neither DUT internal state nor its arrays are forced or written.

## Final counts and coverage

| Metric | Required |
|---|---:|
| CPU accepted / responses | 3072 / 3072 |
| Hits / misses | 2432 / 640 |
| Refill ACKs / accepted beats | 640 / 5120 |
| Installs | 640 |
| Filled set-way bitmap | 128/128 |
| Readback set-way-word bitmap | 2048/2048 |
| Victim set-way bitmap | 128/128 |
| Completed set-direction subruns | 128/128 |

Each subrun/epoch has a 100000-cycle watchdog. The fill/readback pair shares one
watchdog epoch, making this stricter than a separate limit per capacity phase.
Four guard cycles check that the bus has drained before phase/subrun completion.
Aggregate counters and coverage survive reset, while the reference cache and
per-epoch transaction counters are reset.

## Output files and PASS levels

* `icache_full_capacity_plru.log`: fill/readback summaries, 128 PLRU subrun
  summaries, testbench PASS, postcheck and script ACCEPTANCE_PASS.
* `icache_full_capacity_plru.wlf`: selected ports, selected-set monitoring and
  counters. The script closes the simulation after completion so WLF is finalized,
  then opens the saved waveform automatically in GUI mode.
* `ic013_capacity_coverage.csv`: 128 unique set-way rows, line addresses and
  sixteen checked-word bits per row (must all be `ffff`).
* `ic013_plru_coverage.csv`: 128 unique set-direction rows, expected C victim,
  victim check and completed subrun flags (must all be 1).
* `ic013_run_manifest.json`: baseline regression/source hashes and final artifact
  checks. Old CSV files do not bypass testbench completion: the script requires
  this run's `test_passed` before accepting artifacts.

The final success markers must include both:

```text
[IC-013] PASS req=3072 rsp=3072 hit=2432 miss=640 refill=640 beats=5120 installs=640 lines=128 words=2048 victims=128 subruns=128
IC-013 ACCEPTANCE_PASS: ...
```

If compilation, the watchdog or any checker fails, the case is not PASS. Keep
the log and inspect the first error; do not relax counts or force a state.

## Presentation and limits

Show the no-reset transition from fill to readback, a readback interval with
responses increasing but no new memory requests, and victim examples at sets 0
and 63. CSVs and per-set logs establish the full sweep, rather than a single
waveform screenshot. The 2048/2048 and 128/128 metrics are directed coverage
goals, not measured whole-design code coverage. Combined with IC-012 this supports
the planned ICache scope; DCache/AXI/Domino, flush, other CPU programs and FPGA
timing/resources still require separate evidence.
