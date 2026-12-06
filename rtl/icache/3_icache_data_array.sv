module icache_data_array (
  input  logic                clk_i,
  input  logic                rst_ni,
  
  // Write port (from refill)
  input  logic                wr_en,
  input  logic [5:0]          wr_set,
  input  logic                wr_way,      // way0=0, way1=1
  input  logic [511:0]        wr_data,     // 64-byte line
  
  // Read port (from tag match)
  input  logic [5:0]          rd_set,
  input  logic [1:0]          rd_ways,     // 2-bit: way0_hit, way1_hit
  output logic [511:0]        rd_data_way0,
  output logic [511:0]        rd_data_way1
);

  // 64 sets × 2 ways × 512 bits = 65,536 bits total
  // FPGA-synthesizable synchronous-read Single-Port Block RAM (no async array reset)
  (* ramstyle = "no_rw_check" *) logic [511:0] sram [0:63][0:1];  // [set][way]
  logic [511:0] rd_data_way0_q, rd_data_way1_q;

  logic _unused_rst_rd;
  assign _unused_rst_rd = &{1'b0, rst_ni, rd_ways};

  // Synchronous write / synchronous read (mutually exclusive: wr_en only during INSTALL)
  always_ff @(posedge clk_i) begin
    if (wr_en) begin
      sram[wr_set][wr_way] <= wr_data;
    end else begin
      rd_data_way0_q <= sram[rd_set][0];
      rd_data_way1_q <= sram[rd_set][1];
    end
  end

  assign rd_data_way0 = rd_data_way0_q;
  assign rd_data_way1 = rd_data_way1_q;

endmodule