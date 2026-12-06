// =============================================================================
// tb_axi4_slave_mem.sv
// 64-bit AXI4 Full Behavioral Slave Memory + Protocol Checker + Latency Injector
// Supports independent AW/W arrival, variable ARLEN/AWLEN (0..7), AWSIZE (0..3),
// 8-bit WSTRB, INCR/WRAP bursts, 5-bit ID reflection, and optional R beat interleaving.
// =============================================================================

module tb_axi4_slave_mem #(
  parameter int unsigned AXI_ADDR_WIDTH = 32,
  parameter int unsigned AXI_DATA_WIDTH = 64,
  parameter int unsigned AXI_ID_WIDTH   = 5,
  parameter int unsigned MEM_BYTES      = 131072, // 128 KB (0x0000_0000 - 0x0001_FFFF)
  parameter logic [31:0] MMIO_BASE      = 32'h1000_0000,
  parameter int unsigned MMIO_BYTES     = 4096    // 4 KB MMIO window (0x1000_0000 - 0x1000_0FFF)
) (
  input  logic                        clk_i,
  input  logic                        rst_ni,

  // Runtime Latency / Stress Configuration
  input  int                          cfg_ar_delay_i,
  input  int                          cfg_r_latency_i,
  input  int                          cfg_r_beat_gap_i,
  input  int                          cfg_aw_delay_i,
  input  int                          cfg_w_delay_i,
  input  int                          cfg_b_latency_i,
  input  bit                          cfg_interleave_r_i,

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

  // Telemetry Counters
  output int                          stat_ar_cnt_o,
  output int                          stat_ar_ic_cnt_o,
  output int                          stat_ar_dc_cnt_o,
  output int                          stat_r_beat_cnt_o,
  output int                          stat_aw_cnt_o,
  output int                          stat_aw_burst8_cnt_o,
  output int                          stat_w_beat_cnt_o,
  output int                          stat_b_cnt_o,
  output int                          stat_r_interleave_cnt_o,

  // Optional AXI4 Sidebands & Pre-UVM Fault / Reorder Controls (defaulted for backward compat)
  input  logic                        axi_arlock_i         = 1'b0,
  input  logic [3:0]                  axi_arcache_i        = 4'h0,
  input  logic [2:0]                  axi_arprot_i         = 3'h0,
  input  logic [3:0]                  axi_arqos_i          = 4'h0,
  input  logic [3:0]                  axi_arregion_i       = 4'h0,
  input  logic                        axi_awlock_i         = 1'b0,
  input  logic [3:0]                  axi_awcache_i        = 4'h0,
  input  logic [2:0]                  axi_awprot_i         = 3'h0,
  input  logic [3:0]                  axi_awqos_i          = 4'h0,
  input  logic [3:0]                  axi_awregion_i       = 4'h0,

  input  bit                          cfg_err_r_en_i       = 1'b0,
  input  logic [31:0]                 cfg_err_r_addr_i     = 32'h0,
  input  logic [31:0]                 cfg_err_r_mask_i     = 32'hFFFF_FFC0,
  input  logic [1:0]                  cfg_err_r_resp_i     = 2'b10,
  input  bit                          cfg_err_b_en_i       = 1'b0,
  input  logic [31:0]                 cfg_err_b_addr_i     = 32'h0,
  input  logic [31:0]                 cfg_err_b_mask_i     = 32'hFFFF_FFF8,
  input  logic [1:0]                  cfg_err_b_resp_i     = 2'b10,
  input  bit                          cfg_b_reorder_i      = 1'b0,
  input  int                          cfg_b_id0_extra_i    = 0,

  output int                          stat_mmio_rd_cnt_o,
  output int                          stat_mmio_wr_cnt_o,
  output int                          stat_err_r_cnt_o,
  output int                          stat_err_b_cnt_o,
  output int                          stat_b_reorder_cnt_o,
  output logic [31:0]                 last_mmio_wdata_o,
  output logic [3:0]                  last_mmio_arcache_o,
  output logic [3:0]                  last_mmio_awcache_o
);

  localparam int unsigned MEM_WORDS  = MEM_BYTES  / (AXI_DATA_WIDTH / 8);
  localparam int unsigned MMIO_WORDS = MMIO_BYTES / (AXI_DATA_WIDTH / 8);

  // Backing RAM & Virtual MMIO Register Aperture (64-bit aligned words)
  logic [AXI_DATA_WIDTH-1:0] mem      [0:MEM_WORDS-1];
  logic [AXI_DATA_WIDTH-1:0] mmio_mem [0:MMIO_WORDS-1];

  function automatic bit is_mmio(input logic [31:0] byte_addr);
    return (byte_addr >= MMIO_BASE) && (byte_addr < (MMIO_BASE + MMIO_BYTES));
  endfunction

  function automatic bit is_valid_addr(input logic [31:0] byte_addr);
    return (byte_addr < MEM_BYTES) || is_mmio(byte_addr);
  endfunction

  // Task to preload HEX image cleanly between runs
  task automatic load_hex(input string path);
    int fd;
    fd = $fopen(path, "r");
    if (fd == 0) begin
      $fatal(1, "[AXI_MEM] Cannot open hex image: %s", path);
    end
    $fclose(fd);
    for (int i = 0; i < MEM_WORDS; i++)  mem[i]      = '0;
    for (int i = 0; i < MMIO_WORDS; i++) mmio_mem[i] = '0;
    $readmemh(path, mem);
  endtask

  function automatic logic [31:0] read_word32(input logic [31:0] byte_addr);
    int unsigned dw_idx;
    if (is_mmio(byte_addr)) begin
      dw_idx = (byte_addr - MMIO_BASE) >> 3;
      return byte_addr[2] ? mmio_mem[dw_idx][63:32] : mmio_mem[dw_idx][31:0];
    end
    if (byte_addr >= MEM_BYTES) $fatal(1, "[AXI_MEM] read_word32 out of range: %08h", byte_addr);
    dw_idx = byte_addr >> 3;
    return byte_addr[2] ? mem[dw_idx][63:32] : mem[dw_idx][31:0];
  endfunction

  function automatic logic [31:0] calc_beat_addr(
    input logic [31:0] base_addr,
    input logic [7:0]  len,
    input logic [2:0]  size,
    input logic [1:0]  burst,
    input int          beat
  );
    logic [31:0] step;
    logic [31:0] wrap_bytes;
    logic [31:0] wrap_mask;
    step = 32'(1 << size);
    if (burst == 2'b00) begin
      return base_addr; // FIXED
    end else if (burst == 2'b10) begin
      wrap_bytes = 32'((int'(len) + 1) * int'(step));
      wrap_mask  = wrap_bytes - 32'd1;
      return (base_addr & ~wrap_mask) | ((base_addr + 32'(beat) * step) & wrap_mask);
    end else begin
      return base_addr + 32'(beat) * step; // INCR
    end
  endfunction

  typedef struct packed {
    logic [AXI_ID_WIDTH-1:0]   id;
    logic [AXI_ADDR_WIDTH-1:0] addr;
    logic [7:0]                len;
    logic [2:0]                size;
    logic [1:0]                burst;
    int                        beat;
    longint                    ready_cycle;
    bit                        err_inject;
    logic [1:0]                err_resp;
  } ar_txn_t;

  typedef struct packed {
    logic [AXI_ID_WIDTH-1:0]   id;
    logic [AXI_ADDR_WIDTH-1:0] addr;
    logic [7:0]                len;
    logic [2:0]                size;
    logic [1:0]                burst;
    bit                        err_inject;
    logic [1:0]                err_resp;
  } aw_txn_t;

  typedef struct packed {
    logic [AXI_DATA_WIDTH-1:0]   data;
    logic [AXI_DATA_WIDTH/8-1:0] strb;
    logic                        last;
  } w_beat_t;

  typedef struct packed {
    logic [AXI_ID_WIDTH-1:0] id;
    logic [1:0]              resp;
    longint                  ready_cycle;
  } b_txn_t;

  ar_txn_t ar_q[$];
  aw_txn_t aw_q[$];
  w_beat_t w_q[$];
  b_txn_t  b_q[$];

  longint cycle_q;
  int     ar_wait_q, aw_wait_q, w_wait_q;
  int     ar_cnt_q, aw_cnt_q, w_cnt_q;
  int     r_gap_q;
  int     wr_beat_q;
  bit     r_interleave_turn_q;
  logic [AXI_ID_WIDTH-1:0] last_r_id_q;
  bit                      last_r_id_valid_q;

  // AXI4 Stability Checker State
  bit                        ar_hold_chk;
  logic [AXI_ADDR_WIDTH-1:0] held_araddr;
  logic [7:0]                held_arlen;
  logic [2:0]                held_arsize;
  logic [1:0]                held_arburst;
  logic [AXI_ID_WIDTH-1:0]   held_arid;
  logic                      held_arlock;
  logic [3:0]                held_arcache;
  logic [2:0]                held_arprot;
  logic [3:0]                held_arqos;
  logic [3:0]                held_arregion;

  bit                        aw_hold_chk;
  logic [AXI_ADDR_WIDTH-1:0] held_awaddr;
  logic [7:0]                held_awlen;
  logic [2:0]                held_awsize;
  logic [1:0]                held_awburst;
  logic [AXI_ID_WIDTH-1:0]   held_awid;
  logic                      held_awlock;
  logic [3:0]                held_awcache;
  logic [2:0]                held_awprot;
  logic [3:0]                held_awqos;
  logic [3:0]                held_awregion;

  bit                          w_hold_chk;
  logic [AXI_DATA_WIDTH-1:0]   held_wdata;
  logic [AXI_DATA_WIDTH/8-1:0] held_wstrb;
  logic                        held_wlast;

  // Ready generation (purely from registered state counters; no SV queue method in assign)
  assign axi_arready_o = rst_ni && (ar_cnt_q < 16) && (ar_wait_q >= cfg_ar_delay_i);
  assign axi_awready_o = rst_ni && (aw_cnt_q < 16) && (aw_wait_q >= cfg_aw_delay_i);
  assign axi_wready_o  = rst_ni && (w_cnt_q  < 64) && (w_wait_q  >= cfg_w_delay_i);

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      ar_q.delete();
      aw_q.delete();
      w_q.delete();
      b_q.delete();

      cycle_q              <= 0;
      ar_wait_q            <= 0;
      aw_wait_q            <= 0;
      w_wait_q             <= 0;
      ar_cnt_q             <= 0;
      aw_cnt_q             <= 0;
      w_cnt_q              <= 0;
      r_gap_q              <= 0;
      wr_beat_q            <= 0;
      r_interleave_turn_q  <= 1'b0;
      last_r_id_q          <= '0;
      last_r_id_valid_q    <= 1'b0;

      axi_rvalid_o         <= 1'b0;
      axi_rdata_o          <= '0;
      axi_rresp_o          <= 2'b00;
      axi_rlast_o          <= 1'b0;
      axi_rid_o            <= '0;

      axi_bvalid_o         <= 1'b0;
      axi_bresp_o          <= 2'b00;
      axi_bid_o            <= '0;

      stat_ar_cnt_o        <= 0;
      stat_ar_ic_cnt_o     <= 0;
      stat_ar_dc_cnt_o     <= 0;
      stat_r_beat_cnt_o    <= 0;
      stat_aw_cnt_o        <= 0;
      stat_aw_burst8_cnt_o <= 0;
      stat_w_beat_cnt_o    <= 0;
      stat_b_cnt_o         <= 0;
      stat_r_interleave_cnt_o <= 0;
      stat_mmio_rd_cnt_o   <= 0;
      stat_mmio_wr_cnt_o   <= 0;
      stat_err_r_cnt_o     <= 0;
      stat_err_b_cnt_o     <= 0;
      stat_b_reorder_cnt_o <= 0;
      last_mmio_wdata_o    <= 32'h0;
      last_mmio_arcache_o  <= 4'h0;
      last_mmio_awcache_o  <= 4'h0;

      ar_hold_chk          <= 1'b0;
      aw_hold_chk          <= 1'b0;
      w_hold_chk           <= 1'b0;
    end else begin
      cycle_q <= cycle_q + 1;

      // -----------------------------------------------------------------------
      // AXI4 Unknown Control & Channel Stability Checks
      // -----------------------------------------------------------------------
      if ($isunknown({axi_arvalid_i, axi_rready_i, axi_awvalid_i, axi_wvalid_i, axi_bready_i})) begin
        $fatal(1, "[AXI_MEM] Unknown master control signal at t=%0t", $time);
      end

      if (ar_hold_chk) begin
        if (!axi_arvalid_i ||
            {axi_araddr_i, axi_arlen_i, axi_arsize_i, axi_arburst_i, axi_arid_i,
             axi_arlock_i, axi_arcache_i, axi_arprot_i, axi_arqos_i, axi_arregion_i} !==
            {held_araddr, held_arlen, held_arsize, held_arburst, held_arid,
             held_arlock, held_arcache, held_arprot, held_arqos, held_arregion}) begin
          $fatal(1, "[AXI_MEM] AXI AR channel violated VALID/payload stability before ARREADY at t=%0t", $time);
        end
      end
      if (axi_arvalid_i && !axi_arready_o) begin
        ar_hold_chk   <= 1'b1;
        held_araddr   <= axi_araddr_i;
        held_arlen    <= axi_arlen_i;
        held_arsize   <= axi_arsize_i;
        held_arburst  <= axi_arburst_i;
        held_arid     <= axi_arid_i;
        held_arlock   <= axi_arlock_i;
        held_arcache  <= axi_arcache_i;
        held_arprot   <= axi_arprot_i;
        held_arqos    <= axi_arqos_i;
        held_arregion <= axi_arregion_i;
      end else begin
        ar_hold_chk  <= 1'b0;
      end

      if (aw_hold_chk) begin
        if (!axi_awvalid_i ||
            {axi_awaddr_i, axi_awlen_i, axi_awsize_i, axi_awburst_i, axi_awid_i,
             axi_awlock_i, axi_awcache_i, axi_awprot_i, axi_awqos_i, axi_awregion_i} !==
            {held_awaddr, held_awlen, held_awsize, held_awburst, held_awid,
             held_awlock, held_awcache, held_awprot, held_awqos, held_awregion}) begin
          $fatal(1, "[AXI_MEM] AXI AW channel violated VALID/payload stability before AWREADY at t=%0t", $time);
        end
      end
      if (axi_awvalid_i && !axi_awready_o) begin
        aw_hold_chk   <= 1'b1;
        held_awaddr   <= axi_awaddr_i;
        held_awlen    <= axi_awlen_i;
        held_awsize   <= axi_awsize_i;
        held_awburst  <= axi_awburst_i;
        held_awid     <= axi_awid_i;
        held_awlock   <= axi_awlock_i;
        held_awcache  <= axi_awcache_i;
        held_awprot   <= axi_awprot_i;
        held_awqos    <= axi_awqos_i;
        held_awregion <= axi_awregion_i;
      end else begin
        aw_hold_chk  <= 1'b0;
      end

      if (w_hold_chk) begin
        if (!axi_wvalid_i || {axi_wdata_i, axi_wstrb_i, axi_wlast_i} !==
                             {held_wdata, held_wstrb, held_wlast}) begin
          $fatal(1, "[AXI_MEM] AXI W channel violated VALID/payload stability before WREADY at t=%0t", $time);
        end
      end
      if (axi_wvalid_i && !axi_wready_o) begin
        w_hold_chk <= 1'b1;
        held_wdata <= axi_wdata_i;
        held_wstrb <= axi_wstrb_i;
        held_wlast <= axi_wlast_i;
      end else begin
        w_hold_chk <= 1'b0;
      end

      // -----------------------------------------------------------------------
      // Handshake Wait Counters & Channel Acceptance
      // -----------------------------------------------------------------------
      if (axi_arvalid_i && axi_arready_o) begin
        ar_txn_t item;
        if (!is_valid_addr(axi_araddr_i)) begin
          $fatal(1, "[AXI_MEM] AR address out of bounds: %08h", axi_araddr_i);
        end
        item.id          = axi_arid_i;
        item.addr        = axi_araddr_i;
        item.len         = axi_arlen_i;
        item.size        = axi_arsize_i;
        item.burst       = axi_arburst_i;
        item.beat        = 0;
        item.ready_cycle = cycle_q + longint'(cfg_r_latency_i);
        item.err_inject  = cfg_err_r_en_i &&
                           ((axi_araddr_i & cfg_err_r_mask_i) == (cfg_err_r_addr_i & cfg_err_r_mask_i));
        item.err_resp    = cfg_err_r_resp_i;
        ar_q.push_back(item);
        ar_wait_q <= 0;

        stat_ar_cnt_o <= stat_ar_cnt_o + 1;
        if (axi_arid_i[AXI_ID_WIDTH-1]) stat_ar_ic_cnt_o <= stat_ar_ic_cnt_o + 1;
        else                            stat_ar_dc_cnt_o <= stat_ar_dc_cnt_o + 1;
        if (is_mmio(axi_araddr_i)) begin
          stat_mmio_rd_cnt_o  <= stat_mmio_rd_cnt_o + 1;
          last_mmio_arcache_o <= axi_arcache_i;
        end
      end else if (axi_arvalid_i && (ar_wait_q < cfg_ar_delay_i)) begin
        ar_wait_q <= ar_wait_q + 1;
      end else if (!axi_arvalid_i) begin
        ar_wait_q <= 0;
      end

      if (axi_awvalid_i && axi_awready_o) begin
        aw_txn_t aw_item;
        if (!is_valid_addr(axi_awaddr_i)) begin
          $fatal(1, "[AXI_MEM] AW address out of bounds: %08h", axi_awaddr_i);
        end
        aw_item.id         = axi_awid_i;
        aw_item.addr       = axi_awaddr_i;
        aw_item.len        = axi_awlen_i;
        aw_item.size       = axi_awsize_i;
        aw_item.burst      = axi_awburst_i;
        aw_item.err_inject = cfg_err_b_en_i &&
                             ((axi_awaddr_i & cfg_err_b_mask_i) == (cfg_err_b_addr_i & cfg_err_b_mask_i));
        aw_item.err_resp   = cfg_err_b_resp_i;
        aw_q.push_back(aw_item);
        aw_wait_q <= 0;

        stat_aw_cnt_o <= stat_aw_cnt_o + 1;
        if (axi_awlen_i == 8'd7) stat_aw_burst8_cnt_o <= stat_aw_burst8_cnt_o + 1;
        if (is_mmio(axi_awaddr_i)) begin
          stat_mmio_wr_cnt_o  <= stat_mmio_wr_cnt_o + 1;
          last_mmio_awcache_o <= axi_awcache_i;
        end
      end else if (axi_awvalid_i && (aw_wait_q < cfg_aw_delay_i)) begin
        aw_wait_q <= aw_wait_q + 1;
      end else if (!axi_awvalid_i) begin
        aw_wait_q <= 0;
      end

      if (axi_wvalid_i && axi_wready_o) begin
        w_beat_t wb;
        wb.data = axi_wdata_i;
        wb.strb = axi_wstrb_i;
        wb.last = axi_wlast_i;
        w_q.push_back(wb);
        w_wait_q <= 0;
        stat_w_beat_cnt_o <= stat_w_beat_cnt_o + 1;
      end else if (axi_wvalid_i && (w_wait_q < cfg_w_delay_i)) begin
        w_wait_q <= w_wait_q + 1;
      end else if (!axi_wvalid_i) begin
        w_wait_q <= 0;
      end

      // -----------------------------------------------------------------------
      // Commit Write Beats to RAM once matching AW & W beat are available
      // (Note: use non-blocking commit via local blocking index update safe inside always_ff)
      // -----------------------------------------------------------------------
      if ((aw_q.size() > 0) && (w_q.size() > 0)) begin
        aw_txn_t cur_aw;
        w_beat_t cur_w;
        logic [31:0] beat_addr;
        int unsigned dw_idx;
        bit expect_last;

        cur_aw = aw_q[0];
        cur_w  = w_q.pop_front();
        beat_addr = calc_beat_addr(cur_aw.addr, cur_aw.len, cur_aw.size, cur_aw.burst, wr_beat_q);
        if (is_mmio(beat_addr)) begin
          dw_idx = (beat_addr - MMIO_BASE) >> 3;
          for (int b = 0; b < (AXI_DATA_WIDTH / 8); b++) begin
            if (cur_w.strb[b]) begin
              mmio_mem[dw_idx][b*8 +: 8] <= cur_w.data[b*8 +: 8];
            end
          end
          last_mmio_wdata_o <= beat_addr[2] ? cur_w.data[63:32] : cur_w.data[31:0];
        end else if (beat_addr < MEM_BYTES) begin
          dw_idx = beat_addr >> 3;
          for (int b = 0; b < (AXI_DATA_WIDTH / 8); b++) begin
            if (cur_w.strb[b]) begin
              mem[dw_idx][b*8 +: 8] <= cur_w.data[b*8 +: 8];
            end
          end
        end else begin
          $fatal(1, "[AXI_MEM] Write beat address out of bounds: %08h", beat_addr);
        end

        expect_last = (wr_beat_q == int'(cur_aw.len));
        if (cur_w.last !== expect_last) begin
          $fatal(1, "[AXI_MEM] AXI WLAST mismatch: got=%0b expected=%0b beat=%0d awlen=%0d addr=%08h",
                 cur_w.last, expect_last, wr_beat_q, cur_aw.len, cur_aw.addr);
        end

        if (expect_last) begin
          b_txn_t b_item;
          int extra_b;
          void'(aw_q.pop_front());
          wr_beat_q <= 0;
          extra_b = (cfg_b_reorder_i && !cur_aw.id[0]) ? cfg_b_id0_extra_i : 0;
          b_item.id          = cur_aw.id;
          b_item.resp        = cur_aw.err_inject ? cur_aw.err_resp : 2'b00;
          b_item.ready_cycle = cycle_q + longint'(cfg_b_latency_i) + longint'(extra_b);
          b_q.push_back(b_item);
        end else begin
          wr_beat_q <= wr_beat_q + 1;
        end
      end

      // -----------------------------------------------------------------------
      // Drive Read Data Channel (R)
      // -----------------------------------------------------------------------
      if (axi_rvalid_o && axi_rready_i) begin
        axi_rvalid_o      <= 1'b0;
        stat_r_beat_cnt_o <= stat_r_beat_cnt_o + 1;
        if (!axi_rlast_o && (cfg_r_beat_gap_i > 0)) begin
          r_gap_q <= cfg_r_beat_gap_i;
        end
      end else if (r_gap_q > 0) begin
        r_gap_q <= r_gap_q - 1;
      end

      if ((!axi_rvalid_o || axi_rready_i) && (r_gap_q == 0) && (ar_q.size() > 0)) begin
        // Wait: do not inject next beat on the same cycle if an un-terminated burst requests beat gap
        bit wait_for_gap;
        wait_for_gap = (axi_rvalid_o && axi_rready_i && !axi_rlast_o && (cfg_r_beat_gap_i > 0));
        if (!wait_for_gap) begin
          int sel_idx;
          int ic_idx;
          int dc_idx;
          sel_idx = -1;
          ic_idx  = -1;
          dc_idx  = -1;

          // Find earliest ready entry overall, and earliest ready per I$/D$ ID MSB
          for (int i = 0; i < ar_q.size(); i++) begin
            if (ar_q[i].ready_cycle <= cycle_q) begin
              if (ic_idx == -1 && ar_q[i].id[AXI_ID_WIDTH-1])  ic_idx = i;
              if (dc_idx == -1 && !ar_q[i].id[AXI_ID_WIDTH-1]) dc_idx = i;
            end
          end

          if (cfg_interleave_r_i && (ic_idx != -1) && (dc_idx != -1)) begin
            sel_idx = r_interleave_turn_q ? ic_idx : dc_idx;
            r_interleave_turn_q <= ~r_interleave_turn_q;
          end else begin
            // Pick earliest queue element overall that is ready (preserving same-ID FIFO order)
            for (int i = 0; i < ar_q.size(); i++) begin
              if (ar_q[i].ready_cycle <= cycle_q) begin
                // Ensure no older pending entry with the SAME ID precedes it
                bit same_id_older;
                same_id_older = 1'b0;
                for (int j = 0; j < i; j++) begin
                  if (ar_q[j].id == ar_q[i].id) same_id_older = 1'b1;
                end
                if (!same_id_older) begin
                  sel_idx = i;
                  break;
                end
              end
            end
          end

          if (sel_idx != -1) begin
            ar_txn_t cur_ar;
            logic [31:0] rbeat_addr;
            int unsigned r_dw_idx;
            bit is_last;

            cur_ar     = ar_q[sel_idx];
            rbeat_addr = calc_beat_addr(cur_ar.addr, cur_ar.len, cur_ar.size, cur_ar.burst, cur_ar.beat);
            is_last  = (cur_ar.beat == int'(cur_ar.len));

            axi_rvalid_o <= 1'b1;
            if (is_mmio(rbeat_addr)) begin
              r_dw_idx     = (rbeat_addr - MMIO_BASE) >> 3;
              axi_rdata_o <= mmio_mem[r_dw_idx];
            end else if (rbeat_addr < MEM_BYTES) begin
              r_dw_idx     = rbeat_addr >> 3;
              axi_rdata_o <= mem[r_dw_idx];
            end else begin
              $fatal(1, "[AXI_MEM] Read beat address out of bounds: %08h", rbeat_addr);
            end
            axi_rresp_o  <= cur_ar.err_inject ? cur_ar.err_resp : 2'b00;
            if (cur_ar.err_inject) stat_err_r_cnt_o <= stat_err_r_cnt_o + 1;
            axi_rlast_o  <= is_last;
            axi_rid_o    <= cur_ar.id;

            if (last_r_id_valid_q && (last_r_id_q[AXI_ID_WIDTH-1] != cur_ar.id[AXI_ID_WIDTH-1])) begin
              stat_r_interleave_cnt_o <= stat_r_interleave_cnt_o + 1;
            end
            last_r_id_q       <= cur_ar.id;
            last_r_id_valid_q <= !is_last;

            if (is_last) begin
              ar_q.delete(sel_idx);
            end else begin
              ar_q[sel_idx].beat = cur_ar.beat + 1;
            end
          end
        end
      end

      // -----------------------------------------------------------------------
      // Drive Write Response Channel (B)
      // -----------------------------------------------------------------------
      if (axi_bvalid_o && axi_bready_i) begin
        axi_bvalid_o <= 1'b0;
        stat_b_cnt_o <= stat_b_cnt_o + 1;
      end

      if ((!axi_bvalid_o || axi_bready_i) && (b_q.size() > 0)) begin
        int b_sel;
        b_sel = -1;
        if (cfg_b_reorder_i) begin
          for (int k = 0; k < b_q.size(); k++) begin
            if (b_q[k].ready_cycle <= cycle_q) begin
              bit same_b_older;
              same_b_older = 1'b0;
              for (int j = 0; j < k; j++) begin
                if (b_q[j].id == b_q[k].id) same_b_older = 1'b1;
              end
              if (!same_b_older) begin
                b_sel = k;
                break;
              end
            end
          end
        end else if (b_q[0].ready_cycle <= cycle_q) begin
          b_sel = 0;
        end

        if (b_sel != -1) begin
          b_txn_t b_done;
          b_done = b_q[b_sel];
          b_q.delete(b_sel);
          axi_bvalid_o <= 1'b1;
          axi_bresp_o  <= b_done.resp;
          axi_bid_o    <= b_done.id;
          if (b_sel > 0)          stat_b_reorder_cnt_o <= stat_b_reorder_cnt_o + 1;
          if (b_done.resp[1])     stat_err_b_cnt_o     <= stat_err_b_cnt_o + 1;
        end
      end

      ar_cnt_q <= ar_q.size();
      aw_cnt_q <= aw_q.size();
      w_cnt_q  <= w_q.size();
    end
  end

endmodule
