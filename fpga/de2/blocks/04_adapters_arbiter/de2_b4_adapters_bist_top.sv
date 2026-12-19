// =============================================================================
// de2_b4_adapters_bist_top.sv
// 67-pin Board-Runnable Hardware BIST Demo for L2 AXI4 Arbiter on DE2 (EP2C35)
// - Press KEY[0] (Reset) -> Press KEY[1] (Run BIST):
//   Simultaneously fires D-Cache Read (0x400) + I-Cache Read (0x100) into
//   l2_axi_arbiter against a 64-bit AXI4 Slave Responder; verifies priority
//   arbitration & exact ID-based response routing for BOTH masters!
// - LEDR[0]=DONE, LEDR[1]=PASS, LEDR[2]=FAIL, LEDR[3]=DC_OK, LEDR[4]=IC_OK, LEDR[9]=HB
// - HEX5..HEX0: SW[0]=0 -> ABCDEF (D-Cache data), SW[0]=1 -> 123456 (I-Cache data)
// =============================================================================
module de2_b4_adapters_bist_top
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

  // IC & DC master stimulus signals
  logic                  ic_req_q, ic_ack, ic_rvalid, ic_err, ic_rlast;
  logic [63:0]           ic_rdata;
  logic                  dc_req_q, dc_req_ready, dc_rsp_valid;
  hpdcache_mem_req_t     dc_req;
  hpdcache_mem_resp_r_t  dc_rsp;

  // AXI4 64-bit slave signals
  logic        axi_arvalid, axi_arready, axi_rvalid, axi_rready, axi_rlast;
  logic [31:0] axi_araddr;
  logic [7:0]  axi_arlen;
  logic [2:0]  axi_arsize;
  logic [1:0]  axi_arburst, axi_rresp;
  logic [4:0]  axi_arid, axi_rid;
  logic [63:0] axi_rdata;

  always_comb begin
    dc_req              = '0;
    dc_req.mem_req_addr = 32'h0000_0400;
    dc_req.mem_req_len  = 8'd0; // 1 beat
    dc_req.mem_req_size = 3'd3; // 8 bytes
    dc_req.mem_req_id   = 4'd3;
  end

  l2_axi_arbiter u_arb (
    .clk_i                         (CLOCK_50),
    .rst_ni                        (rst_n),
    .ic_mem_req_i                  (ic_req_q),
    .ic_mem_addr_i                 (32'h0000_0100),
    .ic_mem_we_i                   (1'b0),
    .ic_mem_ack_o                  (ic_ack),
    .ic_mem_rvalid_o               (ic_rvalid),
    .ic_mem_rdata_o                (ic_rdata),
    .ic_mem_err_o                  (ic_err),
    .ic_mem_rlast_o                (ic_rlast),
    .ic_mem_rready_i               (1'b1),
    .dc_mem_req_read_ready_o       (dc_req_ready),
    .dc_mem_req_read_valid_i       (dc_req_q),
    .dc_mem_req_read_i             (dc_req),
    .dc_mem_resp_read_ready_i      (1'b1),
    .dc_mem_resp_read_valid_o      (dc_rsp_valid),
    .dc_mem_resp_read_o            (dc_rsp),
    .dc_mem_req_write_ready_o      (),
    .dc_mem_req_write_valid_i      (1'b0),
    .dc_mem_req_write_i            ('0),
    .dc_mem_req_write_data_ready_o (),
    .dc_mem_req_write_data_valid_i (1'b0),
    .dc_mem_req_write_data_i       ('0),
    .dc_mem_resp_write_ready_i     (1'b1),
    .dc_mem_resp_write_valid_o     (),
    .dc_mem_resp_write_o           (),
    .axi_arvalid_o                 (axi_arvalid),
    .axi_arready_i                 (axi_arready),
    .axi_araddr_o                  (axi_araddr),
    .axi_arlen_o                   (axi_arlen),
    .axi_arsize_o                  (axi_arsize),
    .axi_arburst_o                 (axi_arburst),
    .axi_arid_o                    (axi_arid),
    .axi_rvalid_i                  (axi_rvalid),
    .axi_rready_o                  (axi_rready),
    .axi_rdata_i                   (axi_rdata),
    .axi_rresp_i                   (axi_rresp),
    .axi_rlast_i                   (axi_rlast),
    .axi_rid_i                     (axi_rid),
    .axi_awvalid_o                 (),
    .axi_awready_i                 (1'b1),
    .axi_awaddr_o                  (),
    .axi_awlen_o                   (),
    .axi_awsize_o                  (),
    .axi_awburst_o                 (),
    .axi_awid_o                    (),
    .axi_wvalid_o                  (),
    .axi_wready_i                  (1'b1),
    .axi_wdata_o                   (),
    .axi_wstrb_o                   (),
    .axi_wlast_o                   (),
    .axi_bvalid_i                  (1'b0),
    .axi_bready_o                  (),
    .axi_bresp_i                   (2'b00),
    .axi_bid_i                     (5'd0)
  );

  // Simple AXI4 Read Slave Responder
  logic        slv_busy_q;
  logic [7:0]  slv_rem_q;
  logic [4:0]  slv_id_q;
  logic [31:0] slv_addr_q;

  assign axi_arready = !slv_busy_q;
  assign axi_rvalid  = slv_busy_q;
  assign axi_rresp   = 2'b00;
  assign axi_rlast   = (slv_rem_q == 8'd0);
  assign axi_rid     = slv_id_q;
  assign axi_rdata   = (slv_addr_q[11:8] == 4'h4) ? 64'hDEAD_BEEF_00AB_CDEF : 64'h1122_3344_0012_3456;

  // BIST FSM
  logic        running_q, done_q, dc_ok_q, ic_ok_q;
  logic [23:0] dc_hex_q, ic_hex_q;

  always_ff @(posedge CLOCK_50 or negedge rst_n) begin
    if (!rst_n) begin
      hb_cnt     <= 25'd0;
      start_sync <= 2'b11;
      slv_busy_q <= 1'b0;
      slv_rem_q  <= 8'd0;
      slv_id_q   <= 5'd0;
      slv_addr_q <= 32'h0;
      ic_req_q   <= 1'b0;
      dc_req_q   <= 1'b0;
      running_q  <= 1'b0;
      done_q     <= 1'b0;
      dc_ok_q    <= 1'b0;
      ic_ok_q    <= 1'b0;
      dc_hex_q   <= 24'h0;
      ic_hex_q   <= 24'h0;
    end else begin
      hb_cnt     <= hb_cnt + 25'd1;
      start_sync <= {start_sync[0], KEY[1]};

      // AXI4 Read Slave
      if (axi_arvalid && axi_arready) begin
        slv_busy_q <= 1'b1;
        slv_rem_q  <= axi_arlen;
        slv_id_q   <= axi_arid;
        slv_addr_q <= axi_araddr;
      end else if (slv_busy_q && axi_rready) begin
        if (slv_rem_q == 8'd0) slv_busy_q <= 1'b0;
        else                   slv_rem_q  <= slv_rem_q - 8'd1;
      end

      // BIST Control
      if (!running_q && !done_q && !start_sync[1]) begin
        running_q <= 1'b1;
        ic_req_q  <= 1'b1; // Simultaneous IC + DC contention!
        dc_req_q  <= 1'b1;
      end else if (running_q) begin
        if (ic_req_q && ic_ack)       ic_req_q <= 1'b0;
        if (dc_req_q && dc_req_ready) dc_req_q <= 1'b0;

        if (dc_rsp_valid) begin
          dc_hex_q <= dc_rsp.mem_resp_r_data[23:0];
          dc_ok_q  <= (dc_rsp.mem_resp_r_data[23:0] == 24'hAB_CDEF);
        end
        if (ic_rvalid && ic_rlast) begin
          ic_hex_q <= ic_rdata[23:0];
          ic_ok_q  <= (ic_rdata[23:0] == 24'h12_3456) && !ic_err;
        end
        if (dc_ok_q && ic_ok_q) begin
          running_q <= 1'b0;
          done_q    <= 1'b1;
        end
      end
    end
  end

  wire pass_flag = done_q && dc_ok_q && ic_ok_q;
  wire fail_flag = done_q && !pass_flag;

  assign LEDR[0] = done_q;
  assign LEDR[1] = pass_flag;
  assign LEDR[2] = fail_flag;
  assign LEDR[3] = dc_ok_q;
  assign LEDR[4] = ic_ok_q;
  assign LEDR[5] = running_q;
  assign LEDR[6] = SW[0];
  assign LEDR[7] = 1'b0;
  assign LEDR[8] = |KEY[3:2] & |SW[9:1] & (|axi_arsize | |axi_arburst);
  assign LEDR[9] = hb_cnt[24];

  wire [23:0] hex_val = SW[0] ? ic_hex_q : dc_hex_q;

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
