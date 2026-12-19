// =============================================================================
// de2_b2_icache_bist_top.sv
// 67-pin Board-Runnable Hardware BIST Demo for L1 I-Cache (8 KB 2-way) on DE2
// - Press KEY[0] (Reset) -> Press KEY[1] (Run BIST):
//   1. Cold Miss fetch at 0x0000_0100 -> 8-beat 64b refill -> expects 0xCAFE_1000
//   2. Cache Hit fetch at 0x0000_0104 -> 1-cycle hit (no refill) -> expects 0xCAFE_1001
// - LEDR[0]=DONE, LEDR[1]=PASS, LEDR[2]=FAIL, LEDR[3]=MISS_REFILL_OK, LEDR[4]=HIT_OK, LEDR[9]=HB
// - HEX5..HEX0: SW[0]=0 -> FE1001 (Hit word[23:0]), SW[0]=1 -> FE1000 (Miss word[23:0])
// =============================================================================
module de2_b2_icache_bist_top (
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
  logic [1:0] rst_sync;
  always_ff @(posedge CLOCK_50 or negedge KEY[0]) begin
    if (!KEY[0]) rst_sync <= 2'b00;
    else         rst_sync <= {rst_sync[0], 1'b1};
  end
  wire rst_n = rst_sync[1];

  logic [24:0] hb_cnt;
  logic [1:0]  start_sync;

  // ICache CPU-side signals
  logic        instr_req;
  logic [31:2] instr_addr;
  logic        instr_gnt, instr_rvalid, instr_err;
  logic [31:0] instr_rdata;

  // ICache L2-side signals (8-beat 64-bit refill slave)
  logic        mem_req, mem_we, mem_rready;
  logic [31:0] mem_addr;
  logic        mem_ack, mem_rvalid;
  logic [63:0] mem_rdata;
  logic        hit_evt, miss_evt;

  icache_top #(.PIPELINED_GNT(1'b0)) u_icache (
    .clk_i          (CLOCK_50),
    .rst_ni         (rst_n),
    .instr_req_i    (instr_req),
    .instr_addr_i   (instr_addr),
    .instr_gnt_o    (instr_gnt),
    .instr_rvalid_o (instr_rvalid),
    .instr_rdata_o  (instr_rdata),
    .instr_err_o    (instr_err),
    .mem_req_o      (mem_req),
    .mem_addr_o     (mem_addr),
    .mem_we_o       (mem_we),
    .mem_ack_i      (mem_ack),
    .mem_rvalid_i   (mem_rvalid),
    .mem_rdata_i    (mem_rdata),
    .mem_rready_o   (mem_rready),
    .flush_req_i    (1'b0),
    .flush_ack_o    (),
    .mem_err_i      (1'b0),
    .hit_o          (hit_evt),
    .miss_o         (miss_evt)
  );

  // Deterministic 8-beat refill slave
  logic        refill_busy_q;
  logic [2:0]  beat_q;
  logic [3:0]  refill_cnt_q;
  assign mem_ack    = mem_req && !refill_busy_q;
  assign mem_rvalid = refill_busy_q;
  assign mem_rdata  = { 32'hCAFE_1000 + {28'd0, beat_q, 1'b1},
                        32'hCAFE_1000 + {28'd0, beat_q, 1'b0} };

  // BIST FSM
  localparam [2:0] S_IDLE=0, S_REQ1=1, S_WAIT1=2, S_REQ2=3, S_WAIT2=4, S_DONE=5;
  logic [2:0]  st_q;
  logic [23:0] word1_q, word2_q;
  logic        miss_ok_q, hit_ok_q;

  assign instr_req  = (st_q == S_REQ1) || (st_q == S_REQ2);
  assign instr_addr = (st_q == S_REQ1) ? 30'h0000_0040 : 30'h0000_0041; // 0x100, 0x104

  always_ff @(posedge CLOCK_50 or negedge rst_n) begin
    if (!rst_n) begin
      hb_cnt        <= 25'd0;
      start_sync    <= 2'b11;
      refill_busy_q <= 1'b0;
      beat_q        <= 3'd0;
      refill_cnt_q  <= 4'd0;
      st_q          <= S_IDLE;
      word1_q       <= 24'h0;
      word2_q       <= 24'h0;
      miss_ok_q     <= 1'b0;
      hit_ok_q      <= 1'b0;
    end else begin
      hb_cnt     <= hb_cnt + 25'd1;
      start_sync <= {start_sync[0], KEY[1]};

      // Refill slave
      if (mem_ack) begin
        refill_busy_q <= 1'b1;
        beat_q        <= 3'd0;
        refill_cnt_q  <= refill_cnt_q + 4'd1;
      end else if (refill_busy_q && mem_rready) begin
        if (beat_q == 3'd7) refill_busy_q <= 1'b0;
        else                beat_q        <= beat_q + 3'd1;
      end

      // BIST FSM
      case (st_q)
        S_IDLE:  if (!start_sync[1]) st_q <= S_REQ1;
        S_REQ1:  if (instr_gnt)      st_q <= S_WAIT1;
        S_WAIT1: if (instr_rvalid) begin
                   word1_q   <= instr_rdata[23:0];
                   miss_ok_q <= (instr_rdata == 32'hCAFE_1000) && (refill_cnt_q == 4'd1) && !instr_err;
                   st_q      <= S_REQ2;
                 end
        S_REQ2:  if (instr_gnt)      st_q <= S_WAIT2;
        S_WAIT2: if (instr_rvalid) begin
                   word2_q  <= instr_rdata[23:0];
                   hit_ok_q <= (instr_rdata == 32'hCAFE_1001) && (refill_cnt_q == 4'd1) && !instr_err;
                   st_q     <= S_DONE;
                 end
        S_DONE:  ;
        default: st_q <= S_IDLE;
      endcase
    end
  end

  wire done_flag = (st_q == S_DONE);
  wire pass_flag = done_flag && miss_ok_q && hit_ok_q;
  wire fail_flag = done_flag && !pass_flag;

  assign LEDR[0] = done_flag;
  assign LEDR[1] = pass_flag;
  assign LEDR[2] = fail_flag;
  assign LEDR[3] = miss_ok_q;
  assign LEDR[4] = hit_ok_q;
  assign LEDR[5] = (st_q != S_IDLE) && !done_flag;
  assign LEDR[6] = SW[0];
  assign LEDR[7] = (refill_cnt_q != 4'd0);
  assign LEDR[8] = |KEY[3:2] & |SW[9:1] & (hit_evt | miss_evt | mem_we | |mem_addr);
  assign LEDR[9] = hb_cnt[24];

  wire [23:0] hex_val = SW[0] ? word1_q : word2_q;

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
