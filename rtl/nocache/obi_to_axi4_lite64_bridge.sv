// =============================================================================
// obi_to_axi4_lite64_bridge.sv
// Minimal, Synthesizable No-Cache Bridge:
//   - CV32E40P Instruction OBI (32-bit Read-Only)  -> AXI4 AR/R (ARID[4] = 1)
//   - CV32E40P Data OBI        (32-bit Read/Write) -> AXI4 AR/R & AW/W/B (ID[4] = 0)
//   - Unified 64-bit AXI4 Full Master Port (1-beat transfers, ARLEN/AWLEN = 0)
//   - Zero combinational loops, strict AXI4 channel stability, Quartus 18.1 safe
// =============================================================================

module obi_to_axi4_lite64_bridge #(
  parameter int unsigned AXI_ADDR_WIDTH = 32,
  parameter int unsigned AXI_DATA_WIDTH = 64,
  parameter int unsigned AXI_ID_WIDTH   = 5
) (
  input  logic                        clk_i,
  input  logic                        rst_ni,

  // Instruction OBI (32-bit Read-Only from CV32E40P)
  input  logic                        instr_req_i,
  output logic                        instr_gnt_o,
  output logic                        instr_rvalid_o,
  input  logic [31:0]                 instr_addr_i,
  output logic [31:0]                 instr_rdata_o,
  output logic                        instr_err_o,

  // Data OBI (32-bit Read/Write from CV32E40P)
  input  logic                        data_req_i,
  output logic                        data_gnt_o,
  output logic                        data_rvalid_o,
  input  logic                        data_we_i,
  input  logic [3:0]                  data_be_i,
  input  logic [31:0]                 data_addr_i,
  input  logic [31:0]                 data_wdata_i,
  output logic [31:0]                 data_rdata_o,
  output logic                        data_err_o,

  // Unified AXI4 Full Master Interface (64-bit, 5-bit ID)
  output logic                        axi_arvalid_o,
  input  logic                        axi_arready_i,
  output logic [AXI_ADDR_WIDTH-1:0]   axi_araddr_o,
  output logic [7:0]                  axi_arlen_o,
  output logic [2:0]                  axi_arsize_o,
  output logic [1:0]                  axi_arburst_o,
  output logic [AXI_ID_WIDTH-1:0]     axi_arid_o,
  output logic                        axi_arlock_o,
  output logic [3:0]                  axi_arcache_o,
  output logic [2:0]                  axi_arprot_o,
  output logic [3:0]                  axi_arqos_o,
  output logic [3:0]                  axi_arregion_o,

  input  logic                        axi_rvalid_i,
  output logic                        axi_rready_o,
  input  logic [AXI_DATA_WIDTH-1:0]   axi_rdata_i,
  input  logic [1:0]                  axi_rresp_i,
  input  logic                        axi_rlast_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_rid_i,

  output logic                        axi_awvalid_o,
  input  logic                        axi_awready_i,
  output logic [AXI_ADDR_WIDTH-1:0]   axi_awaddr_o,
  output logic [7:0]                  axi_awlen_o,
  output logic [2:0]                  axi_awsize_o,
  output logic [1:0]                  axi_awburst_o,
  output logic [AXI_ID_WIDTH-1:0]     axi_awid_o,
  output logic                        axi_awlock_o,
  output logic [3:0]                  axi_awcache_o,
  output logic [2:0]                  axi_awprot_o,
  output logic [3:0]                  axi_awqos_o,
  output logic [3:0]                  axi_awregion_o,

  output logic                        axi_wvalid_o,
  input  logic                        axi_wready_i,
  output logic [AXI_DATA_WIDTH-1:0]   axi_wdata_o,
  output logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb_o,
  output logic                        axi_wlast_o,

  input  logic                        axi_bvalid_i,
  output logic                        axi_bready_o,
  input  logic [1:0]                  axi_bresp_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_bid_i
);

  // ---------------------------------------------------------------------------
  // State Encodings
  // ---------------------------------------------------------------------------
  typedef enum logic [1:0] {
    I_IDLE   = 2'd0,
    I_AR     = 2'd1,
    I_WAIT_R = 2'd2
  } i_state_e;

  typedef enum logic [2:0] {
    D_IDLE   = 3'd0,
    D_AR     = 3'd1,
    D_WAIT_R = 3'd2,
    D_AW_W   = 3'd3,
    D_WAIT_B = 3'd4
  } d_state_e;

  i_state_e    i_state_q;
  logic [31:0] i_addr_q;
  logic        i_lane_q;

  d_state_e    d_state_q;
  logic [31:0] d_addr_q;
  logic        d_lane_q;
  logic [63:0] d_wdata_q;
  logic [7:0]  d_wstrb_q;
  logic        aw_done_q;
  logic        w_done_q;

  // AR 2:1 Arbiter with Handshake Lock
  logic        ar_locked_q;
  logic        ar_sel_d_q;   // 1 = Data selected, 0 = Instr selected
  logic        rr_prio_q;    // 0 = Data priority on tie, 1 = Instr priority on tie

  logic        i_ar_req;
  logic        d_ar_req;
  logic        ar_sel_d;
  logic        ar_fire;
  logic        i_ar_fire;
  logic        d_ar_fire;

  logic        i_r_fire;
  logic        d_r_fire;
  logic        aw_fire;
  logic        w_fire;
  logic        b_fire;

  logic        _unused_axi_in;
  assign _unused_axi_in = &{1'b0, axi_rlast_i, axi_bid_i, axi_rid_i[AXI_ID_WIDTH-2:0]};

  // ---------------------------------------------------------------------------
  // OBI Grants (Registered-State Only -> Zero Combinational Loop)
  // ---------------------------------------------------------------------------
  assign instr_gnt_o = (i_state_q == I_IDLE);
  assign data_gnt_o  = (d_state_q == D_IDLE);

  // ---------------------------------------------------------------------------
  // AR Channel Arbitration & Handshake Lock
  // ---------------------------------------------------------------------------
  assign i_ar_req = (i_state_q == I_AR);
  assign d_ar_req = (d_state_q == D_AR);

  always_comb begin
    if (ar_locked_q) begin
      ar_sel_d = ar_sel_d_q;
    end else if (i_ar_req && d_ar_req) begin
      ar_sel_d = !rr_prio_q;
    end else begin
      ar_sel_d = d_ar_req;
    end
  end

  assign axi_arvalid_o  = i_ar_req || d_ar_req;
  assign axi_araddr_o   = ar_sel_d ? d_addr_q : i_addr_q;
  assign axi_arlen_o    = 8'd0;          // 1-beat single transfer
  assign axi_arsize_o   = 3'b010;        // 4 bytes (32-bit word)
  assign axi_arburst_o  = 2'b01;         // INCR
  assign axi_arid_o     = ar_sel_d ? {1'b0, {(AXI_ID_WIDTH-1){1'b0}}}
                                   : {1'b1, {(AXI_ID_WIDTH-1){1'b0}}};
  assign axi_arlock_o   = 1'b0;
  assign axi_arcache_o  = 4'b0000;       // Device Non-bufferable / Uncacheable
  assign axi_arprot_o   = ar_sel_d ? 3'b000 : 3'b100; // Instruction vs Data
  assign axi_arqos_o    = 4'b0000;
  assign axi_arregion_o = 4'b0000;

  assign ar_fire   = axi_arvalid_o && axi_arready_i;
  assign i_ar_fire = ar_fire && !ar_sel_d;
  assign d_ar_fire = ar_fire &&  ar_sel_d;

  // ---------------------------------------------------------------------------
  // R Channel Routing (Split by RID MSB: 1 = Instr, 0 = Data)
  // ---------------------------------------------------------------------------
  assign axi_rready_o = 1'b1;

  assign i_r_fire = (i_state_q == I_WAIT_R) && axi_rvalid_i &&  axi_rid_i[AXI_ID_WIDTH-1];
  assign d_r_fire = (d_state_q == D_WAIT_R) && axi_rvalid_i && !axi_rid_i[AXI_ID_WIDTH-1];

  assign instr_rvalid_o = i_r_fire;
  assign instr_rdata_o  = i_lane_q ? axi_rdata_i[63:32] : axi_rdata_i[31:0];
  assign instr_err_o    = i_r_fire && (axi_rresp_i != 2'b00);

  // ---------------------------------------------------------------------------
  // AW / W / B Channels (Data Write Only)
  // ---------------------------------------------------------------------------
  assign axi_awvalid_o  = (d_state_q == D_AW_W) && !aw_done_q;
  assign axi_awaddr_o   = d_addr_q;
  assign axi_awlen_o    = 8'd0;          // 1-beat single transfer
  assign axi_awsize_o   = 3'b010;        // 4 bytes
  assign axi_awburst_o  = 2'b01;         // INCR
  assign axi_awid_o     = '0;            // ID MSB = 0 (Data)
  assign axi_awlock_o   = 1'b0;
  assign axi_awcache_o  = 4'b0000;
  assign axi_awprot_o   = 3'b000;
  assign axi_awqos_o    = 4'b0000;
  assign axi_awregion_o = 4'b0000;

  assign axi_wvalid_o   = (d_state_q == D_AW_W) && !w_done_q;
  assign axi_wdata_o    = d_wdata_q;
  assign axi_wstrb_o    = d_wstrb_q;
  assign axi_wlast_o    = 1'b1;

  assign axi_bready_o   = (d_state_q == D_WAIT_B);

  assign aw_fire = axi_awvalid_o && axi_awready_i;
  assign w_fire  = axi_wvalid_o  && axi_wready_i;
  assign b_fire  = (d_state_q == D_WAIT_B) && axi_bvalid_i;

  assign data_rvalid_o = d_r_fire || b_fire;
  assign data_rdata_o  = d_lane_q ? axi_rdata_i[63:32] : axi_rdata_i[31:0];
  assign data_err_o    = (d_r_fire && (axi_rresp_i != 2'b00)) ||
                         (b_fire   && (axi_bresp_i != 2'b00));

  // ---------------------------------------------------------------------------
  // Sequential State Updates
  // ---------------------------------------------------------------------------
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      i_state_q   <= I_IDLE;
      i_addr_q    <= 32'h0;
      i_lane_q    <= 1'b0;

      d_state_q   <= D_IDLE;
      d_addr_q    <= 32'h0;
      d_lane_q    <= 1'b0;
      d_wdata_q   <= 64'h0;
      d_wstrb_q   <= 8'h0;
      aw_done_q   <= 1'b0;
      w_done_q    <= 1'b0;

      ar_locked_q <= 1'b0;
      ar_sel_d_q  <= 1'b0;
      rr_prio_q   <= 1'b0;
    end else begin
      // AR Handshake Lock & Round-Robin Priority Update
      if (axi_arvalid_o && !axi_arready_i) begin
        ar_locked_q <= 1'b1;
        ar_sel_d_q  <= ar_sel_d;
      end else if (ar_fire) begin
        ar_locked_q <= 1'b0;
        rr_prio_q   <= ar_sel_d;
      end

      // Instruction Channel FSM
      unique case (i_state_q)
        I_IDLE: begin
          if (instr_req_i && instr_gnt_o) begin
            i_addr_q  <= {instr_addr_i[31:2], 2'b00};
            i_lane_q  <= instr_addr_i[2];
            i_state_q <= I_AR;
          end
        end

        I_AR: begin
          if (i_ar_fire) begin
            i_state_q <= I_WAIT_R;
          end
        end

        I_WAIT_R: begin
          if (i_r_fire) begin
            i_state_q <= I_IDLE;
          end
        end

        default: i_state_q <= I_IDLE;
      endcase

      // Data Channel FSM
      unique case (d_state_q)
        D_IDLE: begin
          if (data_req_i && data_gnt_o) begin
            d_addr_q <= {data_addr_i[31:2], 2'b00};
            d_lane_q <= data_addr_i[2];
            if (data_we_i) begin
              if (data_addr_i[2]) begin
                d_wdata_q <= {data_wdata_i, 32'h0};
                d_wstrb_q <= {data_be_i, 4'b0000};
              end else begin
                d_wdata_q <= {32'h0, data_wdata_i};
                d_wstrb_q <= {4'b0000, data_be_i};
              end
              aw_done_q <= 1'b0;
              w_done_q  <= 1'b0;
              d_state_q <= D_AW_W;
            end else begin
              d_state_q <= D_AR;
            end
          end
        end

        D_AR: begin
          if (d_ar_fire) begin
            d_state_q <= D_WAIT_R;
          end
        end

        D_WAIT_R: begin
          if (d_r_fire) begin
            d_state_q <= D_IDLE;
          end
        end

        D_AW_W: begin
          if (aw_fire) aw_done_q <= 1'b1;
          if (w_fire)  w_done_q  <= 1'b1;
          if ((aw_done_q || aw_fire) && (w_done_q || w_fire)) begin
            d_state_q <= D_WAIT_B;
          end
        end

        D_WAIT_B: begin
          if (b_fire) begin
            d_state_q <= D_IDLE;
          end
        end

        default: d_state_q <= D_IDLE;
      endcase
    end
  end

endmodule : obi_to_axi4_lite64_bridge
