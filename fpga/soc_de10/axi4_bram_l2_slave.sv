// =============================================================================
// axi4_bram_l2_slave.sv
// FPGA-Synthesizable 128 KB AXI4 Full 64-bit Slave (Cyclone V M10K BRAM)
// - 8 separate 16384x8 byte-lane M10K arrays initialized from test_int_suite_b0..7.mif
// - Supports INCR & WRAP bursts (1..256 beats), full 5-bit ARID/AWID echo
// - Configurable latency profiles via latency_sel_i[1:0] (BRAM/L2/SDRAM/DDR3)
// - Hardware mailbox snoop at 0x0000_F000..0x0000_F00C (GOLDEN_SIG = 0x4921EA29)
// =============================================================================

module axi4_bram_l2_slave #(
  parameter int unsigned AXI_ADDR_WIDTH = 32,
  parameter int unsigned AXI_DATA_WIDTH = 64,
  parameter int unsigned AXI_ID_WIDTH   = 5,
  parameter logic [31:0] GOLDEN_SIG     = 32'h4921_EA29,
  parameter logic [31:0] DONE_MAGIC     = 32'hACED_0001,
  parameter string       HEX_DIR        = "C:/KLTN/work/fpga/soc_de10"
) (
  input  logic                        clk_i,
  input  logic                        rst_ni,
  input  logic [1:0]                  latency_sel_i, // 00:0+0, 01:3+6, 10:6+14, 11:10+20

  // AXI4 Read Address Channel
  input  logic                        axi_arvalid_i,
  output logic                        axi_arready_o,
  input  logic [AXI_ADDR_WIDTH-1:0]   axi_araddr_i,
  input  logic [7:0]                  axi_arlen_i,
  input  logic [2:0]                  axi_arsize_i,
  input  logic [1:0]                  axi_arburst_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_arid_i,

  // AXI4 Read Data Channel
  output logic                        axi_rvalid_o,
  input  logic                        axi_rready_i,
  output logic [AXI_DATA_WIDTH-1:0]   axi_rdata_o,
  output logic [1:0]                  axi_rresp_o,
  output logic                        axi_rlast_o,
  output logic [AXI_ID_WIDTH-1:0]     axi_rid_o,

  // AXI4 Write Address Channel
  input  logic                        axi_awvalid_i,
  output logic                        axi_awready_o,
  input  logic [AXI_ADDR_WIDTH-1:0]   axi_awaddr_i,
  input  logic [7:0]                  axi_awlen_i,
  input  logic [2:0]                  axi_awsize_i,
  input  logic [1:0]                  axi_awburst_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_awid_i,

  // AXI4 Write Data Channel
  input  logic                        axi_wvalid_i,
  output logic                        axi_wready_o,
  input  logic [AXI_DATA_WIDTH-1:0]   axi_wdata_i,
  input  logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb_i,
  input  logic                        axi_wlast_i,

  // AXI4 Write Response Channel
  output logic                        axi_bvalid_o,
  input  logic                        axi_bready_i,
  output logic [1:0]                  axi_bresp_o,
  output logic [AXI_ID_WIDTH-1:0]     axi_bid_o,

  // Hardware Mailbox Snoop Outputs (for DE10-Standard LED / HEX display)
  output logic [31:0]                 mb_test_id_o,
  output logic [31:0]                 mb_sig_o,
  output logic [31:0]                 mb_fail_o,
  output logic [31:0]                 mb_done_o,
  output logic                        done_seen_o,
  output logic                        pass_o,
  output logic                        fail_o,
  output logic                        init_done_o
);

  // Unused AXI size sidebands (fixed 64-bit word bus)
  logic _unused_size;
  assign _unused_size = &{1'b0, axi_arsize_i, axi_awsize_i};

  // ---------------------------------------------------------------------------
  // 1. Latency Profile Decode (matches Phase 2 QuestaSim benchmark profiles)
  // ---------------------------------------------------------------------------
  logic [4:0] cfg_ar_delay;
  logic [4:0] cfg_r_latency;
  logic [4:0] cfg_aw_delay;
  logic [4:0] cfg_b_latency;

  always_comb begin
    case (latency_sel_i)
      2'b00: begin cfg_ar_delay = 5'd0;  cfg_r_latency = 5'd0;  cfg_aw_delay = 5'd0; cfg_b_latency = 5'd0; end // BRAM_0WAIT
      2'b01: begin cfg_ar_delay = 5'd3;  cfg_r_latency = 5'd6;  cfg_aw_delay = 5'd1; cfg_b_latency = 5'd2; end // L2_SRAM
      2'b10: begin cfg_ar_delay = 5'd6;  cfg_r_latency = 5'd14; cfg_aw_delay = 5'd2; cfg_b_latency = 5'd4; end // DE10_SDRAM
      2'b11: begin cfg_ar_delay = 5'd10; cfg_r_latency = 5'd20; cfg_aw_delay = 5'd3; cfg_b_latency = 5'd6; end // DDR3_EXT
    endcase
  end

  // ---------------------------------------------------------------------------
  // 2. 128 KB Simple Dual-Port M10K BRAM (8 x 16384x8 byte-lane arrays)
  //    Guarantees clean Cyclone V M10K inference + .mif initialization
  // ---------------------------------------------------------------------------
  (* ramstyle = "M10K, no_rw_check", ram_init_file = "test_int_suite_b0.mif" *) logic [7:0] mem_b0 [0:16383];
  (* ramstyle = "M10K, no_rw_check", ram_init_file = "test_int_suite_b1.mif" *) logic [7:0] mem_b1 [0:16383];
  (* ramstyle = "M10K, no_rw_check", ram_init_file = "test_int_suite_b2.mif" *) logic [7:0] mem_b2 [0:16383];
  (* ramstyle = "M10K, no_rw_check", ram_init_file = "test_int_suite_b3.mif" *) logic [7:0] mem_b3 [0:16383];
  (* ramstyle = "M10K, no_rw_check", ram_init_file = "test_int_suite_b4.mif" *) logic [7:0] mem_b4 [0:16383];
  (* ramstyle = "M10K, no_rw_check", ram_init_file = "test_int_suite_b5.mif" *) logic [7:0] mem_b5 [0:16383];
  (* ramstyle = "M10K, no_rw_check", ram_init_file = "test_int_suite_b6.mif" *) logic [7:0] mem_b6 [0:16383];
  (* ramstyle = "M10K, no_rw_check", ram_init_file = "test_int_suite_b7.mif" *) logic [7:0] mem_b7 [0:16383];

`ifndef SYNTHESIS
  initial begin
    $readmemh({HEX_DIR, "/test_int_suite_b0.hex"}, mem_b0);
    $readmemh({HEX_DIR, "/test_int_suite_b1.hex"}, mem_b1);
    $readmemh({HEX_DIR, "/test_int_suite_b2.hex"}, mem_b2);
    $readmemh({HEX_DIR, "/test_int_suite_b3.hex"}, mem_b3);
    $readmemh({HEX_DIR, "/test_int_suite_b4.hex"}, mem_b4);
    $readmemh({HEX_DIR, "/test_int_suite_b5.hex"}, mem_b5);
    $readmemh({HEX_DIR, "/test_int_suite_b6.hex"}, mem_b6);
    $readmemh({HEX_DIR, "/test_int_suite_b7.hex"}, mem_b7);
  end
`endif

  // ---------------------------------------------------------------------------
  // 2b. Hardware Data-RAM Auto-Restore FSM on Reset (0x04000..0x1FFFF)
  //     Restores 14 initial .data words (0x0800..0x080D) & clears scratch RAM
  //     so pressing KEY[0] Reset on a real DE10 board allows unlimited clean runs!
  // ---------------------------------------------------------------------------
  logic        init_done_q;
  logic [13:0] init_addr_q;
  logic [63:0] init_wdata;

  always_comb begin
    case (init_addr_q)
      14'h0800: init_wdata = 64'h000000140000000A;
      14'h0801: init_wdata = 64'h000000280000001E;
      14'h0802: init_wdata = 64'h0000003C00000032;
      14'h0803: init_wdata = 64'h0000005000000046;
      14'h0804: init_wdata = 64'h00000019FFFFFFF1;
      14'h0805: init_wdata = 64'h0000002DFFFFFFDD;
      14'h0806: init_wdata = 64'h00000041FFFFFFC9;
      14'h0807: init_wdata = 64'h00000055FFFFFFB5;
      14'h0808: init_wdata = 64'h0000004000000000;
      14'h0809: init_wdata = 64'h00000FC000000440;
      14'h080A: init_wdata = 64'h0000000100000000;
      14'h080B: init_wdata = 64'h0000003F00000011;
      14'h080C: init_wdata = 64'h129055AA01FF7F80;
      14'h080D: init_wdata = 64'h0000000013572468;
      default:  init_wdata = 64'h0000000000000000;
    endcase
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      init_done_q <= 1'b0;
      init_addr_q <= 14'h0800;
    end else if (!init_done_q) begin
      if (init_addr_q == 14'h3FFF) begin
        init_done_q <= 1'b1;
      end else begin
        init_addr_q <= init_addr_q + 14'd1;
      end
    end
  end

  assign init_done_o = init_done_q;

  logic [13:0] bram_raddr;
  logic [63:0] bram_rdata_q;
  logic        bram_we;
  logic [13:0] bram_waddr;
  logic [63:0] bram_wdata;
  logic [7:0]  bram_wstrb;

  always_ff @(posedge clk_i) begin
    if (bram_we && bram_wstrb[0]) mem_b0[bram_waddr] <= bram_wdata[7:0];
    if (bram_we && bram_wstrb[1]) mem_b1[bram_waddr] <= bram_wdata[15:8];
    if (bram_we && bram_wstrb[2]) mem_b2[bram_waddr] <= bram_wdata[23:16];
    if (bram_we && bram_wstrb[3]) mem_b3[bram_waddr] <= bram_wdata[31:24];
    if (bram_we && bram_wstrb[4]) mem_b4[bram_waddr] <= bram_wdata[39:32];
    if (bram_we && bram_wstrb[5]) mem_b5[bram_waddr] <= bram_wdata[47:40];
    if (bram_we && bram_wstrb[6]) mem_b6[bram_waddr] <= bram_wdata[55:48];
    if (bram_we && bram_wstrb[7]) mem_b7[bram_waddr] <= bram_wdata[63:56];

    bram_rdata_q[7:0]   <= mem_b0[bram_raddr];
    bram_rdata_q[15:8]  <= mem_b1[bram_raddr];
    bram_rdata_q[23:16] <= mem_b2[bram_raddr];
    bram_rdata_q[31:24] <= mem_b3[bram_raddr];
    bram_rdata_q[39:32] <= mem_b4[bram_raddr];
    bram_rdata_q[47:40] <= mem_b5[bram_raddr];
    bram_rdata_q[55:48] <= mem_b6[bram_raddr];
    bram_rdata_q[63:56] <= mem_b7[bram_raddr];
  end

  // ---------------------------------------------------------------------------
  // 3. AXI4 Read Channel FSM (INCR & WRAP bursts, zero-bubble streaming)
  // ---------------------------------------------------------------------------
  typedef enum logic [1:0] {
    R_IDLE = 2'd0,
    R_WAIT = 2'd1,
    R_DATA = 2'd2
  } r_state_e;

  r_state_e                  r_state_q;
  logic [4:0]                ar_wait_q;
  logic [4:0]                r_lat_q;
  logic [AXI_ID_WIDTH-1:0]   r_id_q;
  logic [13:0]               r_word_q;
  logic [7:0]                r_len_q;
  logic [7:0]                r_beat_q;
  logic [1:0]                r_burst_q;

  logic [13:0] r_next_word;
  logic [13:0] r_wrap_mask;

  always_comb begin
    r_wrap_mask = {10'd0, r_len_q[3:0]};
    if (r_burst_q == 2'b10) begin
      r_next_word = (r_word_q & ~r_wrap_mask) | ((r_word_q + 14'd1) & r_wrap_mask);
    end else if (r_burst_q == 2'b01) begin
      r_next_word = r_word_q + 14'd1;
    end else begin
      r_next_word = r_word_q;
    end
  end

  assign axi_arready_o = init_done_q && (r_state_q == R_IDLE) && axi_arvalid_i && (ar_wait_q >= cfg_ar_delay);
  assign axi_rvalid_o  = (r_state_q == R_DATA);
  assign axi_rdata_o   = bram_rdata_q;
  assign axi_rresp_o   = 2'b00;
  assign axi_rlast_o   = (r_state_q == R_DATA) && (r_beat_q == r_len_q);
  assign axi_rid_o     = r_id_q;

  // Combinational M10K read address so beat 0 is ready on the cycle after AR handshake
  always_comb begin
    if (r_state_q == R_IDLE) begin
      bram_raddr = axi_araddr_i[16:3];
    end else if (r_state_q == R_DATA && axi_rready_i && (r_beat_q != r_len_q)) begin
      bram_raddr = r_next_word;
    end else begin
      bram_raddr = r_word_q;
    end
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      r_state_q <= R_IDLE;
      ar_wait_q <= 5'd0;
      r_lat_q   <= 5'd0;
      r_id_q    <= '0;
      r_word_q  <= 14'd0;
      r_len_q   <= 8'd0;
      r_beat_q  <= 8'd0;
      r_burst_q <= 2'b01;
    end else begin
      case (r_state_q)
        R_IDLE: begin
          if (init_done_q && axi_arvalid_i) begin
            if (ar_wait_q < cfg_ar_delay) begin
              ar_wait_q <= ar_wait_q + 5'd1;
            end else begin
              ar_wait_q <= 5'd0;
              r_id_q    <= axi_arid_i;
              r_word_q  <= axi_araddr_i[16:3];
              r_len_q   <= axi_arlen_i;
              r_beat_q  <= 8'd0;
              r_burst_q <= axi_arburst_i;
              if (cfg_r_latency > 5'd0) begin
                r_lat_q   <= 5'd1;
                r_state_q <= R_WAIT;
              end else begin
                r_state_q <= R_DATA;
              end
            end
          end else begin
            ar_wait_q <= 5'd0;
          end
        end

        R_WAIT: begin
          if (r_lat_q >= cfg_r_latency) begin
            r_state_q <= R_DATA;
          end else begin
            r_lat_q <= r_lat_q + 5'd1;
          end
        end

        R_DATA: begin
          if (axi_rready_i) begin
            if (r_beat_q == r_len_q) begin
              r_state_q <= R_IDLE;
            end else begin
              r_beat_q <= r_beat_q + 8'd1;
              r_word_q <= r_next_word;
            end
          end
        end

        default: r_state_q <= R_IDLE;
      endcase
    end
  end

  // ---------------------------------------------------------------------------
  // 4. AXI4 Write Channel FSM + Hardware Mailbox Snoop (0x0000_F000..0x0000_F00C)
  // ---------------------------------------------------------------------------
  typedef enum logic [1:0] {
    W_IDLE  = 2'd0,
    W_DATA  = 2'd1,
    W_BWAIT = 2'd2,
    W_BRESP = 2'd3
  } w_state_e;

  w_state_e                w_state_q;
  logic [4:0]              aw_wait_q;
  logic [4:0]              b_lat_q;
  logic [AXI_ID_WIDTH-1:0] w_id_q;
  logic [13:0]             w_word_q;
  logic [7:0]              w_len_q;
  logic [7:0]              w_beat_q;
  logic [1:0]              w_burst_q;

  logic [13:0] w_next_word;
  logic [13:0] w_wrap_mask;

  always_comb begin
    w_wrap_mask = {10'd0, w_len_q[3:0]};
    if (w_burst_q == 2'b10) begin
      w_next_word = (w_word_q & ~w_wrap_mask) | ((w_word_q + 14'd1) & w_wrap_mask);
    end else if (w_burst_q == 2'b01) begin
      w_next_word = w_word_q + 14'd1;
    end else begin
      w_next_word = w_word_q;
    end
  end

  assign axi_awready_o = init_done_q && (w_state_q == W_IDLE) && axi_awvalid_i && (aw_wait_q >= cfg_aw_delay);
  assign axi_wready_o  = (w_state_q == W_DATA);
  assign axi_bvalid_o  = (w_state_q == W_BRESP);
  assign axi_bresp_o   = 2'b00;
  assign axi_bid_o     = w_id_q;

  assign bram_we    = (!init_done_q) ? 1'b1        : ((w_state_q == W_DATA) && axi_wvalid_i);
  assign bram_waddr = (!init_done_q) ? init_addr_q : w_word_q;
  assign bram_wdata = (!init_done_q) ? init_wdata  : axi_wdata_i;
  assign bram_wstrb = (!init_done_q) ? 8'hFF       : axi_wstrb_i;

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      w_state_q    <= W_IDLE;
      aw_wait_q    <= 5'd0;
      b_lat_q      <= 5'd0;
      w_id_q       <= '0;
      w_word_q     <= 14'd0;
      w_len_q      <= 8'd0;
      w_beat_q     <= 8'd0;
      w_burst_q    <= 2'b01;
      mb_test_id_o <= 32'h0;
      mb_sig_o     <= 32'h0;
      mb_fail_o    <= 32'h0;
      mb_done_o    <= 32'h0;
      done_seen_o  <= 1'b0;
    end else begin
      case (w_state_q)
        W_IDLE: begin
          if (init_done_q && axi_awvalid_i) begin
            if (aw_wait_q < cfg_aw_delay) begin
              aw_wait_q <= aw_wait_q + 5'd1;
            end else begin
              aw_wait_q <= 5'd0;
              w_id_q    <= axi_awid_i;
              w_word_q  <= axi_awaddr_i[16:3];
              w_len_q   <= axi_awlen_i;
              w_beat_q  <= 8'd0;
              w_burst_q <= axi_awburst_i;
              w_state_q <= W_DATA;
            end
          end else begin
            aw_wait_q <= 5'd0;
          end
        end

        W_DATA: begin
          if (axi_wvalid_i) begin
            // Snoop mailbox writes: 0x0000_F000..0x0000_F00C (word 0x1E00 & 0x1E01)
            if (w_word_q == 14'h1E00) begin
              if (axi_wstrb_i[3:0] != 4'h0) mb_test_id_o <= axi_wdata_i[31:0];
              if (axi_wstrb_i[7:4] != 4'h0) mb_sig_o     <= axi_wdata_i[63:32];
            end else if (w_word_q == 14'h1E01) begin
              if (axi_wstrb_i[3:0] != 4'h0) mb_fail_o    <= axi_wdata_i[31:0];
              if (axi_wstrb_i[7:4] != 4'h0) begin
                mb_done_o <= axi_wdata_i[63:32];
                if (axi_wdata_i[63:32] == DONE_MAGIC) begin
                  done_seen_o <= 1'b1;
                end
              end
            end

            if (axi_wlast_i || (w_beat_q == w_len_q)) begin
              if (cfg_b_latency > 5'd0) begin
                b_lat_q   <= 5'd1;
                w_state_q <= W_BWAIT;
              end else begin
                w_state_q <= W_BRESP;
              end
            end else begin
              w_beat_q <= w_beat_q + 8'd1;
              w_word_q <= w_next_word;
            end
          end
        end

        W_BWAIT: begin
          if (b_lat_q >= cfg_b_latency) begin
            w_state_q <= W_BRESP;
          end else begin
            b_lat_q <= b_lat_q + 5'd1;
          end
        end

        W_BRESP: begin
          if (axi_bready_i) begin
            w_state_q <= W_IDLE;
          end
        end

        default: w_state_q <= W_IDLE;
      endcase
    end
  end

  assign pass_o = done_seen_o && (mb_fail_o == 32'h0) && (mb_sig_o == GOLDEN_SIG);
  assign fail_o = done_seen_o && !pass_o;

endmodule
