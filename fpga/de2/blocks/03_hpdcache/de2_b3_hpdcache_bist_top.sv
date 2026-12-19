// =============================================================================
// de2_b3_hpdcache_bist_top.sv
// 67-pin Board-Runnable Hardware BIST Demo for L1 D-Cache (HPDcache 8 KB 2-way)
// - Press KEY[0] (Reset) -> Press KEY[1] (Run BIST):
//   1. Cold Read Miss at 0x0000_0400 -> 8-beat refill -> expects 0xDEAD_0000
//   2. Write Hit at 0x0000_0400 -> stores 0x1234_5678
//   3. Read Hit at 0x0000_0400 -> reads back 0x1234_5678 from D-Cache SRAM!
// - LEDR[0]=DONE, LEDR[1]=PASS, LEDR[2]=FAIL, LEDR[3]=MISS_RD_OK, LEDR[4]=WR_RD_HIT_OK, LEDR[9]=HB
// - HEX5..HEX0: SW[0]=0 -> 345678 (Read Hit data[23:0]), SW[0]=1 -> AD0000 (Cold Read data[23:0])
// =============================================================================
module de2_b3_hpdcache_bist_top
  import hpdcache_pkg::*;
  import cv32e40p_cache_pkg::*;
(
  input  logic       CLOCK_50,
  input  logic [3:0] KEY,
  input  logic [9:0] SW,
  output logic [9:0] LEDR,
  output logic [6:0] HEX0,
  output logic [6:0] HEX1,
  output logic [6:0] HEX2,
  output logic [6:0] HEX3,
  output logic [6:0] HEX4,
  output logic [6:0] HEX5
);
  logic [1:0] rst_sync;
  always_ff @(posedge CLOCK_50 or negedge KEY[0]) begin
    if (!KEY[0]) rst_sync <= 2'b00;
    else         rst_sync <= {rst_sync[0], 1'b1};
  end
  wire rst_n = rst_sync[1];

  logic [24:0] hb_cnt;
  logic [1:0]  start_sync;

  // OBI Port 0 signals
  logic        obi_req, obi_gnt, obi_we, obi_rvalid, obi_err;
  logic [3:0]  obi_be;
  logic [31:0] obi_addr, obi_wdata, obi_rdata;

  // HPDcache Port 0 signals from adapter (unpacked [0:1] matching hpdcache ports!)
  logic          core_req_valid [0:1];
  logic          core_req_ready [0:1];
  logic          core_req_abort [0:1];
  logic          core_rsp_valid [0:1];
  hpdcache_req_t core_req       [0:1];
  hpdcache_tag_t core_req_tag   [0:1];
  hpdcache_pma_t core_req_pma   [0:1];
  hpdcache_rsp_t core_rsp       [0:1];

  assign core_req_valid[1] = 1'b0;
  assign core_req_abort[1] = 1'b0;
  assign core_req[1]       = '0;
  assign core_req_tag[1]   = '0;
  assign core_req_pma[1]   = '0;

  obi_to_hpdcache_adapter u_obi_adp (
    .clk_i                  (CLOCK_50),
    .rst_ni                 (rst_n),
    .obi_req_i              (obi_req),
    .obi_gnt_o              (obi_gnt),
    .obi_we_i               (obi_we),
    .obi_be_i               (obi_be),
    .obi_addr_i             (obi_addr),
    .obi_wdata_i            (obi_wdata),
    .obi_rvalid_o           (obi_rvalid),
    .obi_rdata_o            (obi_rdata),
    .obi_err_o              (obi_err),
    .hpd_req_valid_o        (core_req_valid[0]),
    .hpd_req_ready_i        (core_req_ready[0]),
    .hpd_req_o              (core_req[0]),
    .hpd_req_abort_o        (core_req_abort[0]),
    .hpd_req_tag_o          (core_req_tag[0]),
    .hpd_req_pma_o          (core_req_pma[0]),
    .hpd_rsp_valid_i        (core_rsp_valid[0]),
    .hpd_rsp_i              (core_rsp[0]),
    .uncacheable_i          (1'b0),
    .evt_read_miss_i        (1'b0),
    .latched_addr_o         (),
    .latched_uncacheable_o  (),
    .hit_read_valid_o       (),
    .hit_read_addr_o        ()
  );

  // HPDcache Memory-side signals (simple fake refill slave)
  logic                 mem_req_r_valid, mem_req_r_ready;
  hpdcache_mem_req_t    mem_req_r;
  logic                 mem_rsp_r_valid, mem_rsp_r_ready;
  hpdcache_mem_resp_r_t mem_rsp_r;
  logic                 mem_req_w_valid, mem_req_w_data_valid;
  hpdcache_mem_req_t    mem_req_w;
  hpdcache_mem_req_w_t  mem_req_w_data;
  logic                 mem_rsp_w_ready;
  hpdcache_mem_resp_w_t mem_rsp_w;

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
    .rst_ni                              (rst_n),
    .wbuf_flush_i                        (1'b0),
    .core_req_valid_i                    (core_req_valid),
    .core_req_ready_o                    (core_req_ready),
    .core_req_i                          (core_req),
    .core_req_abort_i                    (core_req_abort),
    .core_req_tag_i                      (core_req_tag),
    .core_req_pma_i                      (core_req_pma),
    .core_rsp_valid_o                    (core_rsp_valid),
    .core_rsp_o                          (core_rsp),
    .mem_req_read_ready_i                (mem_req_r_ready),
    .mem_req_read_valid_o                (mem_req_r_valid),
    .mem_req_read_o                      (mem_req_r),
    .mem_resp_read_ready_o               (mem_rsp_r_ready),
    .mem_resp_read_valid_i               (mem_rsp_r_valid),
    .mem_resp_read_i                     (mem_rsp_r),
    .mem_req_write_ready_i               (1'b1),
    .mem_req_write_valid_o               (mem_req_w_valid),
    .mem_req_write_o                     (mem_req_w),
    .mem_req_write_data_ready_i          (1'b1),
    .mem_req_write_data_valid_o          (mem_req_w_data_valid),
    .mem_req_write_data_o                (mem_req_w_data),
    .mem_resp_write_ready_o              (mem_rsp_w_ready),
    .mem_resp_write_valid_i              (1'b0),
    .mem_resp_write_i                    ('0),
    .mem_resp_read_inval_i               (1'b0),
    .mem_resp_read_inval_nline_i         ('0),
    .wbuf_empty_o                        (),
    .evt_cache_write_miss_o              (),
    .evt_cache_read_miss_o               (),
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

  // Simple 8-beat Read Refill Responder for HPDcache
  logic                  rf_busy_q;
  logic [2:0]            rf_beat_q;
  hpdcache_mem_id_t      rf_id_q;
  assign mem_req_r_ready = !rf_busy_q;
  assign mem_rsp_r_valid = rf_busy_q;
  always_comb begin
    mem_rsp_r                  = '0;
    mem_rsp_r.mem_resp_r_error = HPDCACHE_MEM_RESP_OK;
    mem_rsp_r.mem_resp_r_id    = rf_id_q;
    mem_rsp_r.mem_resp_r_data  = { 32'hDEAD_0000 + {28'd0, rf_beat_q, 1'b1},
                                   32'hDEAD_0000 + {28'd0, rf_beat_q, 1'b0} };
    mem_rsp_r.mem_resp_r_last  = (rf_beat_q == 3'd7);
  end

  // BIST FSM: Cold Read 0x400 -> Write 0x12345678 to 0x400 -> Read Hit 0x400
  localparam [2:0] S_IDLE=0, S_RD1=1, S_WR=2, S_RD2=3, S_DONE=4;
  logic [2:0]  st_q;
  logic        req_sent_q;
  logic [23:0] rd1_q, rd2_q;
  logic        rd1_ok_q, rd2_ok_q;

  assign obi_req   = ((st_q == S_RD1) || (st_q == S_WR) || (st_q == S_RD2)) && !req_sent_q;
  assign obi_we    = (st_q == S_WR);
  assign obi_be    = 4'hF;
  assign obi_addr  = 32'h0000_0400;
  assign obi_wdata = 32'h1234_5678;

  always_ff @(posedge CLOCK_50 or negedge rst_n) begin
    if (!rst_n) begin
      hb_cnt     <= 25'd0;
      start_sync <= 2'b11;
      rf_busy_q  <= 1'b0;
      rf_beat_q  <= 3'd0;
      rf_id_q    <= '0;
      st_q       <= S_IDLE;
      req_sent_q <= 1'b0;
      rd1_q      <= 24'h0;
      rd2_q      <= 24'h0;
      rd1_ok_q   <= 1'b0;
      rd2_ok_q   <= 1'b0;
    end else begin
      hb_cnt     <= hb_cnt + 25'd1;
      start_sync <= {start_sync[0], KEY[1]};

      if (mem_req_r_valid && mem_req_r_ready) begin
        rf_busy_q <= 1'b1;
        rf_beat_q <= 3'd0;
        rf_id_q   <= mem_req_r.mem_req_id;
      end else if (rf_busy_q && mem_rsp_r_ready) begin
        if (rf_beat_q == 3'd7) rf_busy_q <= 1'b0;
        else                   rf_beat_q <= rf_beat_q + 3'd1;
      end

      case (st_q)
        S_IDLE: if (!start_sync[1]) begin st_q <= S_RD1; req_sent_q <= 1'b0; end
        S_RD1: begin
          if (obi_req && obi_gnt) req_sent_q <= 1'b1;
          if (obi_rvalid) begin
            rd1_q      <= obi_rdata[23:0];
            rd1_ok_q   <= (obi_rdata == 32'hDEAD_0000) && !obi_err;
            req_sent_q <= 1'b0;
            st_q       <= S_WR;
          end
        end
        S_WR: begin
          if (obi_req && obi_gnt) req_sent_q <= 1'b1;
          if (obi_rvalid) begin
            req_sent_q <= 1'b0;
            st_q       <= S_RD2;
          end
        end
        S_RD2: begin
          if (obi_req && obi_gnt) req_sent_q <= 1'b1;
          if (obi_rvalid) begin
            rd2_q      <= obi_rdata[23:0];
            rd2_ok_q   <= (obi_rdata == 32'h1234_5678) && !obi_err;
            req_sent_q <= 1'b0;
            st_q       <= S_DONE;
          end
        end
        S_DONE: ;
        default: st_q <= S_IDLE;
      endcase
    end
  end

  wire done_flag = (st_q == S_DONE);
  wire pass_flag = done_flag && rd1_ok_q && rd2_ok_q;
  wire fail_flag = done_flag && !pass_flag;

  assign LEDR[0] = done_flag;
  assign LEDR[1] = pass_flag;
  assign LEDR[2] = fail_flag;
  assign LEDR[3] = rd1_ok_q;
  assign LEDR[4] = rd2_ok_q;
  assign LEDR[5] = (st_q != S_IDLE) && !done_flag;
  assign LEDR[6] = SW[0];
  assign LEDR[7] = 1'b0;
  assign LEDR[8] = |KEY[3:2] & |SW[9:1] & (mem_req_w_valid | mem_req_w_data_valid | mem_rsp_w_ready);
  assign LEDR[9] = hb_cnt[24];

  wire [23:0] hex_val = SW[0] ? rd1_q : rd2_q;

  function automatic logic [6:0] h7(input logic [3:0] n);
    case (n)
      4'h0: h7 = 7'b1000000; 4'h1: h7 = 7'b1111001;
      4'h2: h7 = 7'b0100100; 4'h3: h7 = 7'b0110000;
      4'h4: h7 = 7'b0011001; 4'h5: h7 = 7'b0010010;
      4'h6: h7 = 7'b0000010; 4'h7: h7 = 7'b1111000;
      4'h8: h7 = 7'b0000000; 4'h9: h7 = 7'b0010000;
      4'hA: h7 = 7'b0001000; 4'hB: h7 = 7'b0000011;
      4'hC: h7 = 7'b1000110; 4'hD: h7 = 7'b0100001;
      4'hE: h7 = 7'b0000110; 4'hF: h7 = 7'b0001110;
    endcase
  endfunction

  assign HEX0 = h7(hex_val[3:0]);
  assign HEX1 = h7(hex_val[7:4]);
  assign HEX2 = h7(hex_val[11:8]);
  assign HEX3 = h7(hex_val[15:12]);
  assign HEX4 = h7(hex_val[19:16]);
  assign HEX5 = h7(hex_val[23:20]);
endmodule
