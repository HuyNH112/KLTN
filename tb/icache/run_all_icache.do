# Run all 13 L1 ICache Testcases (IC-001 .. IC-013)
set ::RUNNING_ALL_ICACHE 1
do "C:/KLTN/work/tb/icache/run_icache_smoke.do"
do "C:/KLTN/work/tb/icache/run_icache_memory_ack_delay.do"
do "C:/KLTN/work/tb/icache/run_icache_refill_gaps.do"
do "C:/KLTN/work/tb/icache/run_icache_request_while_busy.do"
do "C:/KLTN/work/tb/icache/run_icache_address_retention.do"
do "C:/KLTN/work/tb/icache/run_icache_response_accounting.do"
do "C:/KLTN/work/tb/icache/run_icache_first_beat_with_ack.do"
do "C:/KLTN/work/tb/icache/run_icache_last_beat_gap.do"
do "C:/KLTN/work/tb/icache/run_icache_all_refill_beats_data.do"
do "C:/KLTN/work/tb/icache/run_icache_plru_both_victims.do"
do "C:/KLTN/work/tb/icache/run_icache_reset_during_refill.do"
do "C:/KLTN/work/tb/icache/run_icache_cpu_integration.do"
do "C:/KLTN/work/tb/icache/run_icache_full_capacity_plru.do"
unset -nocomplain ::RUNNING_ALL_ICACHE
if {[batch_mode]} {
    quit -f
}
