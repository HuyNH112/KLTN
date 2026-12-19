// =============================================================================
// l2_axi_arbiter.sv
// 64-bit L2 AXI4 Memory Bridge & Arbiter
// Combines:
//   - L1 ICache Refill Port  (64-bit Read-Only,  8 beats/line, ID MSB = 1)
//   - L1 DCache Memory Ports (64-bit Read/Write, 8 beats/line, ID MSB = 0)
// into a unified AXI4 Full Master Interface (AXI_DATA_WIDTH = 64, AXI_ID_WIDTH = 5).
// =============================================================================

module l2_axi_arbiter
  import hpdcache_pkg::*;
  import cv32e40p_cache_pkg::*;
#(
  parameter int unsigned AXI_ADDR_WIDTH = 32,
  parameter int unsigned AXI_DATA_WIDTH = 64,
  parameter int unsigned AXI_ID_WIDTH   = Cfg.u.memIdWidth + 1 // 5 bits (MSB splits I$/D$)
) (
  input  logic                        clk_i,
  input  logic                        rst_ni,

  // ---------------------------------------------------------------------------
  // L1 ICache Refill Memory Port (64-bit Read-Only)
  // ---------------------------------------------------------------------------
  input  logic                        ic_mem_req_i,
  input  logic [31:0]                 ic_mem_addr_i,
  input  logic                        ic_mem_we_i,     // Unused (ICache is read-only)
  output logic                        ic_mem_ack_o,
  output logic                        ic_mem_rvalid_o,
  output logic [63:0]                 ic_mem_rdata_o,
  output logic                        ic_mem_err_o,
  output logic                        ic_mem_rlast_o,
  input  logic                        ic_mem_rready_i,

  // ---------------------------------------------------------------------------
  // L1 DCache Memory Port (HPDcache Native Read & Write, 64-bit)
  // ---------------------------------------------------------------------------
  output logic                        dc_mem_req_read_ready_o,
  input  logic                        dc_mem_req_read_valid_i,
  input  hpdcache_mem_req_t           dc_mem_req_read_i,

  input  logic                        dc_mem_resp_read_ready_i,
  output logic                        dc_mem_resp_read_valid_o,
  output hpdcache_mem_resp_r_t        dc_mem_resp_read_o,

  output logic                        dc_mem_req_write_ready_o,
  input  logic                        dc_mem_req_write_valid_i,
  input  hpdcache_mem_req_t           dc_mem_req_write_i,

  output logic                        dc_mem_req_write_data_ready_o,
  input  logic                        dc_mem_req_write_data_valid_i,
  input  hpdcache_mem_req_w_t         dc_mem_req_write_data_i,

  input  logic                        dc_mem_resp_write_ready_i,
  output logic                        dc_mem_resp_write_valid_o,
  output hpdcache_mem_resp_w_t        dc_mem_resp_write_o,

  // ---------------------------------------------------------------------------
  // Unified AXI4 Full Master Interface (to L2 / Main Memory)
  // ---------------------------------------------------------------------------
  // Read Address Channel
  output logic                        axi_arvalid_o,
  input  logic                        axi_arready_i,
  output logic [AXI_ADDR_WIDTH-1:0]   axi_araddr_o,
  output logic [7:0]                  axi_arlen_o,
  output logic [2:0]                  axi_arsize_o,
  output logic [1:0]                  axi_arburst_o,
  output logic                        axi_arlock_o,
  output logic [3:0]                  axi_arcache_o,
  output logic [2:0]                  axi_arprot_o,
  output logic [3:0]                  axi_arqos_o,
  output logic [3:0]                  axi_arregion_o,
  output logic [AXI_ID_WIDTH-1:0]     axi_arid_o,

  // Read Data Channel
  input  logic                        axi_rvalid_i,
  output logic                        axi_rready_o,
  input  logic [AXI_DATA_WIDTH-1:0]   axi_rdata_i,
  input  logic [1:0]                  axi_rresp_i,
  input  logic                        axi_rlast_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_rid_i,

  // Write Address Channel
  output logic                        axi_awvalid_o,
  input  logic                        axi_awready_i,
  output logic [AXI_ADDR_WIDTH-1:0]   axi_awaddr_o,
  output logic [7:0]                  axi_awlen_o,
  output logic [2:0]                  axi_awsize_o,
  output logic [1:0]                  axi_awburst_o,
  output logic                        axi_awlock_o,
  output logic [3:0]                  axi_awcache_o,
  output logic [2:0]                  axi_awprot_o,
  output logic [3:0]                  axi_awqos_o,
  output logic [3:0]                  axi_awregion_o,
  output logic [AXI_ID_WIDTH-1:0]     axi_awid_o,

  // Write Data Channel
  output logic                        axi_wvalid_o,
  input  logic                        axi_wready_i,
  output logic [AXI_DATA_WIDTH-1:0]   axi_wdata_o,
  output logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb_o,
  output logic                        axi_wlast_o,

  // Write Response Channel
  input  logic                        axi_bvalid_i,
  output logic                        axi_bready_o,
  input  logic [1:0]                  axi_bresp_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_bid_i
);

  // ---------------------------------------------------------------------------
  // 1. Read Address (AR) Arbiter with Handshake Lock
  //    Locks the selected requester until (axi_arvalid_o && axi_arready_i)
  //    completes, ensuring strict AXI4 channel stability.
  // ---------------------------------------------------------------------------
  logic ar_locked_q;
  logic ar_sel_dc_q; // 1 = DCache selected, 0 = ICache selected
  logic rr_prio_q;   // 0 = DCache first on tie, 1 = ICache first on tie

  logic ar_sel_dc;

  always_comb begin
    if (ar_locked_q) begin
      ar_sel_dc = ar_sel_dc_q;
    end else if (dc_mem_req_read_valid_i && ic_mem_req_i) begin
      ar_sel_dc = ~rr_prio_q;
    end else if (dc_mem_req_read_valid_i) begin
      ar_sel_dc = 1'b1;
    end else begin
      ar_sel_dc = 1'b0;
    end
  end

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      ar_locked_q <= 1'b0;
      ar_sel_dc_q <= 1'b0;
      rr_prio_q   <= 1'b0;
    end else begin
      if (axi_arvalid_o && axi_arready_i) begin
        ar_locked_q <= 1'b0;
        rr_prio_q   <= ~ar_sel_dc;
      end else if (axi_arvalid_o && !ar_locked_q) begin
        ar_locked_q <= 1'b1;
        ar_sel_dc_q <= ar_sel_dc;
      end
    end
  end

  // AR Output Multiplexer
  always_comb begin
    if (ar_sel_dc) begin
      axi_arvalid_o           = dc_mem_req_read_valid_i;
      axi_araddr_o            = dc_mem_req_read_i.mem_req_addr;
      axi_arlen_o             = dc_mem_req_read_i.mem_req_len;
      axi_arsize_o            = dc_mem_req_read_i.mem_req_size;
      axi_arburst_o           = 2'b01; // INCR
      axi_arlock_o            = 1'b0;
      axi_arcache_o           = dc_mem_req_read_i.mem_req_cacheable ? 4'b1111 : 4'b0000;
      axi_arprot_o            = 3'b000; // Unprivileged, Secure, Data access
      axi_arqos_o             = 4'h0;
      axi_arregion_o          = 4'h0;
      axi_arid_o              = {1'b0, dc_mem_req_read_i.mem_req_id};
      dc_mem_req_read_ready_o = axi_arready_i;
      ic_mem_ack_o            = 1'b0;
    end else begin
      axi_arvalid_o           = ic_mem_req_i;
      axi_araddr_o            = ic_mem_addr_i;
      axi_arlen_o             = 8'd7;   // 64B cacheline = 8 beats
      axi_arsize_o            = 3'b011; // 8 bytes / beat (64-bit)
      axi_arburst_o           = 2'b01;  // INCR
      axi_arlock_o            = 1'b0;
      axi_arcache_o           = 4'b1111; // Normal cacheable Write-Back Allocate
      axi_arprot_o            = 3'b100;  // Unprivileged, Secure, Instruction access
      axi_arqos_o             = 4'h0;
      axi_arregion_o          = 4'h0;
      axi_arid_o              = {1'b1, {Cfg.u.memIdWidth{1'b0}}};
      ic_mem_ack_o            = axi_arready_i;
      dc_mem_req_read_ready_o = 1'b0;
    end
  end

  // ---------------------------------------------------------------------------
  // 2. Read Data (R) Demultiplexer by ID MSB
  // ---------------------------------------------------------------------------
  wire r_is_ic = axi_rid_i[AXI_ID_WIDTH-1];

  assign ic_mem_rvalid_o = axi_rvalid_i && r_is_ic;
  assign ic_mem_rdata_o  = axi_rdata_i;
  assign ic_mem_err_o    = axi_rresp_i[1];
  assign ic_mem_rlast_o  = axi_rlast_i;

  assign dc_mem_resp_read_valid_o             = axi_rvalid_i && !r_is_ic;
  assign dc_mem_resp_read_o.mem_resp_r_id     = axi_rid_i[Cfg.u.memIdWidth-1:0];
  assign dc_mem_resp_read_o.mem_resp_r_data   = axi_rdata_i;
  assign dc_mem_resp_read_o.mem_resp_r_last   = axi_rlast_i;
  assign dc_mem_resp_read_o.mem_resp_r_error  = axi_rresp_i[1] ? HPDCACHE_MEM_RESP_NOK
                                                               : HPDCACHE_MEM_RESP_OK;

  // Route RREADY strictly by RID MSB without combinational dependency on axi_rvalid_i
  assign axi_rready_o = r_is_ic ? ic_mem_rready_i : dc_mem_resp_read_ready_i;

  // ---------------------------------------------------------------------------
  // 3. Write Channels (AW, W, B) - Exclusive to L1 DCache (ICache is Read-Only)
  // ---------------------------------------------------------------------------
  assign axi_awvalid_o            = dc_mem_req_write_valid_i;
  assign dc_mem_req_write_ready_o = axi_awready_i;
  assign axi_awid_o               = {1'b0, dc_mem_req_write_i.mem_req_id};
  assign axi_awaddr_o             = dc_mem_req_write_i.mem_req_addr;
  assign axi_awlen_o              = dc_mem_req_write_i.mem_req_len;
  assign axi_awsize_o             = dc_mem_req_write_i.mem_req_size;
  assign axi_awburst_o            = 2'b01; // INCR
  assign axi_awlock_o             = 1'b0;
  assign axi_awcache_o            = dc_mem_req_write_i.mem_req_cacheable ? 4'b1111 : 4'b0000;
  assign axi_awprot_o             = 3'b000;
  assign axi_awqos_o              = 4'h0;
  assign axi_awregion_o           = 4'h0;

  assign axi_wvalid_o                  = dc_mem_req_write_data_valid_i;
  assign dc_mem_req_write_data_ready_o = axi_wready_i;
  assign axi_wdata_o                   = dc_mem_req_write_data_i.mem_req_w_data;
  assign axi_wstrb_o                   = dc_mem_req_write_data_i.mem_req_w_be;
  assign axi_wlast_o                   = dc_mem_req_write_data_i.mem_req_w_last;

  assign dc_mem_resp_write_valid_o                = axi_bvalid_i;
  assign axi_bready_o                             = dc_mem_resp_write_ready_i;
  assign dc_mem_resp_write_o.mem_resp_w_id        = axi_bid_i[Cfg.u.memIdWidth-1:0];
  assign dc_mem_resp_write_o.mem_resp_w_error     = axi_bresp_i[1] ? HPDCACHE_MEM_RESP_NOK
                                                                   : HPDCACHE_MEM_RESP_OK;
  assign dc_mem_resp_write_o.mem_resp_w_is_atomic = (axi_bresp_i == 2'b01);

endmodule : l2_axi_arbiter
