// =============================================================================
// axi4_bram_l2_slave.sv
// Lightweight Synthesizable 64-bit AXI4 Full On-Chip L2 Block RAM Controller
// Connects directly to cv32e40p_with_cache's unified AXI4 Full master port for
// FPGA standalone prototyping without heavy AXI crossbar/interconnect overhead.
//
// Features:
// - Single-port synchronous byte-enable Block RAM inference (Quartus & Vivado)
// - Supports 1-beat uncacheable access (ARLEN/AWLEN=0) and 8-beat cacheline
//   INCR bursts (ARLEN/AWLEN=7, SIZE=3'b011)
// - Preserves full AXI4 ID reflection (RID == ARID, BID == AWID)
// - Optional INIT_HEX parameter for $readmemh initialization
// =============================================================================

module axi4_bram_l2_slave #(
  parameter int unsigned AXI_ADDR_WIDTH = 32,
  parameter int unsigned AXI_DATA_WIDTH = 64,
  parameter int unsigned AXI_ID_WIDTH   = 5,
  parameter int unsigned MEM_WORDS      = 8192, // 8192 x 8B = 64 KB on-chip BRAM
  parameter string       INIT_HEX       = ""
) (
  input  logic                          clk_i,
  input  logic                          rst_ni,

  // Read Address Channel
  input  logic                          axi_arvalid_i,
  output logic                          axi_arready_o,
  input  logic [AXI_ADDR_WIDTH-1:0]     axi_araddr_i,
  input  logic [7:0]                    axi_arlen_i,
  input  logic [2:0]                    axi_arsize_i,
  input  logic [1:0]                    axi_arburst_i,
  input  logic                          axi_arlock_i,
  input  logic [3:0]                    axi_arcache_i,
  input  logic [2:0]                    axi_arprot_i,
  input  logic [3:0]                    axi_arqos_i,
  input  logic [3:0]                    axi_arregion_i,
  input  logic [AXI_ID_WIDTH-1:0]       axi_arid_i,

  // Read Data Channel
  output logic                          axi_rvalid_o,
  input  logic                          axi_rready_i,
  output logic [AXI_DATA_WIDTH-1:0]     axi_rdata_o,
  output logic [1:0]                    axi_rresp_o,
  output logic                          axi_rlast_o,
  output logic [AXI_ID_WIDTH-1:0]       axi_rid_o,

  // Write Address Channel
  input  logic                          axi_awvalid_i,
  output logic                          axi_awready_o,
  input  logic [AXI_ADDR_WIDTH-1:0]     axi_awaddr_i,
  input  logic [7:0]                    axi_awlen_i,
  input  logic [2:0]                    axi_awsize_i,
  input  logic [1:0]                    axi_awburst_i,
  input  logic                          axi_awlock_i,
  input  logic [3:0]                    axi_awcache_i,
  input  logic [2:0]                    axi_awprot_i,
  input  logic [3:0]                    axi_awqos_i,
  input  logic [3:0]                    axi_awregion_i,
  input  logic [AXI_ID_WIDTH-1:0]       axi_awid_i,

  // Write Data Channel
  input  logic                          axi_wvalid_i,
  output logic                          axi_wready_o,
  input  logic [AXI_DATA_WIDTH-1:0]     axi_wdata_i,
  input  logic [AXI_DATA_WIDTH/8-1:0]   axi_wstrb_i,
  input  logic                          axi_wlast_i,

  // Write Response Channel
  output logic                          axi_bvalid_o,
  input  logic                          axi_bready_i,
  output logic [1:0]                    axi_bresp_o,
  output logic [AXI_ID_WIDTH-1:0]       axi_bid_o
);

  localparam int unsigned STRB_W     = AXI_DATA_WIDTH / 8;
  localparam int unsigned ADDR_LSB   = $clog2(STRB_W);
  localparam int unsigned MEM_ADDR_W = $clog2(MEM_WORDS);

  logic _unused_sidebands;
  assign _unused_sidebands = &{1'b0,
    axi_araddr_i, axi_arsize_i, axi_arburst_i, axi_arlock_i,
    axi_arcache_i, axi_arprot_i, axi_arqos_i, axi_arregion_i,
    axi_awaddr_i, axi_awsize_i, axi_awburst_i, axi_awlock_i,
    axi_awcache_i, axi_awprot_i, axi_awqos_i, axi_awregion_i
  };

  // Single-Port Byte-Enable Block RAM
  (* ramstyle = "no_rw_check" *) logic [STRB_W-1:0][7:0] mem [MEM_WORDS];
  logic [AXI_DATA_WIDTH-1:0] bram_rdata_q;

  initial begin
    `ifndef SYNTHESIS
      for (int i = 0; i < MEM_WORDS; i++) begin
        mem[i] = '0;
      end
      bram_rdata_q = '0;
    `endif
    if (INIT_HEX != "") begin
      $readmemh(INIT_HEX, mem);
    end
  end

  // Active Read & Write transaction registers
  logic                    ar_active_q;
  logic [MEM_ADDR_W-1:0]   ar_word_addr_q;
  logic [7:0]              ar_beats_left_q;
  logic [AXI_ID_WIDTH-1:0] ar_id_q;

  logic                    r_valid_q;
  logic                    r_last_q;
  logic [AXI_ID_WIDTH-1:0] r_id_q;

  logic                    aw_active_q;
  logic [MEM_ADDR_W-1:0]   aw_word_addr_q;
  logic [7:0]              aw_beats_left_q;
  logic [AXI_ID_WIDTH-1:0] aw_id_q;

  logic                    b_valid_q;
  logic [AXI_ID_WIDTH-1:0] b_id_q;

  // Handshakes: strictly registered readiness (0 combinational dependencies between channels)
  assign axi_arready_o = rst_ni && !ar_active_q && !r_valid_q;
  assign axi_awready_o = rst_ni && !aw_active_q && !b_valid_q;
  assign axi_wready_o  = rst_ni && aw_active_q && !b_valid_q;

  // Single-port BRAM access: either 1 write beat OR 1 read beat per cycle
  logic                  wr_beat_fire;
  logic                  rd_beat_issue;
  logic [MEM_ADDR_W-1:0] bram_addr;

  assign wr_beat_fire  = aw_active_q && axi_wvalid_i && axi_wready_o;
  assign rd_beat_issue = !wr_beat_fire && ar_active_q && (!r_valid_q || axi_rready_i);
  assign bram_addr     = wr_beat_fire ? aw_word_addr_q : ar_word_addr_q;

`ifdef SYNTHESIS
  always_ff @(posedge clk_i) begin
`else
  always @(posedge clk_i) begin
`endif
    if (wr_beat_fire) begin
      for (int b = 0; b < STRB_W; b++) begin
        if (axi_wstrb_i[b]) begin
          mem[bram_addr][b] <= axi_wdata_i[b*8 +: 8];
        end
      end
    end else if (rd_beat_issue) begin
      bram_rdata_q <= mem[bram_addr];
    end
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      ar_active_q     <= 1'b0;
      ar_word_addr_q  <= '0;
      ar_beats_left_q <= 8'd0;
      ar_id_q         <= '0;

      r_valid_q       <= 1'b0;
      r_last_q        <= 1'b0;
      r_id_q          <= '0;

      aw_active_q     <= 1'b0;
      aw_word_addr_q  <= '0;
      aw_beats_left_q <= 8'd0;
      aw_id_q         <= '0;

      b_valid_q       <= 1'b0;
      b_id_q          <= '0;
    end else begin
      // Consume R beat when handshake completes (unless immediately replaced below)
      if (r_valid_q && axi_rready_i) begin
        r_valid_q <= 1'b0;
      end

      if (b_valid_q && axi_bready_i) begin
        b_valid_q <= 1'b0;
      end

      // Accept new AR burst
      if (axi_arvalid_i && axi_arready_o) begin
        ar_active_q     <= 1'b1;
        ar_word_addr_q  <= axi_araddr_i[ADDR_LSB +: MEM_ADDR_W];
        ar_beats_left_q <= axi_arlen_i;
        ar_id_q         <= axi_arid_i;
      end

      // Issue next read beat from synchronous BRAM
      if (rd_beat_issue) begin
        r_valid_q      <= 1'b1;
        r_last_q       <= (ar_beats_left_q == 8'd0);
        r_id_q         <= ar_id_q;
        ar_word_addr_q <= ar_word_addr_q + MEM_ADDR_W'(1);
        if (ar_beats_left_q == 8'd0) begin
          ar_active_q <= 1'b0;
        end else begin
          ar_beats_left_q <= ar_beats_left_q - 8'd1;
        end
      end

      // Accept new AW burst
      if (axi_awvalid_i && axi_awready_o) begin
        aw_active_q     <= 1'b1;
        aw_word_addr_q  <= axi_awaddr_i[ADDR_LSB +: MEM_ADDR_W];
        aw_beats_left_q <= axi_awlen_i;
        aw_id_q         <= axi_awid_i;
      end

      // Consume W beat
      if (wr_beat_fire) begin
        aw_word_addr_q <= aw_word_addr_q + MEM_ADDR_W'(1);
        if (axi_wlast_i || (aw_beats_left_q == 8'd0)) begin
          aw_active_q <= 1'b0;
          b_valid_q   <= 1'b1;
          b_id_q      <= aw_id_q;
        end else begin
          aw_beats_left_q <= aw_beats_left_q - 8'd1;
        end
      end
    end
  end

  assign axi_rvalid_o = rst_ni && r_valid_q;
  assign axi_rdata_o  = bram_rdata_q;
  assign axi_rresp_o  = 2'b00; // OKAY
  assign axi_rlast_o  = r_last_q;
  assign axi_rid_o    = r_id_q;

  assign axi_bvalid_o = rst_ni && b_valid_q;
  assign axi_bresp_o  = 2'b00; // OKAY
  assign axi_bid_o    = b_id_q;

endmodule : axi4_bram_l2_slave
