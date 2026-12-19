module icache_data_array (
  input  logic                clk_i,
  input  logic                rst_ni,
  input  logic                wr_en,
  input  logic [5:0]          wr_set,
  input  logic                wr_way,
  input  logic [511:0]        wr_data,
  input  logic [5:0]          rd_set,
  input  logic [1:0]          rd_ways,
  output logic [511:0]        rd_data_way0,
  output logic [511:0]        rd_data_way1
);

  // Two 1D 64x512 arrays for clean Quartus 18.1 M10K Block RAM inference
  (* ramstyle = "M10K, no_rw_check" *) logic [511:0] sram_way0 [0:63];
  (* ramstyle = "M10K, no_rw_check" *) logic [511:0] sram_way1 [0:63];
  logic [511:0] rd_data_way0_q, rd_data_way1_q;

  logic _unused_rst_rd;
  assign _unused_rst_rd = &{1'b0, rst_ni, rd_ways};

  always_ff @(posedge clk_i) begin
    if (wr_en && !wr_way) begin
      sram_way0[wr_set] <= wr_data;
    end
    rd_data_way0_q <= sram_way0[rd_set];
  end

  always_ff @(posedge clk_i) begin
    if (wr_en && wr_way) begin
      sram_way1[wr_set] <= wr_data;
    end
    rd_data_way1_q <= sram_way1[rd_set];
  end

  assign rd_data_way0 = rd_data_way0_q;
  assign rd_data_way1 = rd_data_way1_q;

endmodule
