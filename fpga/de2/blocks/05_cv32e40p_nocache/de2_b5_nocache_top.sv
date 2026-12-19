// 4-pin DE2 EP2C35 Characterization Top for cv32e40p_nocache (Full Core + AXI4)
module de2_b5_nocache_top (
  input  logic CLOCK_50,
  input  logic KEY0,
  input  logic SW0,
  output logic LEDR0
);
  typedef struct packed {
    logic        fetch_enable;
    logic [31:0] boot_addr;
    logic [31:0] mtvec_addr;
    logic [31:0] dm_halt_addr;
    logic [31:0] dm_exception_addr;
    logic [31:0] hart_id;
    logic [31:0] irq;
    logic        debug_req;
    logic        axi_arready;
    logic        axi_rvalid;
    logic [63:0] axi_rdata;
    logic [1:0]  axi_rresp;
    logic        axi_rlast;
    logic [4:0]  axi_rid;
    logic        axi_awready;
    logic        axi_wready;
    logic        axi_bvalid;
    logic [1:0]  axi_bresp;
    logic [4:0]  axi_bid;
  } nc_in_t;

  typedef struct packed {
    logic        core_sleep;
    logic        irq_ack;
    logic [4:0]  irq_id;
    logic        debug_havereset;
    logic        debug_running;
    logic        debug_halted;
    logic        axi_arvalid;
    logic [31:0] axi_araddr;
    logic [7:0]  axi_arlen;
    logic [2:0]  axi_arsize;
    logic [1:0]  axi_arburst;
    logic [4:0]  axi_arid;
    logic        axi_rready;
    logic        axi_awvalid;
    logic [31:0] axi_awaddr;
    logic [7:0]  axi_awlen;
    logic [2:0]  axi_awsize;
    logic [1:0]  axi_awburst;
    logic [4:0]  axi_awid;
    logic        axi_wvalid;
    logic [63:0] axi_wdata;
    logic [7:0]  axi_wstrb;
    logic        axi_wlast;
    logic        axi_bready;
    logic        instr_err;
    logic        data_err;
  } nc_out_t;

  localparam int IN_W  = $bits(nc_in_t);
  localparam int OUT_W = $bits(nc_out_t);

  logic [IN_W-1:0]  in_sr;
  nc_in_t           in_s;
  nc_out_t          out_s;
  logic [OUT_W-1:0] out_v;

  assign in_s  = in_sr;
  assign out_v = out_s;

  always_ff @(posedge CLOCK_50 or negedge KEY0) begin
    if (!KEY0) begin
      in_sr <= '0;
      LEDR0 <= 1'b0;
    end else begin
      in_sr <= {in_sr[IN_W-2:0], SW0 ^ (^out_v)};
      LEDR0 <= ^out_v;
    end
  end

  cv32e40p_nocache u_cv32e40p_nocache (
    .clk_i               (CLOCK_50),
    .rst_ni              (KEY0),
    .pulp_clock_en_i     (1'b0),
    .scan_cg_en_i        (1'b0),
    .boot_addr_i         (in_s.boot_addr),
    .mtvec_addr_i        (in_s.mtvec_addr),
    .dm_halt_addr_i      (in_s.dm_halt_addr),
    .hart_id_i           (in_s.hart_id),
    .dm_exception_addr_i (in_s.dm_exception_addr),
    .fetch_enable_i      (in_s.fetch_enable),
    .core_sleep_o        (out_s.core_sleep),
    .irq_i               (in_s.irq),
    .irq_ack_o           (out_s.irq_ack),
    .irq_id_o            (out_s.irq_id),
    .debug_req_i         (in_s.debug_req),
    .debug_havereset_o   (out_s.debug_havereset),
    .debug_running_o     (out_s.debug_running),
    .debug_halted_o      (out_s.debug_halted),
    .axi_arvalid_o       (out_s.axi_arvalid),
    .axi_arready_i       (in_s.axi_arready),
    .axi_araddr_o        (out_s.axi_araddr),
    .axi_arlen_o         (out_s.axi_arlen),
    .axi_arsize_o        (out_s.axi_arsize),
    .axi_arburst_o       (out_s.axi_arburst),
    .axi_arid_o          (out_s.axi_arid),
    .axi_rvalid_i        (in_s.axi_rvalid),
    .axi_rready_o        (out_s.axi_rready),
    .axi_rdata_i         (in_s.axi_rdata),
    .axi_rresp_i         (in_s.axi_rresp),
    .axi_rlast_i         (in_s.axi_rlast),
    .axi_rid_i           (in_s.axi_rid),
    .axi_awvalid_o       (out_s.axi_awvalid),
    .axi_awready_i       (in_s.axi_awready),
    .axi_awaddr_o        (out_s.axi_awaddr),
    .axi_awlen_o         (out_s.axi_awlen),
    .axi_awsize_o        (out_s.axi_awsize),
    .axi_awburst_o       (out_s.axi_awburst),
    .axi_awid_o          (out_s.axi_awid),
    .axi_wvalid_o        (out_s.axi_wvalid),
    .axi_wready_i        (in_s.axi_wready),
    .axi_wdata_o         (out_s.axi_wdata),
    .axi_wstrb_o         (out_s.axi_wstrb),
    .axi_wlast_o         (out_s.axi_wlast),
    .axi_bvalid_i        (in_s.axi_bvalid),
    .axi_bready_o        (out_s.axi_bready),
    .axi_bresp_i         (in_s.axi_bresp),
    .axi_bid_i           (in_s.axi_bid),
    .instr_err_o         (out_s.instr_err),
    .data_err_o          (out_s.data_err)
  );
endmodule
