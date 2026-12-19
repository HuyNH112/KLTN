// =============================================================================
// de10_soc_top.sv
// DE10-Standard (Cyclone V 5CSXFC6D6F31C6) Runnable SoC Top-Level Wrapper
// Connects CV32E40P (With L1 Cache + Domino OR No-Cache) to 128 KB M10K AXI4 L2
// and physical DE10-Standard I/O (CLOCK_50, KEY, SW, LEDR, HEX0..HEX5).
// =============================================================================

module de10_soc_top #(
  parameter bit    USE_CACHE = 1'b1,
  parameter bit    SIM_FAST  = 1'b0,
  parameter string HEX_DIR   = "C:/KLTN/work/fpga/soc_de10"
) (
  input  logic       CLOCK_50,
  input  logic [3:0] KEY,      // Active-low push-buttons: KEY[0]=Reset, KEY[1]=Start
  input  logic [9:0] SW,       // SW[0]=PF_EN, SW[2:1]=LAT_SEL, SW[4:3]=HEX_MODE
  output logic [9:0] LEDR,
  output logic [6:0] HEX0,
  output logic [6:0] HEX1,
  output logic [6:0] HEX2,
  output logic [6:0] HEX3,
  output logic [6:0] HEX4,
  output logic [6:0] HEX5
);

  localparam int unsigned AXI_ADDR_WIDTH = 32;
  localparam int unsigned AXI_DATA_WIDTH = 64;
  localparam int unsigned AXI_ID_WIDTH   = 5;
  localparam logic [31:0] BOOT_ADDR      = 32'h0000_0100;

  // Unused board inputs tied off cleanly
  logic _unused_io;
  assign _unused_io = &{1'b0, KEY[3:2], SW[9:5]};

  // ---------------------------------------------------------------------------
  // 1. Reset Synchronizer (KEY[0] active-low) & Start Control (KEY[1] active-low)
  // ---------------------------------------------------------------------------
  logic [1:0] rst_sync_q;
  logic       rst_n;
  always_ff @(posedge CLOCK_50 or negedge KEY[0]) begin
    if (!KEY[0]) rst_sync_q <= 2'b00;
    else         rst_sync_q <= {rst_sync_q[0], 1'b1};
  end
  assign rst_n = rst_sync_q[1];

  logic [1:0]  start_sync_q;
  logic [19:0] start_db_q;
  logic [1:0]  pf_sync_q;
  logic [1:0]  lat_sync0_q, lat_sync1_q;
  logic        fetch_enable_q;
  logic        bram_init_done;
  wire         cpu_fetch_en = fetch_enable_q && bram_init_done;
  localparam logic [19:0] DB_LIMIT = SIM_FAST ? 20'd2 : 20'd1_000_000; // 20 ms @ 50 MHz

  always_ff @(posedge CLOCK_50 or negedge rst_n) begin
    if (!rst_n) begin
      start_sync_q   <= 2'b11;
      start_db_q     <= 20'd0;
      pf_sync_q      <= 2'b00;
      lat_sync0_q    <= 2'b00;
      lat_sync1_q    <= 2'b00;
      fetch_enable_q <= 1'b0;
    end else begin
      start_sync_q <= {start_sync_q[0], KEY[1]};
      pf_sync_q    <= {pf_sync_q[0], SW[0]};
      lat_sync0_q  <= {lat_sync0_q[0], SW[1]};
      lat_sync1_q  <= {lat_sync1_q[0], SW[2]};
      // 20 ms debounced sticky fetch_enable when KEY[1] is pressed (active-low)
      if (!start_sync_q[1]) begin
        if (start_db_q >= DB_LIMIT) begin
          fetch_enable_q <= 1'b1;
        end else begin
          start_db_q <= start_db_q + 20'd1;
        end
      end else begin
        start_db_q <= 20'd0;
      end
    end
  end

  wire       cfg_pf_en   = pf_sync_q[1];
  wire [1:0] latency_sel = {lat_sync1_q[1], lat_sync0_q[1]};

  // ---------------------------------------------------------------------------
  // 2. Internal AXI4 Full 64-bit Bus (CPU/Cache <-> 128 KB M10K L2 BRAM)
  // ---------------------------------------------------------------------------
  logic                        axi_arvalid, axi_arready;
  logic [AXI_ADDR_WIDTH-1:0]   axi_araddr;
  logic [7:0]                  axi_arlen;
  logic [2:0]                  axi_arsize;
  logic [1:0]                  axi_arburst;
  logic [AXI_ID_WIDTH-1:0]     axi_arid;

  logic                        axi_rvalid, axi_rready;
  logic [AXI_DATA_WIDTH-1:0]   axi_rdata;
  logic [1:0]                  axi_rresp;
  logic                        axi_rlast;
  logic [AXI_ID_WIDTH-1:0]     axi_rid;

  logic                        axi_awvalid, axi_awready;
  logic [AXI_ADDR_WIDTH-1:0]   axi_awaddr;
  logic [7:0]                  axi_awlen;
  logic [2:0]                  axi_awsize;
  logic [1:0]                  axi_awburst;
  logic [AXI_ID_WIDTH-1:0]     axi_awid;

  logic                        axi_wvalid, axi_wready;
  logic [AXI_DATA_WIDTH-1:0]   axi_wdata;
  logic [AXI_DATA_WIDTH/8-1:0] axi_wstrb;
  logic                        axi_wlast;

  logic                        axi_bvalid, axi_bready;
  logic [1:0]                  axi_bresp;
  logic [AXI_ID_WIDTH-1:0]     axi_bid;

  logic core_sleep;
  logic evt_domino_fire;

  // ---------------------------------------------------------------------------
  // 3. CPU Core Instantiation (With L1 Cache + Domino OR No-Cache Baseline)
  // ---------------------------------------------------------------------------
  generate
    if (USE_CACHE) begin : gen_with_cache
      // Mark mailbox page 0x0000_F000..0x0000_FFFF uncacheable so mailbox
      // writes propagate immediately to axi4_bram_l2_slave snoop registers
      cv32e40p_with_cache #(
        .AXI_ADDR_WIDTH     (AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH     (AXI_DATA_WIDTH),
        .AXI_ID_WIDTH       (AXI_ID_WIDTH),
        .UNCACHED_BASE_ADDR (32'h0000_F000),
        .UNCACHED_ADDR_MASK (32'hFFFF_F000)
      ) u_cpu (
        .clk_i                 (CLOCK_50),
        .rst_ni                (rst_n),
        .boot_addr_i           (BOOT_ADDR),
        .fetch_enable_i        (cpu_fetch_en),
        .core_sleep_o          (core_sleep),

        .debug_req_i           (1'b0),
        .debug_havereset_o     (),
        .debug_running_o       (),
        .debug_halted_o        (),

        .axi_arvalid_o         (axi_arvalid),
        .axi_arready_i         (axi_arready),
        .axi_araddr_o          (axi_araddr),
        .axi_arlen_o           (axi_arlen),
        .axi_arsize_o          (axi_arsize),
        .axi_arburst_o         (axi_arburst),
        .axi_arid_o            (axi_arid),

        .axi_rvalid_i          (axi_rvalid),
        .axi_rready_o          (axi_rready),
        .axi_rdata_i           (axi_rdata),
        .axi_rresp_i           (axi_rresp),
        .axi_rlast_i           (axi_rlast),
        .axi_rid_i             (axi_rid),

        .axi_awvalid_o         (axi_awvalid),
        .axi_awready_i         (axi_awready),
        .axi_awaddr_o          (axi_awaddr),
        .axi_awlen_o           (axi_awlen),
        .axi_awsize_o          (axi_awsize),
        .axi_awburst_o         (axi_awburst),
        .axi_awid_o            (axi_awid),

        .axi_wvalid_o          (axi_wvalid),
        .axi_wready_i          (axi_wready),
        .axi_wdata_o           (axi_wdata),
        .axi_wstrb_o           (axi_wstrb),
        .axi_wlast_o           (axi_wlast),

        .axi_bvalid_i          (axi_bvalid),
        .axi_bready_o          (axi_bready),
        .axi_bresp_i           (axi_bresp),
        .axi_bid_i             (axi_bid),

        .axi_arlock_o          (),
        .axi_arcache_o         (),
        .axi_arprot_o          (),
        .axi_arqos_o           (),
        .axi_arregion_o        (),
        .axi_awlock_o          (),
        .axi_awcache_o         (),
        .axi_awprot_o          (),
        .axi_awqos_o           (),
        .axi_awregion_o        (),

        .pulp_clock_en_i       (1'b0),
        .scan_cg_en_i          (1'b0),
        .mtvec_addr_i          (32'h0),
        .dm_halt_addr_i        (32'h0),
        .dm_exception_addr_i   (32'h0),
        .hart_id_i             (32'h0),
        .irq_i                 (32'h0),
        .irq_ack_o             (),
        .irq_id_o              (),

        .ic_flush_req_i        (1'b0),
        .ic_flush_ack_o        (),
        .ic_instr_err_o        (),
        .dc_data_err_o         (),
        .dc_wbuf_flush_i       (1'b0),
        .dc_wbuf_empty_o       (),
        .cfg_prefetch_en_i     (cfg_pf_en),
        .cfg_prefetch_base_i   (32'h0000_0400),
        .cfg_prefetch_limit_i  (32'h0001_FFC0),
        .cfg_default_wb_i      (1'b1),
        .ext_uncacheable_i     (1'b0),

        .evt_ic_hit_o          (),
        .evt_ic_miss_o         (),
        .evt_dc_read_miss_o    (),
        .evt_dc_write_miss_o   (),
        .evt_dc_uncached_req_o (),
        .evt_dc_prefetch_req_o (),
        .evt_domino_fire_o     (evt_domino_fire)
      );
    end else begin : gen_nocache
      cv32e40p_nocache #(
        .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
        .AXI_ID_WIDTH   (AXI_ID_WIDTH)
      ) u_cpu (
        .clk_i               (CLOCK_50),
        .rst_ni              (rst_n),
        .boot_addr_i         (BOOT_ADDR),
        .fetch_enable_i      (cpu_fetch_en),
        .core_sleep_o        (core_sleep),

        .debug_req_i         (1'b0),
        .debug_havereset_o   (),
        .debug_running_o     (),
        .debug_halted_o      (),

        .axi_arvalid_o       (axi_arvalid),
        .axi_arready_i       (axi_arready),
        .axi_araddr_o        (axi_araddr),
        .axi_arlen_o         (axi_arlen),
        .axi_arsize_o        (axi_arsize),
        .axi_arburst_o       (axi_arburst),
        .axi_arid_o          (axi_arid),

        .axi_rvalid_i        (axi_rvalid),
        .axi_rready_o        (axi_rready),
        .axi_rdata_i         (axi_rdata),
        .axi_rresp_i         (axi_rresp),
        .axi_rlast_i         (axi_rlast),
        .axi_rid_i           (axi_rid),

        .axi_awvalid_o       (axi_awvalid),
        .axi_awready_i       (axi_awready),
        .axi_awaddr_o        (axi_awaddr),
        .axi_awlen_o         (axi_awlen),
        .axi_awsize_o        (axi_awsize),
        .axi_awburst_o       (axi_awburst),
        .axi_awid_o          (axi_awid),

        .axi_wvalid_o        (axi_wvalid),
        .axi_wready_i        (axi_wready),
        .axi_wdata_o         (axi_wdata),
        .axi_wstrb_o         (axi_wstrb),
        .axi_wlast_o         (axi_wlast),

        .axi_bvalid_i        (axi_bvalid),
        .axi_bready_o        (axi_bready),
        .axi_bresp_i         (axi_bresp),
        .axi_bid_i           (axi_bid),

        .axi_arlock_o        (),
        .axi_arcache_o       (),
        .axi_arprot_o        (),
        .axi_arqos_o         (),
        .axi_arregion_o      (),
        .axi_awlock_o        (),
        .axi_awcache_o       (),
        .axi_awprot_o        (),
        .axi_awqos_o         (),
        .axi_awregion_o      (),

        .pulp_clock_en_i     (1'b0),
        .scan_cg_en_i        (1'b0),
        .mtvec_addr_i        (32'h0),
        .dm_halt_addr_i      (32'h0),
        .dm_exception_addr_i (32'h0),
        .hart_id_i           (32'h0),
        .irq_i               (32'h0),
        .irq_ack_o           (),
        .irq_id_o            (),
        .instr_err_o         (),
        .data_err_o          ()
      );
      assign evt_domino_fire = 1'b0;
    end
  endgenerate

  // ---------------------------------------------------------------------------
  // 4. 128 KB M10K BRAM AXI4 L2 Slave + Mailbox Snoop
  // ---------------------------------------------------------------------------
  logic [31:0] mb_test_id, mb_sig, mb_fail, mb_done;
  logic        done_seen, pass_flag, fail_flag;

  axi4_bram_l2_slave #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH),
    .HEX_DIR        (HEX_DIR)
  ) u_l2_bram (
    .clk_i          (CLOCK_50),
    .rst_ni         (rst_n),
    .latency_sel_i  (latency_sel),

    .axi_arvalid_i  (axi_arvalid),
    .axi_arready_o  (axi_arready),
    .axi_araddr_i   (axi_araddr),
    .axi_arlen_i    (axi_arlen),
    .axi_arsize_i   (axi_arsize),
    .axi_arburst_i  (axi_arburst),
    .axi_arid_i     (axi_arid),

    .axi_rvalid_o   (axi_rvalid),
    .axi_rready_i   (axi_rready),
    .axi_rdata_o    (axi_rdata),
    .axi_rresp_o    (axi_rresp),
    .axi_rlast_o    (axi_rlast),
    .axi_rid_o      (axi_rid),

    .axi_awvalid_i  (axi_awvalid),
    .axi_awready_o  (axi_awready),
    .axi_awaddr_i   (axi_awaddr),
    .axi_awlen_i    (axi_awlen),
    .axi_awsize_i   (axi_awsize),
    .axi_awburst_i  (axi_awburst),
    .axi_awid_i     (axi_awid),

    .axi_wvalid_i   (axi_wvalid),
    .axi_wready_o   (axi_wready),
    .axi_wdata_i    (axi_wdata),
    .axi_wstrb_i    (axi_wstrb),
    .axi_wlast_i    (axi_wlast),

    .axi_bvalid_o   (axi_bvalid),
    .axi_bready_i   (axi_bready),
    .axi_bresp_o    (axi_bresp),
    .axi_bid_o      (axi_bid),

    .mb_test_id_o   (mb_test_id),
    .mb_sig_o       (mb_sig),
    .mb_fail_o      (mb_fail),
    .mb_done_o      (mb_done),
    .done_seen_o    (done_seen),
    .pass_o         (pass_flag),
    .fail_o         (fail_flag),
    .init_done_o    (bram_init_done)
  );

  // ---------------------------------------------------------------------------
  // 5. Execution Cycle Counter, Domino Latch, Heartbeat & 7-Segment Display
  // ---------------------------------------------------------------------------
  logic [23:0] cycle_cnt_q;
  logic        domino_fired_q;
  logic [25:0] hb_cnt_q;

  always_ff @(posedge CLOCK_50 or negedge rst_n) begin
    if (!rst_n) begin
      cycle_cnt_q    <= 24'd0;
      domino_fired_q <= 1'b0;
      hb_cnt_q       <= 26'd0;
    end else begin
      hb_cnt_q <= hb_cnt_q + 26'd1;
      if (evt_domino_fire) begin
        domino_fired_q <= 1'b1;
      end
      if (cpu_fetch_en && !(done_seen && core_sleep)) begin
        cycle_cnt_q <= cycle_cnt_q + 24'd1;
      end
    end
  end

  wire heartbeat = SIM_FAST ? hb_cnt_q[3] : hb_cnt_q[24];

  assign LEDR[0]   = done_seen;
  assign LEDR[1]   = pass_flag;
  assign LEDR[2]   = fail_flag;
  assign LEDR[3]   = domino_fired_q;
  assign LEDR[4]   = core_sleep;
  assign LEDR[5]   = cfg_pf_en;
  assign LEDR[7:6] = latency_sel;
  assign LEDR[8]   = fetch_enable_q;
  assign LEDR[9]   = heartbeat;

  // 24-bit HEX display multiplexer
  // SW[4:3]: 00 = cycle_cnt (hex), 01 = mb_sig[23:0], 10 = {16'h0, mb_sig[31:24]}, 11 = mb_done[23:0]
  logic [23:0] hex_val;
  always_comb begin
    case (SW[4:3])
      2'b00: hex_val = cycle_cnt_q;
      2'b01: hex_val = mb_sig[23:0];
      2'b10: hex_val = {16'h0000, mb_sig[31:24]};
      2'b11: hex_val = mb_done[23:0];
    endcase
  end

  function automatic logic [6:0] hex_to_7seg(input logic [3:0] nib);
    case (nib)
      4'h0: hex_to_7seg = 7'b1000000;
      4'h1: hex_to_7seg = 7'b1111001;
      4'h2: hex_to_7seg = 7'b0100100;
      4'h3: hex_to_7seg = 7'b0110000;
      4'h4: hex_to_7seg = 7'b0011001;
      4'h5: hex_to_7seg = 7'b0010010;
      4'h6: hex_to_7seg = 7'b0000010;
      4'h7: hex_to_7seg = 7'b1111000;
      4'h8: hex_to_7seg = 7'b0000000;
      4'h9: hex_to_7seg = 7'b0010000;
      4'hA: hex_to_7seg = 7'b0001000;
      4'hB: hex_to_7seg = 7'b0000011;
      4'hC: hex_to_7seg = 7'b1000110;
      4'hD: hex_to_7seg = 7'b0100001;
      4'hE: hex_to_7seg = 7'b0000110;
      4'hF: hex_to_7seg = 7'b0001110;
    endcase
  endfunction

  assign HEX0 = hex_to_7seg(hex_val[3:0]);
  assign HEX1 = hex_to_7seg(hex_val[7:4]);
  assign HEX2 = hex_to_7seg(hex_val[11:8]);
  assign HEX3 = hex_to_7seg(hex_val[15:12]);
  assign HEX4 = hex_to_7seg(hex_val[19:16]);
  assign HEX5 = hex_to_7seg(hex_val[23:20]);

endmodule
