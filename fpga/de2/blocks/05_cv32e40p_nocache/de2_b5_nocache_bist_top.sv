// =============================================================================
// de2_b5_nocache_bist_top.sv
// 67-pin Board-Runnable Real RISC-V CPU Demo on DE2 (Cyclone II EP2C35F672C6)
// - Runs CV32E40P No-Cache at 25 MHz (CLOCK_50 / 2 -> guaranteed timing > 41 MHz Fmax)
// - Executes a real RV32I machine-code program at 0x0000_0100:
//     sum = 1 + 2 + ... + 10 (= 55 = 0x37)
//     *(0x0000_F000) = 0xCAFE_0000 | sum  (= 0xCAFE_0037)
//     wfi (core enters sleep)
// - Press KEY[0] (Reset) -> Press KEY[1] (Start CPU):
//   LEDR[0]=DONE, LEDR[1]=PASS, LEDR[2]=FAIL, LEDR[3]=CORE_SLEEP, LEDR[4]=SIG_OK, LEDR[9]=HB
//   HEX5..HEX0: SW[0]=0 -> FE0037 (computed result!), SW[0]=1 -> exact CPU cycle count
// =============================================================================
module de2_b5_nocache_bist_top (
  input  logic       CLOCK_50,
  input  logic [3:0] KEY,
  input  logic [9:0] SW,
  output logic [9:0] LEDR,
  output logic [6:0] HEX0,
  output logic [6:0] HEX1,
  output logic [6:0] HEX2,
  output logic [6:0] HEX3,
  output logic [6:0] HEX4,
  output logic [6:0] HEX5
);
  // 25 MHz clock divider (guaranteed positive timing slack on Cyclone II EP2C35)
  logic clk_25;
  always_ff @(posedge CLOCK_50 or negedge KEY[0]) begin
    if (!KEY[0]) clk_25 <= 1'b0;
    else         clk_25 <= ~clk_25;
  end

  logic [1:0] rst_sync;
  always_ff @(posedge clk_25 or negedge KEY[0]) begin
    if (!KEY[0]) rst_sync <= 2'b00;
    else         rst_sync <= {rst_sync[0], 1'b1};
  end
  wire rst_n = rst_sync[1];

  logic [23:0] hb_cnt;
  logic [1:0]  start_sync;
  logic        fetch_en_q;

  // AXI4 64-bit bus between CV32E40P No-Cache and tiny built-in ROM + Mailbox slave
  logic        axi_arvalid, axi_arready, axi_rvalid, axi_rready, axi_rlast;
  logic [31:0] axi_araddr;
  logic [7:0]  axi_arlen;
  logic [2:0]  axi_arsize;
  logic [1:0]  axi_arburst;
  logic [4:0]  axi_arid, axi_rid;
  logic [63:0] axi_rdata;

  logic        axi_awvalid, axi_awready, axi_wvalid, axi_wready, axi_wlast;
  logic [31:0] axi_awaddr;
  logic [7:0]  axi_awlen;
  logic [2:0]  axi_awsize;
  logic [1:0]  axi_awburst;
  logic [4:0]  axi_awid, axi_bid;
  logic [63:0] axi_wdata;
  logic [7:0]  axi_wstrb;
  logic        axi_bvalid, axi_bready;
  logic        core_sleep;

  cv32e40p_nocache u_cpu (
    .clk_i               (clk_25),
    .rst_ni              (rst_n),
    .pulp_clock_en_i     (1'b0),
    .scan_cg_en_i        (1'b0),
    .boot_addr_i         (32'h0000_0100),
    .mtvec_addr_i        (32'h0000_0100),
    .dm_halt_addr_i      (32'h0000_0100),
    .hart_id_i           (32'h0000_0000),
    .dm_exception_addr_i (32'h0000_0100),
    .fetch_enable_i      (fetch_en_q),
    .core_sleep_o        (core_sleep),
    .irq_i               (32'h0),
    .irq_ack_o           (),
    .irq_id_o            (),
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
    .axi_rresp_i         (2'b00),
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
    .axi_bresp_i         (2'b00),
    .axi_bid_i           (axi_bid),
    .instr_err_o         (),
    .data_err_o          ()
  );

  // Built-in 64-bit ROM at 0x0000_0180 (CV32E40P boots at boot_addr + 0x80 = 0x180!)
  // RV32I Program:
  //   0x180: addi x1, x0, 0          (0x00000093)  // sum = 0
  //   0x184: addi x2, x0, 1          (0x00100113)  // i = 1
  //   0x188: addi x3, x0, 11         (0x00b00193)  // limit = 11
  //   0x18C: add  x1, x1, x2         (0x002080b3)  // loop: sum += i
  //   0x190: addi x2, x2, 1          (0x00110113)  // i++
  //   0x194: bne  x2, x3, -8 (0x18C) (0xfe311ce3)  // if i != 11 goto loop
  //   0x198: lui  x4, 0xCAFE0        (0xcafe0237)  // x4 = 0xCAFE_0000
  //   0x19C: or   x1, x1, x4         (0x0040e0b3)  // x1 = 0xCAFE_0037
  //   0x1A0: lui  x5, 0x0000F        (0x0000f2b7)  // x5 = 0x0000_F000 (Mailbox)
  //   0x1A4: sw   x1, 0(x5)          (0x0012a023)  // *(0xF000) = 0xCAFE_0037
  //   0x1A8: wfi                     (0x10500073)  // sleep!
  //   0x1AC: jal  x0, -4 (0x1A8)     (0xffdff06f)  // loop wfi
  function automatic logic [63:0] rom_word(input logic [7:3] idx);
    case (idx)
      5'd0:  rom_word = {32'h0010_0113, 32'h0000_0093}; // 0x180, 0x184
      5'd1:  rom_word = {32'h0020_80b3, 32'h00b0_0193}; // 0x188, 0x18C
      5'd2:  rom_word = {32'hfe31_1ce3, 32'h0011_0113}; // 0x190, 0x194
      5'd3:  rom_word = {32'h0040_e0b3, 32'hcafe_0237}; // 0x198, 0x19C
      5'd4:  rom_word = {32'h0012_a023, 32'h0000_f2b7}; // 0x1A0, 0x1A4
      5'd5:  rom_word = {32'hffdf_f06f, 32'h1050_0073}; // 0x1A8, 0x1AC
      default: rom_word = {32'h0000_0013, 32'h0000_0013}; // NOP
    endcase
  endfunction

  // Simple 1-cycle AXI4 Read + Write Mailbox Slave
  logic        r_pend_q, w_aw_q, b_pend_q;
  logic [4:0]  r_id_q, w_id_q;
  logic [7:3]  r_idx_q;
  logic [31:0] w_addr_q;
  logic [31:0] mb_val_q;
  logic        mb_done_q;
  logic [23:0] cyc_cnt_q;

  assign axi_arready = !r_pend_q;
  assign axi_rvalid  = r_pend_q;
  assign axi_rlast   = 1'b1;
  assign axi_rid     = r_id_q;
  assign axi_rdata   = rom_word(r_idx_q);

  assign axi_awready = !w_aw_q && !b_pend_q;
  assign axi_wready  = w_aw_q && !b_pend_q;
  assign axi_bvalid  = b_pend_q;
  assign axi_bid     = w_id_q;

  always_ff @(posedge clk_25 or negedge rst_n) begin
    if (!rst_n) begin
      hb_cnt     <= 24'd0;
      start_sync <= 2'b11;
      fetch_en_q <= 1'b0;
      r_pend_q   <= 1'b0;
      r_id_q     <= 5'd0;
      r_idx_q    <= 5'd0;
      w_aw_q     <= 1'b0;
      b_pend_q   <= 1'b0;
      w_id_q     <= 5'd0;
      w_addr_q   <= 32'h0;
      mb_val_q   <= 32'h0;
      mb_done_q  <= 1'b0;
      cyc_cnt_q  <= 24'd0;
    end else begin
      hb_cnt     <= hb_cnt + 24'd1;
      start_sync <= {start_sync[0], KEY[1]};
      if (!start_sync[1]) fetch_en_q <= 1'b1;

      if (fetch_en_q && !mb_done_q) cyc_cnt_q <= cyc_cnt_q + 24'd1;

      // Read channel
      if (axi_arvalid && axi_arready) begin
        r_pend_q <= 1'b1;
        r_id_q   <= axi_arid;
        r_idx_q  <= axi_araddr[7:3] - 5'd16; // 0x180 -> idx 0 (0x80 >> 3 = 16)
      end else if (r_pend_q && axi_rready) begin
        r_pend_q <= 1'b0;
      end

      // Write channel (Mailbox capture at 0x0000_F000)
      if (axi_awvalid && axi_awready) begin
        w_aw_q   <= 1'b1;
        w_id_q   <= axi_awid;
        w_addr_q <= axi_awaddr;
      end
      if (axi_wvalid && axi_wready) begin
        if (w_addr_q == 32'h0000_F000) begin
          mb_val_q  <= axi_wdata[31:0];
          mb_done_q <= 1'b1;
        end
        if (axi_wlast) begin
          w_aw_q   <= 1'b0;
          b_pend_q <= 1'b1;
        end
      end
      if (b_pend_q && axi_bready) b_pend_q <= 1'b0;
    end
  end

  wire sig_ok    = mb_done_q && (mb_val_q == 32'hCAFE_0037);
  wire pass_flag = sig_ok;
  wire fail_flag = mb_done_q && !sig_ok;

  assign LEDR[0] = mb_done_q;
  assign LEDR[1] = pass_flag;
  assign LEDR[2] = fail_flag;
  assign LEDR[3] = core_sleep;
  assign LEDR[4] = sig_ok;
  assign LEDR[5] = fetch_en_q;
  assign LEDR[6] = SW[0];
  assign LEDR[7] = 1'b0;
  assign LEDR[8] = |KEY[3:2] & |SW[9:1] & (|axi_arlen | |axi_arsize | |axi_arburst | |axi_awlen | |axi_awsize | |axi_awburst | |axi_wstrb);
  assign LEDR[9] = hb_cnt[23];

  wire [23:0] hex_val = SW[0] ? cyc_cnt_q : mb_val_q[23:0];

  function automatic logic [6:0] h7(input logic [3:0] n);
    case (n)
      4'h0: h7 = 7'b1000000; 4'h1: h7 = 7'b1111001;
      4'h2: h7 = 7'b0100100; 4'h3: h7 = 7'b0110000;
      4'h4: h7 = 7'b0011001; 4'h5: h7 = 7'b0010010;
      4'h6: h7 = 7'b0000010; 4'h7: h7 = 7'b1111000;
      4'h8: h7 = 7'b0000000; 4'h9: h7 = 7'b0010000;
      4'hA: h7 = 7'b0001000; 4'hB: h7 = 7'b0000011;
      4'hC: h7 = 7'b1000110; 4'hD: h7 = 7'b0100001;
      4'hE: h7 = 7'b0000110; 4'hF: h7 = 7'b0001110;
    endcase
  endfunction

  assign HEX0 = h7(hex_val[3:0]);
  assign HEX1 = h7(hex_val[7:4]);
  assign HEX2 = h7(hex_val[11:8]);
  assign HEX3 = h7(hex_val[15:12]);
  assign HEX4 = h7(hex_val[19:16]);
  assign HEX5 = h7(hex_val[23:20]);
endmodule
