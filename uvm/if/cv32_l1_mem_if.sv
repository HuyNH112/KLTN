// =============================================================================
// cv32_l1_mem_if.sv
// 64-bit AXI4 Full L2 Bus Interface (ID_WIDTH = 5) + Slave Stress Knobs
// Matches cv32e40p_with_cache Master Port & L1 Arbiter Split Views
// =============================================================================

interface cv32_l1_mem_if;
  timeunit 1ns;
  timeprecision 1ps;

  localparam int unsigned AXI_ADDR_WIDTH = 32;
  localparam int unsigned AXI_DATA_WIDTH = 64;
  localparam int unsigned AXI_ID_WIDTH   = 5;

  // ---------------------------------------------------------------------------
  // 1. Physical 64-bit AXI4 Full Channels (DUT <-> L2 Slave VIP)
  // ---------------------------------------------------------------------------
  // Read Address (AR)
  logic                        axi_arvalid;
  logic                        axi_arready;
  logic [AXI_ADDR_WIDTH-1:0]   axi_araddr;
  logic [7:0]                  axi_arlen;
  logic [2:0]                  axi_arsize;
  logic [1:0]                  axi_arburst;
  logic [AXI_ID_WIDTH-1:0]     axi_arid;
  logic                        axi_arlock;
  logic [3:0]                  axi_arcache;
  logic [2:0]                  axi_arprot;
  logic [3:0]                  axi_arqos;
  logic [3:0]                  axi_arregion;

  // Read Data (R)
  logic                        axi_rvalid;
  logic                        axi_rready;
  logic [AXI_DATA_WIDTH-1:0]   axi_rdata;
  logic [1:0]                  axi_rresp;
  logic                        axi_rlast;
  logic [AXI_ID_WIDTH-1:0]     axi_rid;

  // Write Address (AW)
  logic                        axi_awvalid;
  logic                        axi_awready;
  logic [AXI_ADDR_WIDTH-1:0]   axi_awaddr;
  logic [7:0]                  axi_awlen;
  logic [2:0]                  axi_awsize;
  logic [1:0]                  axi_awburst;
  logic [AXI_ID_WIDTH-1:0]     axi_awid;
  logic                        axi_awlock;
  logic [3:0]                  axi_awcache;
  logic [2:0]                  axi_awprot;
  logic [3:0]                  axi_awqos;
  logic [3:0]                  axi_awregion;

  // Write Data (W)
  logic                        axi_wvalid;
  logic                        axi_wready;
  logic [AXI_DATA_WIDTH-1:0]   axi_wdata;
  logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb;
  logic                        axi_wlast;

  // Write Response (B)
  logic                        axi_bvalid;
  logic                        axi_bready;
  logic [1:0]                  axi_bresp;
  logic [AXI_ID_WIDTH-1:0]     axi_bid;

  // ---------------------------------------------------------------------------
  // 2. Dynamic AXI4 Slave Stress & Fault-Injection Controls (Driven by UVM)
  // ---------------------------------------------------------------------------
  int                          cfg_ar_delay;
  int                          cfg_r_latency;
  int                          cfg_r_beat_gap;
  int                          cfg_aw_delay;
  int                          cfg_w_delay;
  int                          cfg_b_latency;
  logic                        cfg_interleave_r;
  logic                        cfg_b_reorder;
  int                          cfg_b_id0_extra;

  logic                        cfg_err_r_en;
  logic [31:0]                 cfg_err_r_addr;
  logic [31:0]                 cfg_err_r_mask;
  logic [1:0]                  cfg_err_r_resp;

  logic                        cfg_err_b_en;
  logic [31:0]                 cfg_err_b_addr;
  logic [31:0]                 cfg_err_b_mask;
  logic [1:0]                  cfg_err_b_resp;

  // Slave Telemetry & SVA Counters Observed by UVM Sequences/Scoreboard
  int                          stat_mmio_rd_cnt;
  int                          stat_mmio_wr_cnt;
  int                          stat_err_r_cnt;
  int                          stat_err_b_cnt;
  int                          stat_b_reorder_cnt;
  int                          cov_aw_before_w_cnt;
  int                          cov_w_before_aw_cnt;
  logic [31:0]                 last_mmio_wdata;
  logic [3:0]                  last_mmio_arcache;
  logic [3:0]                  last_mmio_awcache;

  // ---------------------------------------------------------------------------
  // 3. Decoded ICache / DCache Split Views (Compatibility with UVM Monitors)
  //    ICache uses ID[4] == 1'b1 (5'b10000); DCache uses ID[4] == 1'b0
  // ---------------------------------------------------------------------------
  logic                        ic_l1_read_req_valid;
  logic                        ic_l1_read_req_ready;
  logic [31:0]                 ic_l1_read_req_addr;
  logic                        ic_l1_read_rsp_valid;
  logic                        ic_l1_read_rsp_ready;
  logic [63:0]                 ic_l1_read_rsp_data;
  logic                        ic_l1_read_rsp_last;
  logic [1:0]                  ic_l1_read_rsp_error;

  logic                        dcache_mem_read_valid;
  logic                        dcache_mem_read_ready;
  logic [31:0]                 dcache_mem_read_addr;
  logic [7:0]                  dcache_mem_read_len;
  logic [3:0]                  dcache_mem_read_id;
  logic                        dcache_mem_read_uncached;
  logic                        dcache_mem_read_rsp_valid;
  logic                        dcache_mem_read_rsp_ready;
  logic [63:0]                 dcache_mem_read_rsp_data;
  logic                        dcache_mem_read_rsp_last;
  logic [1:0]                  dcache_mem_read_rsp_error;
  logic [3:0]                  dcache_mem_read_rsp_id;

  logic                        dcache_mem_write_valid;
  logic                        dcache_mem_write_ready;
  logic [31:0]                 dcache_mem_write_addr;
  logic [7:0]                  dcache_mem_write_len;
  logic [3:0]                  dcache_mem_write_id;
  logic                        dcache_mem_write_uncached;
  logic                        dcache_mem_write_data_valid;
  logic                        dcache_mem_write_data_ready;
  logic [63:0]                 dcache_mem_write_data;
  logic [7:0]                  dcache_mem_write_be;
  logic                        dcache_mem_write_last;
  logic                        dcache_mem_write_resp_valid;
  logic                        dcache_mem_write_resp_ready;
  logic [1:0]                  dcache_mem_write_resp_error;
  logic [3:0]                  dcache_mem_write_resp_id;

endinterface : cv32_l1_mem_if
