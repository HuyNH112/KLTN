// 4-pin DE2 EP2C35 Characterization Top for HPDcache (8 KB 2-way, exact thesis Cfg)
module de2_b3_hpdcache_top
  import hpdcache_pkg::*;
  import cv32e40p_cache_pkg::*;
(
  input  logic CLOCK_50,
  input  logic KEY0,
  input  logic SW0,
  output logic LEDR0
);
  logic [511:0] in_sr;

  logic [1:0]          core_req_ready;
  logic [1:0]          core_rsp_valid;
  hpdcache_rsp_t [1:0] core_rsp;
  logic                mem_req_read_valid;
  hpdcache_mem_req_t   mem_req_read;
  logic                mem_resp_read_ready;
  logic                mem_req_write_valid;
  hpdcache_mem_req_t   mem_req_write;
  logic                mem_req_write_data_valid;
  hpdcache_mem_req_w_t mem_req_write_data;
  logic                mem_resp_write_ready;
  logic                wbuf_empty;
  logic                evt_read_miss;
  logic                evt_write_miss;

  wire out_xor = (^core_req_ready) ^ (^core_rsp_valid) ^ (^core_rsp) ^
                 mem_req_read_valid ^ (^mem_req_read) ^ mem_resp_read_ready ^
                 mem_req_write_valid ^ (^mem_req_write) ^
                 mem_req_write_data_valid ^ (^mem_req_write_data) ^
                 mem_resp_write_ready ^ wbuf_empty ^ evt_read_miss ^ evt_write_miss;

  always_ff @(posedge CLOCK_50 or negedge KEY0) begin
    if (!KEY0) begin
      in_sr <= '0;
      LEDR0 <= 1'b0;
    end else begin
      in_sr <= {in_sr[510:0], SW0 ^ out_xor};
      LEDR0 <= out_xor;
    end
  end

  hpdcache_req_t [1:0]  core_req_in;
  hpdcache_tag_t [1:0]  core_req_tag_in;
  hpdcache_pma_t [1:0]  core_req_pma_in;
  hpdcache_mem_resp_r_t mem_resp_read_in;
  hpdcache_mem_resp_w_t mem_resp_write_in;

  always_comb begin
    core_req_in[0]    = in_sr[127:0];
    core_req_in[1]    = in_sr[255:128];
    core_req_tag_in   = in_sr[319:256];
    core_req_pma_in   = in_sr[335:320];
    mem_resp_read_in  = in_sr[447:336];
    mem_resp_write_in = in_sr[479:448];
  end

  hpdcache #(
    .HPDcacheCfg           (Cfg),
    .wbuf_timecnt_t        (wbuf_timecnt_t),
    .hpdcache_tag_t        (hpdcache_tag_t),
    .hpdcache_data_word_t  (hpdcache_data_word_t),
    .hpdcache_data_be_t    (hpdcache_data_be_t),
    .hpdcache_req_offset_t (hpdcache_req_offset_t),
    .hpdcache_req_data_t   (hpdcache_req_data_t),
    .hpdcache_req_be_t     (hpdcache_req_be_t),
    .hpdcache_req_sid_t    (hpdcache_req_sid_t),
    .hpdcache_req_tid_t    (hpdcache_req_tid_t),
    .hpdcache_req_t        (hpdcache_req_t),
    .hpdcache_rsp_t        (hpdcache_rsp_t),
    .hpdcache_mem_addr_t   (hpdcache_mem_addr_t),
    .hpdcache_mem_id_t     (hpdcache_mem_id_t),
    .hpdcache_mem_data_t   (hpdcache_mem_data_t),
    .hpdcache_mem_be_t     (hpdcache_mem_be_t),
    .hpdcache_mem_req_t    (hpdcache_mem_req_t),
    .hpdcache_mem_req_w_t  (hpdcache_mem_req_w_t),
    .hpdcache_mem_resp_r_t (hpdcache_mem_resp_r_t),
    .hpdcache_mem_resp_w_t (hpdcache_mem_resp_w_t)
  ) u_hpdcache (
    .clk_i                               (CLOCK_50),
    .rst_ni                              (KEY0),
    .wbuf_flush_i                        (in_sr[480]),
    .core_req_valid_i                    (in_sr[482:481]),
    .core_req_ready_o                    (core_req_ready),
    .core_req_i                          (core_req_in),
    .core_req_abort_i                    (in_sr[484:483]),
    .core_req_tag_i                      (core_req_tag_in),
    .core_req_pma_i                      (core_req_pma_in),
    .core_rsp_valid_o                    (core_rsp_valid),
    .core_rsp_o                          (core_rsp),
    .mem_req_read_ready_i                (in_sr[485]),
    .mem_req_read_valid_o                (mem_req_read_valid),
    .mem_req_read_o                      (mem_req_read),
    .mem_resp_read_ready_o               (mem_resp_read_ready),
    .mem_resp_read_valid_i               (in_sr[486]),
    .mem_resp_read_i                     (mem_resp_read_in),
    .mem_req_write_ready_i               (in_sr[487]),
    .mem_req_write_valid_o               (mem_req_write_valid),
    .mem_req_write_o                     (mem_req_write),
    .mem_req_write_data_ready_i          (in_sr[488]),
    .mem_req_write_data_valid_o          (mem_req_write_data_valid),
    .mem_req_write_data_o                (mem_req_write_data),
    .mem_resp_write_ready_o              (mem_resp_write_ready),
    .mem_resp_write_valid_i              (in_sr[489]),
    .mem_resp_write_i                    (mem_resp_write_in),
    .mem_resp_read_inval_i               (1'b0),
    .mem_resp_read_inval_nline_i         ('0),
    .wbuf_empty_o                        (wbuf_empty),
    .evt_cache_write_miss_o              (evt_write_miss),
    .evt_cache_read_miss_o               (evt_read_miss),
    .evt_uncached_req_o                  (),
    .evt_cmo_req_o                       (),
    .evt_write_req_o                     (),
    .evt_read_req_o                      (),
    .evt_prefetch_req_o                  (),
    .evt_req_on_hold_o                   (),
    .evt_rtab_rollback_o                 (),
    .evt_stall_refill_o                  (),
    .evt_stall_o                         (),
    .evt_scrub_complete_o                (),
    .evt_cache_dat_cor_err_o             (),
    .evt_cache_dat_unc_err_o             (),
    .evt_cache_dir_cor_err_o             (),
    .evt_cache_dir_unc_err_o             (),
    .cfg_enable_i                        (1'b1),
    .cfg_wbuf_threshold_i                (DEFAULT_WBUF_THRESHOLD),
    .cfg_wbuf_reset_timecnt_on_write_i   (1'b1),
    .cfg_wbuf_sequential_waw_i           (1'b0),
    .cfg_wbuf_inhibit_write_coalescing_i (1'b0),
    .cfg_prefetch_updt_plru_i            (1'b0),
    .cfg_error_on_cacheable_amo_i        (1'b1),
    .cfg_rtab_single_entry_i             (1'b0),
    .cfg_default_wb_i                    (1'b1),
    .cfg_scrub_enable_i                  (1'b0),
    .cfg_scrub_period_i                  (6'd0),
    .cfg_scrub_restart_i                 (1'b0)
  );
endmodule
