// =============================================================================
// cv32e40p_with_cache.sv
// Integrated Top-Level: CV32E40P Core + L1 ICache + L1 HPDcache + 64-bit AXI4 L2 Arbiter
//
// Architecture:
//   - CPU Instruction Fetch (32-bit OBI) -> icache_top (Direct Native OBI)
//   - CPU Data LSU          (32-bit OBI) -> obi_to_hpdcache_adapter (Port 0) -> hpdcache (Native)
//   - ICache Refill (64-bit) & HPDcache Read/Write (64-bit) -> l2_axi_arbiter -> AXI4 Full (64-bit, 5-bit ID)
// =============================================================================

module cv32e40p_with_cache #(
  parameter int unsigned AXI_ADDR_WIDTH     = 32,
  parameter int unsigned AXI_DATA_WIDTH     = 64,
  parameter int unsigned AXI_ID_WIDTH       = 5,
  parameter logic [31:0] UNCACHED_BASE_ADDR = 32'h1000_0000,
  parameter logic [31:0] UNCACHED_ADDR_MASK = 32'hF000_0000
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

  // Core Static Config, Clock Gate & Interrupt Sidebands (defaults preserve backward compat)
  input  logic                        pulp_clock_en_i      = 1'b1,
  input  logic                        scan_cg_en_i         = 1'b0,
  input  logic [31:0]                 mtvec_addr_i         = 32'h0,
  input  logic [31:0]                 dm_halt_addr_i       = 32'h0,
  input  logic [31:0]                 dm_exception_addr_i  = 32'h0,
  input  logic [31:0]                 hart_id_i            = 32'h0,
  input  logic [31:0]                 irq_i                = 32'h0,
  output logic                        irq_ack_o,
  output logic [4:0]                  irq_id_o,

  // Cache Flush, Error Propagation, Uncacheable & Prefetcher Sidebands
  input  logic                        ic_flush_req_i       = 1'b0,
  output logic                        ic_flush_ack_o,
  output logic                        ic_instr_err_o,
  output logic                        dc_data_err_o,
  input  logic                        dc_wbuf_flush_i      = 1'b0,
  output logic                        dc_wbuf_empty_o,
  input  logic                        cfg_prefetch_en_i    = 1'b0,
  input  logic [31:0]                 cfg_prefetch_base_i  = 32'h0000_0400,
  input  logic [31:0]                 cfg_prefetch_limit_i = 32'h0001_FFC0,
  input  logic                        cfg_default_wb_i     = 1'b1,
  input  logic                        ext_uncacheable_i    = 1'b0,

  // Telemetry Events for Smoke / UVM Verification
  output logic                        evt_ic_hit_o,
  output logic                        evt_ic_miss_o,
  output logic                        evt_dc_read_miss_o,
  output logic                        evt_dc_write_miss_o,
  output logic                        evt_dc_uncached_req_o,
  output logic                        evt_dc_prefetch_req_o,
  output logic                        evt_domino_fire_o
);

  import hpdcache_pkg::*;
  import cv32e40p_cache_pkg::*;

  // ---------------------------------------------------------------------------
  // 1. CPU <-> L1 Cache OBI Signals
  // ---------------------------------------------------------------------------
  // Instruction Fetch (OBI -> icache_top)
  logic        instr_req;
  logic        instr_gnt;
  logic        instr_rvalid;
  logic [31:0] instr_addr;
  logic [31:0] instr_rdata;

  // Data LSU (OBI -> obi_to_hpdcache_adapter)
  logic        data_req;
  logic        data_gnt;
  logic        data_rvalid;
  logic        data_we;
  logic [3:0]  data_be;
  logic [31:0] data_addr;
  logic [31:0] data_wdata;
  logic [31:0] data_rdata;
  logic        data_uncacheable;

  // Latched demand metadata & prefetcher miss/hit-training events
  logic [31:0] dc_latched_addr;
  logic        dc_latched_uncacheable;
  logic        dc_evt_read_miss;
  logic        dc_hit_read_valid;
  logic [31:0] dc_hit_read_addr;

  // ---------------------------------------------------------------------------
  // 2. HPDcache Native Core Interface Signals (Unpacked across nRequesters = 2)
  // ---------------------------------------------------------------------------
  logic          dc_core_req_valid [Cfg.u.nRequesters];
  logic          dc_core_req_ready [Cfg.u.nRequesters];
  hpdcache_req_t dc_core_req       [Cfg.u.nRequesters];
  logic          dc_core_req_abort [Cfg.u.nRequesters];
  hpdcache_tag_t dc_core_req_tag   [Cfg.u.nRequesters];
  hpdcache_pma_t dc_core_req_pma   [Cfg.u.nRequesters];
  logic          dc_core_rsp_valid [Cfg.u.nRequesters];
  hpdcache_rsp_t dc_core_rsp       [Cfg.u.nRequesters];

  // Uncacheable PMA decode (MMIO / Peripheral aperture + external override)
  assign data_uncacheable = ext_uncacheable_i ||
                            ((data_addr & UNCACHED_ADDR_MASK) == UNCACHED_BASE_ADDR);

  // ---------------------------------------------------------------------------
  // 3. L1 Caches <-> L2 AXI Arbiter 64-bit Memory Signals
  // ---------------------------------------------------------------------------
  // ICache 64-bit refill interface
  logic        ic_mem_req;
  logic [31:0] ic_mem_addr;
  logic        ic_mem_we;
  logic        ic_mem_ack;
  logic        ic_mem_rvalid;
  logic [63:0] ic_mem_rdata;
  logic        ic_mem_err;
  logic        ic_mem_rlast;
  logic        ic_mem_rready;

  // HPDcache 64-bit read/write memory interface
  logic                 dc_mem_req_read_ready;
  logic                 dc_mem_req_read_valid;
  hpdcache_mem_req_t    dc_mem_req_read;

  logic                 dc_mem_resp_read_ready;
  logic                 dc_mem_resp_read_valid;
  hpdcache_mem_resp_r_t dc_mem_resp_read;

  logic                 dc_mem_req_write_ready;
  logic                 dc_mem_req_write_valid;
  hpdcache_mem_req_t    dc_mem_req_write;

  logic                 dc_mem_req_write_data_ready;
  logic                 dc_mem_req_write_data_valid;
  hpdcache_mem_req_w_t  dc_mem_req_write_data;

  logic                 dc_mem_resp_write_ready;
  logic                 dc_mem_resp_write_valid;
  hpdcache_mem_resp_w_t dc_mem_resp_write;

  // ---------------------------------------------------------------------------
  // 4. CV32E40P Core Instantiation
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

    // Instruction memory interface (OBI) -> L1 ICache
    .instr_req_o         (instr_req),
    .instr_gnt_i         (instr_gnt),
    .instr_rvalid_i      (instr_rvalid),
    .instr_addr_o        (instr_addr),
    .instr_rdata_i       (instr_rdata),

    // Data memory interface (OBI) -> OBI-to-HPDcache Adapter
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
  // 5. L1 Instruction Cache (Direct Native OBI, Pipelined Hit Mode)
  // ---------------------------------------------------------------------------
  icache_top #(
    .PIPELINED_GNT (1'b1)
  ) u_icache (
    .clk_i          (clk_i),
    .rst_ni         (rst_ni),

    .instr_req_i    (instr_req),
    .instr_addr_i   (instr_addr[31:2]),
    .instr_gnt_o    (instr_gnt),
    .instr_rvalid_o (instr_rvalid),
    .instr_rdata_o  (instr_rdata),
    .instr_err_o    (ic_instr_err_o),

    .mem_req_o      (ic_mem_req),
    .mem_addr_o     (ic_mem_addr),
    .mem_we_o       (ic_mem_we),
    .mem_ack_i      (ic_mem_ack),
    .mem_rvalid_i   (ic_mem_rvalid),
    .mem_rdata_i    (ic_mem_rdata),
    .mem_rready_o   (ic_mem_rready),

    .flush_req_i    (ic_flush_req_i),
    .flush_ack_o    (ic_flush_ack_o),
    .mem_err_i      (ic_mem_err),
    .hit_o          (evt_ic_hit_o),
    .miss_o         (evt_ic_miss_o)
  );

  // ---------------------------------------------------------------------------
  // 6. OBI Data <-> HPDcache Native Port 0 Adapter + Domino Prefetcher Port 1
  // ---------------------------------------------------------------------------
  obi_to_hpdcache_adapter #(
    .REQ_SID (DCACHE_PORT_DEMAND)
  ) u_obi_to_hpdcache (
    .clk_i                 (clk_i),
    .rst_ni                (rst_ni),
    .uncacheable_i         (data_uncacheable),
    .evt_read_miss_i       (dc_evt_read_miss),

    .obi_req_i             (data_req),
    .obi_gnt_o             (data_gnt),
    .obi_addr_i            (data_addr),
    .obi_we_i              (data_we),
    .obi_be_i              (data_be),
    .obi_wdata_i           (data_wdata),
    .obi_rvalid_o          (data_rvalid),
    .obi_rdata_o           (data_rdata),
    .obi_err_o             (dc_data_err_o),

    .latched_addr_o        (dc_latched_addr),
    .latched_uncacheable_o (dc_latched_uncacheable),
    .hit_read_valid_o      (dc_hit_read_valid),
    .hit_read_addr_o       (dc_hit_read_addr),

    .hpd_req_valid_o       (dc_core_req_valid[DCACHE_PORT_DEMAND]),
    .hpd_req_ready_i       (dc_core_req_ready[DCACHE_PORT_DEMAND]),
    .hpd_req_o             (dc_core_req[DCACHE_PORT_DEMAND]),
    .hpd_req_abort_o       (dc_core_req_abort[DCACHE_PORT_DEMAND]),
    .hpd_req_tag_o         (dc_core_req_tag[DCACHE_PORT_DEMAND]),
    .hpd_req_pma_o         (dc_core_req_pma[DCACHE_PORT_DEMAND]),
    .hpd_rsp_valid_i       (dc_core_rsp_valid[DCACHE_PORT_DEMAND]),
    .hpd_rsp_i             (dc_core_rsp[DCACHE_PORT_DEMAND])
  );

  domino_hpdcache_bridge #(
    .REQ_SID (DCACHE_PORT_PREFETCH)
  ) u_domino_bridge (
    .clk_i                 (clk_i),
    .rst_ni                (rst_ni),
    .cfg_prefetch_en_i     (cfg_prefetch_en_i),
    .prefetch_base_i       (cfg_prefetch_base_i),
    .prefetch_limit_i      (cfg_prefetch_limit_i),

    .evt_cache_read_miss_i (dc_evt_read_miss),
    .miss_addr_i           (dc_latched_addr),
    .miss_uncacheable_i    (dc_latched_uncacheable),
    .evt_cache_read_hit_i  (dc_hit_read_valid),
    .hit_addr_i            (dc_hit_read_addr),

    .hpd_req_valid_o       (dc_core_req_valid[DCACHE_PORT_PREFETCH]),
    .hpd_req_ready_i       (dc_core_req_ready[DCACHE_PORT_PREFETCH]),
    .hpd_req_o             (dc_core_req[DCACHE_PORT_PREFETCH]),
    .hpd_req_abort_o       (dc_core_req_abort[DCACHE_PORT_PREFETCH]),
    .hpd_req_tag_o         (dc_core_req_tag[DCACHE_PORT_PREFETCH]),
    .hpd_req_pma_o         (dc_core_req_pma[DCACHE_PORT_PREFETCH]),
    .hpd_rsp_valid_i       (dc_core_rsp_valid[DCACHE_PORT_PREFETCH]),
    .hpd_rsp_i             (dc_core_rsp[DCACHE_PORT_PREFETCH]),

    .dbg_domino_fire_o     (evt_domino_fire_o)
  );

  // ---------------------------------------------------------------------------
  // 7. L1 Data Cache (Native HPDcache)
  // ---------------------------------------------------------------------------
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
    .clk_i                               (clk_i),
    .rst_ni                              (rst_ni),

    .wbuf_flush_i                        (dc_wbuf_flush_i),

    // Core Interface
    .core_req_valid_i                    (dc_core_req_valid),
    .core_req_ready_o                    (dc_core_req_ready),
    .core_req_i                          (dc_core_req),
    .core_req_abort_i                    (dc_core_req_abort),
    .core_req_tag_i                      (dc_core_req_tag),
    .core_req_pma_i                      (dc_core_req_pma),
    .core_rsp_valid_o                    (dc_core_rsp_valid),
    .core_rsp_o                          (dc_core_rsp),

    // Memory Interface (Read)
    .mem_req_read_ready_i                (dc_mem_req_read_ready),
    .mem_req_read_valid_o                (dc_mem_req_read_valid),
    .mem_req_read_o                      (dc_mem_req_read),
    .mem_resp_read_ready_o               (dc_mem_resp_read_ready),
    .mem_resp_read_valid_i               (dc_mem_resp_read_valid),
    .mem_resp_read_i                     (dc_mem_resp_read),

    // Memory Interface (Write)
    .mem_req_write_ready_i               (dc_mem_req_write_ready),
    .mem_req_write_valid_o               (dc_mem_req_write_valid),
    .mem_req_write_o                     (dc_mem_req_write),
    .mem_req_write_data_ready_i          (dc_mem_req_write_data_ready),
    .mem_req_write_data_valid_o          (dc_mem_req_write_data_valid),
    .mem_req_write_data_o                (dc_mem_req_write_data),
    .mem_resp_write_ready_o              (dc_mem_resp_write_ready),
    .mem_resp_write_valid_i              (dc_mem_resp_write_valid),
    .mem_resp_write_i                    (dc_mem_resp_write),

    // Coherency Invalidation (unused in single-core L1)
    .mem_resp_read_inval_i               (1'b0),
    .mem_resp_read_inval_nline_i         ('0),

    // Status & Performance Events
    .wbuf_empty_o                        (dc_wbuf_empty_o),
    .evt_cache_write_miss_o              (evt_dc_write_miss_o),
    .evt_cache_read_miss_o               (dc_evt_read_miss),
    .evt_uncached_req_o                  (evt_dc_uncached_req_o),
    .evt_cmo_req_o                       (),
    .evt_write_req_o                     (),
    .evt_read_req_o                      (),
    .evt_prefetch_req_o                  (evt_dc_prefetch_req_o),
    .evt_req_on_hold_o                   (),
    .evt_rtab_rollback_o                 (),
    .evt_stall_refill_o                  (),
    .evt_stall_o                         (),
    .evt_scrub_complete_o                (),
    .evt_cache_dat_cor_err_o             (),
    .evt_cache_dat_unc_err_o             (),
    .evt_cache_dir_cor_err_o             (),
    .evt_cache_dir_unc_err_o             (),

    // Runtime Configuration (matches frozen DC-001..DC-008 defaults)
    .cfg_enable_i                        (1'b1),
    .cfg_wbuf_threshold_i                (DEFAULT_WBUF_THRESHOLD),
    .cfg_wbuf_reset_timecnt_on_write_i   (1'b1),
    .cfg_wbuf_sequential_waw_i           (1'b0),
    .cfg_wbuf_inhibit_write_coalescing_i (1'b0),
    .cfg_prefetch_updt_plru_i            (1'b0),
    .cfg_error_on_cacheable_amo_i        (1'b1),
    .cfg_rtab_single_entry_i             (1'b0),
    .cfg_default_wb_i                    (cfg_default_wb_i),
    .cfg_scrub_enable_i                  (1'b0),
    .cfg_scrub_period_i                  (6'd0),
    .cfg_scrub_restart_i                 (1'b0)
  );

  assign evt_dc_read_miss_o = dc_evt_read_miss;

  // ---------------------------------------------------------------------------
  // 8. Unified L2 64-bit AXI4 Bridge & Arbiter
  // ---------------------------------------------------------------------------
  l2_axi_arbiter #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH)
  ) u_l2_axi_arbiter (
    .clk_i                         (clk_i),
    .rst_ni                        (rst_ni),

    // ICache Port
    .ic_mem_req_i                  (ic_mem_req),
    .ic_mem_addr_i                 (ic_mem_addr),
    .ic_mem_we_i                   (ic_mem_we),
    .ic_mem_ack_o                  (ic_mem_ack),
    .ic_mem_rvalid_o               (ic_mem_rvalid),
    .ic_mem_rdata_o                (ic_mem_rdata),
    .ic_mem_err_o                  (ic_mem_err),
    .ic_mem_rlast_o                (ic_mem_rlast),
    .ic_mem_rready_i               (ic_mem_rready),

    // DCache Port
    .dc_mem_req_read_ready_o       (dc_mem_req_read_ready),
    .dc_mem_req_read_valid_i       (dc_mem_req_read_valid),
    .dc_mem_req_read_i             (dc_mem_req_read),
    .dc_mem_resp_read_ready_i      (dc_mem_resp_read_ready),
    .dc_mem_resp_read_valid_o      (dc_mem_resp_read_valid),
    .dc_mem_resp_read_o            (dc_mem_resp_read),

    .dc_mem_req_write_ready_o      (dc_mem_req_write_ready),
    .dc_mem_req_write_valid_i      (dc_mem_req_write_valid),
    .dc_mem_req_write_i            (dc_mem_req_write),
    .dc_mem_req_write_data_ready_o (dc_mem_req_write_data_ready),
    .dc_mem_req_write_data_valid_i (dc_mem_req_write_data_valid),
    .dc_mem_req_write_data_i       (dc_mem_req_write_data),
    .dc_mem_resp_write_ready_i     (dc_mem_resp_write_ready),
    .dc_mem_resp_write_valid_o     (dc_mem_resp_write_valid),
    .dc_mem_resp_write_o           (dc_mem_resp_write),

    // External AXI4 Full Interface
    .axi_arvalid_o                 (axi_arvalid_o),
    .axi_arready_i                 (axi_arready_i),
    .axi_araddr_o                  (axi_araddr_o),
    .axi_arlen_o                   (axi_arlen_o),
    .axi_arsize_o                  (axi_arsize_o),
    .axi_arburst_o                 (axi_arburst_o),
    .axi_arlock_o                  (axi_arlock_o),
    .axi_arcache_o                 (axi_arcache_o),
    .axi_arprot_o                  (axi_arprot_o),
    .axi_arqos_o                   (axi_arqos_o),
    .axi_arregion_o                (axi_arregion_o),
    .axi_arid_o                    (axi_arid_o),

    .axi_rvalid_i                  (axi_rvalid_i),
    .axi_rready_o                  (axi_rready_o),
    .axi_rdata_i                   (axi_rdata_i),
    .axi_rresp_i                   (axi_rresp_i),
    .axi_rlast_i                   (axi_rlast_i),
    .axi_rid_i                     (axi_rid_i),

    .axi_awvalid_o                 (axi_awvalid_o),
    .axi_awready_i                 (axi_awready_i),
    .axi_awaddr_o                  (axi_awaddr_o),
    .axi_awlen_o                   (axi_awlen_o),
    .axi_awsize_o                  (axi_awsize_o),
    .axi_awburst_o                 (axi_awburst_o),
    .axi_awlock_o                  (axi_awlock_o),
    .axi_awcache_o                 (axi_awcache_o),
    .axi_awprot_o                  (axi_awprot_o),
    .axi_awqos_o                   (axi_awqos_o),
    .axi_awregion_o                (axi_awregion_o),
    .axi_awid_o                    (axi_awid_o),

    .axi_wvalid_o                  (axi_wvalid_o),
    .axi_wready_i                  (axi_wready_i),
    .axi_wdata_o                   (axi_wdata_o),
    .axi_wstrb_o                   (axi_wstrb_o),
    .axi_wlast_o                   (axi_wlast_o),

    .axi_bvalid_i                  (axi_bvalid_i),
    .axi_bready_o                  (axi_bready_o),
    .axi_bresp_i                   (axi_bresp_i),
    .axi_bid_i                     (axi_bid_i)
  );

endmodule
