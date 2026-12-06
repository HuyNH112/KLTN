// DC-R01: declarations and direct instantiation of the real HPDcache.
// Include INSIDE a future testbench module after importing hpdcache_pkg
// and the configuration/types package to be implemented at DC-R02.
// Required names: Cfg plus every type parameter listed below and hpdcache_nline_t.
// This is a scaffold, NOT a runnable testbench or a simulation PASS.
// The enclosing TB must drive clock/reset, requester, memory and ALL cfg inputs.
// Never add this .svh as a standalone compilation unit.
`ifndef DCACHE_NATIVE_DUT_SVH_
`define DCACHE_NATIVE_DUT_SVH_

logic clk_i; // DUT input
logic rst_ni; // DUT input
logic wbuf_flush_i; // DUT input
logic core_req_valid_i [Cfg.u.nRequesters]; // DUT input
logic core_req_ready_o [Cfg.u.nRequesters]; // DUT output
hpdcache_req_t core_req_i [Cfg.u.nRequesters]; // DUT input
logic core_req_abort_i [Cfg.u.nRequesters]; // DUT input
hpdcache_tag_t core_req_tag_i [Cfg.u.nRequesters]; // DUT input
hpdcache_pma_t core_req_pma_i [Cfg.u.nRequesters]; // DUT input
logic core_rsp_valid_o [Cfg.u.nRequesters]; // DUT output
hpdcache_rsp_t core_rsp_o [Cfg.u.nRequesters]; // DUT output
logic mem_req_read_ready_i; // DUT input
logic mem_req_read_valid_o; // DUT output
hpdcache_mem_req_t mem_req_read_o; // DUT output
logic mem_resp_read_ready_o; // DUT output
logic mem_resp_read_valid_i; // DUT input
hpdcache_mem_resp_r_t mem_resp_read_i; // DUT input
logic mem_resp_read_inval_i; // DUT input
hpdcache_nline_t mem_resp_read_inval_nline_i; // DUT input
logic mem_req_write_ready_i; // DUT input
logic mem_req_write_valid_o; // DUT output
hpdcache_mem_req_t mem_req_write_o; // DUT output
logic mem_req_write_data_ready_i; // DUT input
logic mem_req_write_data_valid_o; // DUT output
hpdcache_mem_req_w_t mem_req_write_data_o; // DUT output
logic mem_resp_write_ready_o; // DUT output
logic mem_resp_write_valid_i; // DUT input
hpdcache_mem_resp_w_t mem_resp_write_i; // DUT input
logic evt_cache_write_miss_o; // DUT output
logic evt_cache_read_miss_o; // DUT output
logic evt_cache_dir_unc_err_o; // DUT output
logic evt_cache_dir_cor_err_o; // DUT output
logic evt_cache_dat_unc_err_o; // DUT output
logic evt_cache_dat_cor_err_o; // DUT output
logic evt_scrub_complete_o; // DUT output
logic evt_uncached_req_o; // DUT output
logic evt_cmo_req_o; // DUT output
logic evt_write_req_o; // DUT output
logic evt_read_req_o; // DUT output
logic evt_prefetch_req_o; // DUT output
logic evt_req_on_hold_o; // DUT output
logic evt_rtab_rollback_o; // DUT output
logic evt_stall_refill_o; // DUT output
logic evt_stall_o; // DUT output
logic wbuf_empty_o; // DUT output
logic cfg_enable_i; // DUT input
wbuf_timecnt_t cfg_wbuf_threshold_i; // DUT input
logic cfg_wbuf_reset_timecnt_on_write_i; // DUT input
logic cfg_wbuf_sequential_waw_i; // DUT input
logic cfg_wbuf_inhibit_write_coalescing_i; // DUT input
logic cfg_prefetch_updt_plru_i; // DUT input
logic cfg_error_on_cacheable_amo_i; // DUT input
logic cfg_rtab_single_entry_i; // DUT input
logic cfg_default_wb_i; // DUT input
logic cfg_scrub_enable_i; // DUT input
logic unsigned [5:0] cfg_scrub_period_i; // DUT input
logic cfg_scrub_restart_i; // DUT input

hpdcache #(
    .HPDcacheCfg(Cfg),
    .wbuf_timecnt_t(wbuf_timecnt_t),
    .hpdcache_tag_t(hpdcache_tag_t),
    .hpdcache_data_word_t(hpdcache_data_word_t),
    .hpdcache_data_be_t(hpdcache_data_be_t),
    .hpdcache_req_offset_t(hpdcache_req_offset_t),
    .hpdcache_req_data_t(hpdcache_req_data_t),
    .hpdcache_req_be_t(hpdcache_req_be_t),
    .hpdcache_req_sid_t(hpdcache_req_sid_t),
    .hpdcache_req_tid_t(hpdcache_req_tid_t),
    .hpdcache_req_t(hpdcache_req_t),
    .hpdcache_rsp_t(hpdcache_rsp_t),
    .hpdcache_mem_addr_t(hpdcache_mem_addr_t),
    .hpdcache_mem_id_t(hpdcache_mem_id_t),
    .hpdcache_mem_data_t(hpdcache_mem_data_t),
    .hpdcache_mem_be_t(hpdcache_mem_be_t),
    .hpdcache_mem_req_t(hpdcache_mem_req_t),
    .hpdcache_mem_req_w_t(hpdcache_mem_req_w_t),
    .hpdcache_mem_resp_r_t(hpdcache_mem_resp_r_t),
    .hpdcache_mem_resp_w_t(hpdcache_mem_resp_w_t)
) u_dcache (
    .clk_i(clk_i),
    .rst_ni(rst_ni),
    .wbuf_flush_i(wbuf_flush_i),
    .core_req_valid_i(core_req_valid_i),
    .core_req_ready_o(core_req_ready_o),
    .core_req_i(core_req_i),
    .core_req_abort_i(core_req_abort_i),
    .core_req_tag_i(core_req_tag_i),
    .core_req_pma_i(core_req_pma_i),
    .core_rsp_valid_o(core_rsp_valid_o),
    .core_rsp_o(core_rsp_o),
    .mem_req_read_ready_i(mem_req_read_ready_i),
    .mem_req_read_valid_o(mem_req_read_valid_o),
    .mem_req_read_o(mem_req_read_o),
    .mem_resp_read_ready_o(mem_resp_read_ready_o),
    .mem_resp_read_valid_i(mem_resp_read_valid_i),
    .mem_resp_read_i(mem_resp_read_i),
    .mem_resp_read_inval_i(mem_resp_read_inval_i),
    .mem_resp_read_inval_nline_i(mem_resp_read_inval_nline_i),
    .mem_req_write_ready_i(mem_req_write_ready_i),
    .mem_req_write_valid_o(mem_req_write_valid_o),
    .mem_req_write_o(mem_req_write_o),
    .mem_req_write_data_ready_i(mem_req_write_data_ready_i),
    .mem_req_write_data_valid_o(mem_req_write_data_valid_o),
    .mem_req_write_data_o(mem_req_write_data_o),
    .mem_resp_write_ready_o(mem_resp_write_ready_o),
    .mem_resp_write_valid_i(mem_resp_write_valid_i),
    .mem_resp_write_i(mem_resp_write_i),
    .evt_cache_write_miss_o(evt_cache_write_miss_o),
    .evt_cache_read_miss_o(evt_cache_read_miss_o),
    .evt_cache_dir_unc_err_o(evt_cache_dir_unc_err_o),
    .evt_cache_dir_cor_err_o(evt_cache_dir_cor_err_o),
    .evt_cache_dat_unc_err_o(evt_cache_dat_unc_err_o),
    .evt_cache_dat_cor_err_o(evt_cache_dat_cor_err_o),
    .evt_scrub_complete_o(evt_scrub_complete_o),
    .evt_uncached_req_o(evt_uncached_req_o),
    .evt_cmo_req_o(evt_cmo_req_o),
    .evt_write_req_o(evt_write_req_o),
    .evt_read_req_o(evt_read_req_o),
    .evt_prefetch_req_o(evt_prefetch_req_o),
    .evt_req_on_hold_o(evt_req_on_hold_o),
    .evt_rtab_rollback_o(evt_rtab_rollback_o),
    .evt_stall_refill_o(evt_stall_refill_o),
    .evt_stall_o(evt_stall_o),
    .wbuf_empty_o(wbuf_empty_o),
    .cfg_enable_i(cfg_enable_i),
    .cfg_wbuf_threshold_i(cfg_wbuf_threshold_i),
    .cfg_wbuf_reset_timecnt_on_write_i(cfg_wbuf_reset_timecnt_on_write_i),
    .cfg_wbuf_sequential_waw_i(cfg_wbuf_sequential_waw_i),
    .cfg_wbuf_inhibit_write_coalescing_i(cfg_wbuf_inhibit_write_coalescing_i),
    .cfg_prefetch_updt_plru_i(cfg_prefetch_updt_plru_i),
    .cfg_error_on_cacheable_amo_i(cfg_error_on_cacheable_amo_i),
    .cfg_rtab_single_entry_i(cfg_rtab_single_entry_i),
    .cfg_default_wb_i(cfg_default_wb_i),
    .cfg_scrub_enable_i(cfg_scrub_enable_i),
    .cfg_scrub_period_i(cfg_scrub_period_i),
    .cfg_scrub_restart_i(cfg_scrub_restart_i)
);

`endif
