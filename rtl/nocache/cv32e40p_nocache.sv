// =============================================================================
// cv32e40p_nocache.sv
// Baseline Reference Top-Level: CV32E40P Core WITHOUT L1 ICache / L1 DCache
//
// Connects CV32E40P's 32-bit OBI Instruction & Data ports directly to a unified
// 64-bit AXI4 Full Master port (5-bit ID) via obi_to_axi4_lite64_bridge.
// Uses identical core parameters and external AXI4 interface to cv32e40p_with_cache
// for apples-to-apples performance, AMAT, resource, and Fmax comparison.
// =============================================================================

module cv32e40p_nocache #(
  parameter int unsigned AXI_ADDR_WIDTH = 32,
  parameter int unsigned AXI_DATA_WIDTH = 64,
  parameter int unsigned AXI_ID_WIDTH   = 5
) (
  input  logic                        clk_i,
  input  logic                        rst_ni,
  input  logic [31:0]                 boot_addr_i,

  // Control signals
  input  logic                        fetch_enable_i,
  output logic                        core_sleep_o,

  // Debug Interface
  input  logic                        debug_req_i,
  output logic                        debug_havereset_o,
  output logic                        debug_running_o,
  output logic                        debug_halted_o,

  // External AXI4 Full Interface (to L2 / Main Memory, 64-bit, 5-bit ID)
  output logic                        axi_arvalid_o,
  input  logic                        axi_arready_i,
  output logic [AXI_ADDR_WIDTH-1:0]   axi_araddr_o,
  output logic [7:0]                  axi_arlen_o,
  output logic [2:0]                  axi_arsize_o,
  output logic [1:0]                  axi_arburst_o,
  output logic [AXI_ID_WIDTH-1:0]     axi_arid_o,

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

  output logic                        axi_wvalid_o,
  input  logic                        axi_wready_i,
  output logic [AXI_DATA_WIDTH-1:0]   axi_wdata_o,
  output logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb_o,
  output logic                        axi_wlast_o,

  input  logic                        axi_bvalid_i,
  output logic                        axi_bready_o,
  input  logic [1:0]                  axi_bresp_i,
  input  logic [AXI_ID_WIDTH-1:0]     axi_bid_i,

  // Extended AXI4 Full Sidebands
  output logic                        axi_arlock_o,
  output logic [3:0]                  axi_arcache_o,
  output logic [2:0]                  axi_arprot_o,
  output logic [3:0]                  axi_arqos_o,
  output logic [3:0]                  axi_arregion_o,
  output logic                        axi_awlock_o,
  output logic [3:0]                  axi_awcache_o,
  output logic [2:0]                  axi_awprot_o,
  output logic [3:0]                  axi_awqos_o,
  output logic [3:0]                  axi_awregion_o,

  // Core Static Config, Clock Gate & Interrupt Sidebands (pulp_clock_en_i=0 per Manual v1.8.3 Table 3.2)
  input  logic                        pulp_clock_en_i     = 1'b0,
  input  logic                        scan_cg_en_i        = 1'b0,
  input  logic [31:0]                 mtvec_addr_i        = 32'h0,
  input  logic [31:0]                 dm_halt_addr_i      = 32'h0,
  input  logic [31:0]                 dm_exception_addr_i = 32'h0,
  input  logic [31:0]                 hart_id_i           = 32'h0,
  input  logic [31:0]                 irq_i               = 32'h0,
  output logic                        irq_ack_o,
  output logic [4:0]                  irq_id_o,

  // Bus Error Propagation
  output logic                        instr_err_o,
  output logic                        data_err_o
);

  // Internal OBI Wires (CV32E40P Core <-> No-Cache Bridge)
  logic        instr_req;
  logic        instr_gnt;
  logic        instr_rvalid;
  logic [31:0] instr_addr;
  logic [31:0] instr_rdata;

  logic        data_req;
  logic        data_gnt;
  logic        data_rvalid;
  logic        data_we;
  logic [3:0]  data_be;
  logic [31:0] data_addr;
  logic [31:0] data_wdata;
  logic [31:0] data_rdata;

  // ---------------------------------------------------------------------------
  // 1. CV32E40P Core (Identical Parameters to cv32e40p_with_cache)
  // ---------------------------------------------------------------------------
  cv32e40p_core #(
    .COREV_PULP       (0),
    .COREV_CLUSTER    (0),
    .FPU              (0),
    .FPU_ADDMUL_LAT   (0),
    .FPU_OTHERS_LAT   (0),
    .ZFINX            (0),
    .NUM_MHPMCOUNTERS (1)
  ) u_cv32e40p_core (
    .clk_i               (clk_i),
    .rst_ni              (rst_ni),

    .pulp_clock_en_i     (pulp_clock_en_i),
    .scan_cg_en_i        (scan_cg_en_i),

    .boot_addr_i         (boot_addr_i),
    .mtvec_addr_i        (mtvec_addr_i),
    .dm_halt_addr_i      (dm_halt_addr_i),
    .hart_id_i           (hart_id_i),
    .dm_exception_addr_i (dm_exception_addr_i),

    // Instruction memory interface (OBI)
    .instr_req_o         (instr_req),
    .instr_gnt_i         (instr_gnt),
    .instr_rvalid_i      (instr_rvalid),
    .instr_addr_o        (instr_addr),
    .instr_rdata_i       (instr_rdata),

    // Data memory interface (OBI)
    .data_req_o          (data_req),
    .data_gnt_i          (data_gnt),
    .data_rvalid_i       (data_rvalid),
    .data_we_o           (data_we),
    .data_be_o           (data_be),
    .data_addr_o         (data_addr),
    .data_wdata_o        (data_wdata),
    .data_rdata_i        (data_rdata),

    // APU interface (unused)
    .apu_busy_o          (),
    .apu_req_o           (),
    .apu_gnt_i           (1'b0),
    .apu_operands_o      (),
    .apu_op_o            (),
    .apu_flags_o         (),
    .apu_rvalid_i        (1'b0),
    .apu_result_i        (32'h0),
    .apu_flags_i         (5'h0),

    // Interrupts
    .irq_i               (irq_i),
    .irq_ack_o           (irq_ack_o),
    .irq_id_o            (irq_id_o),

    // Debug interface
    .debug_req_i         (debug_req_i),
    .debug_havereset_o   (debug_havereset_o),
    .debug_running_o     (debug_running_o),
    .debug_halted_o      (debug_halted_o),

    // CPU control signals
    .fetch_enable_i      (fetch_enable_i),
    .core_sleep_o        (core_sleep_o)
  );

  // ---------------------------------------------------------------------------
  // 2. Direct OBI-to-AXI4 64-bit Bridge (No Cache)
  // ---------------------------------------------------------------------------
  obi_to_axi4_lite64_bridge #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH)
  ) u_obi_axi_bridge (
    .clk_i          (clk_i),
    .rst_ni         (rst_ni),

    .instr_req_i    (instr_req),
    .instr_gnt_o    (instr_gnt),
    .instr_rvalid_o (instr_rvalid),
    .instr_addr_i   (instr_addr),
    .instr_rdata_o  (instr_rdata),
    .instr_err_o    (instr_err_o),

    .data_req_i     (data_req),
    .data_gnt_o     (data_gnt),
    .data_rvalid_o  (data_rvalid),
    .data_we_i      (data_we),
    .data_be_i      (data_be),
    .data_addr_i    (data_addr),
    .data_wdata_i   (data_wdata),
    .data_rdata_o   (data_rdata),
    .data_err_o     (data_err_o),

    .axi_arvalid_o  (axi_arvalid_o),
    .axi_arready_i  (axi_arready_i),
    .axi_araddr_o   (axi_araddr_o),
    .axi_arlen_o    (axi_arlen_o),
    .axi_arsize_o   (axi_arsize_o),
    .axi_arburst_o  (axi_arburst_o),
    .axi_arid_o     (axi_arid_o),
    .axi_arlock_o   (axi_arlock_o),
    .axi_arcache_o  (axi_arcache_o),
    .axi_arprot_o   (axi_arprot_o),
    .axi_arqos_o    (axi_arqos_o),
    .axi_arregion_o (axi_arregion_o),

    .axi_rvalid_i   (axi_rvalid_i),
    .axi_rready_o   (axi_rready_o),
    .axi_rdata_i    (axi_rdata_i),
    .axi_rresp_i    (axi_rresp_i),
    .axi_rlast_i    (axi_rlast_i),
    .axi_rid_i      (axi_rid_i),

    .axi_awvalid_o  (axi_awvalid_o),
    .axi_awready_i  (axi_awready_i),
    .axi_awaddr_o   (axi_awaddr_o),
    .axi_awlen_o    (axi_awlen_o),
    .axi_awsize_o   (axi_awsize_o),
    .axi_awburst_o  (axi_awburst_o),
    .axi_awid_o     (axi_awid_o),
    .axi_awlock_o   (axi_awlock_o),
    .axi_awcache_o  (axi_awcache_o),
    .axi_awprot_o   (axi_awprot_o),
    .axi_awqos_o    (axi_awqos_o),
    .axi_awregion_o (axi_awregion_o),

    .axi_wvalid_o   (axi_wvalid_o),
    .axi_wready_i   (axi_wready_i),
    .axi_wdata_o    (axi_wdata_o),
    .axi_wstrb_o    (axi_wstrb_o),
    .axi_wlast_o    (axi_wlast_o),

    .axi_bvalid_i   (axi_bvalid_i),
    .axi_bready_o   (axi_bready_o),
    .axi_bresp_i    (axi_bresp_i),
    .axi_bid_i      (axi_bid_i)
  );

endmodule : cv32e40p_nocache
