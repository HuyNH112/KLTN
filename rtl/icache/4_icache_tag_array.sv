module icache_tag_array (
  input  logic                clk_i,
  input  logic                rst_ni,
  
  // Write port (from refill)
  input  logic                wr_en,
  input  logic [5:0]          wr_set,
  input  logic                wr_way,
  input  logic [19:0]         wr_tag,
  input  logic                wr_valid,
  
  // Read port (from address decode)
  input  logic [5:0]          rd_set,
  output logic [19:0]         rd_tag_way0,
  output logic                rd_valid_way0,
  output logic [19:0]         rd_tag_way1,
  output logic                rd_valid_way1,
  
  // PLRU access
  input  logic                plru_wr_en,
  input  logic [5:0]          plru_wr_set,
  input  logic                plru_wr_val,   // 0=way0 LRU, 1=way1 LRU
  input  logic [5:0]          plru_rd_set,
  output logic                plru_rd_val,

  // Bulk invalidation (safe flush)
  input  logic                flush_all_i = 1'b0
);

  // Tag array: 64 sets × 2 ways × 20 bits = 2,560 bits (synchronous Block RAM, no async reset)
  (* ramstyle = "no_rw_check" *) logic [19:0] tag_sram [0:63][0:1];
  logic [19:0] rd_tag_way0_q, rd_tag_way1_q;

  // Small control arrays kept as flip-flops for 1-cycle reset & bulk invalidation:
  // valid_sram: 64 sets × 2 ways × 1 bit = 128 FFs
  // plru_sram:  64 sets × 1 bit          =  64 FFs
  logic valid_sram [0:63][0:1];
  logic rd_valid_way0_q, rd_valid_way1_q;
  logic plru_sram [0:63];

  // Tag SRAM synchronous write / synchronous read (FPGA Block RAM inference)
  always_ff @(posedge clk_i) begin
    if (wr_en) begin
      tag_sram[wr_set][wr_way] <= wr_tag;
    end else begin
      rd_tag_way0_q <= tag_sram[rd_set][0];
      rd_tag_way1_q <= tag_sram[rd_set][1];
    end
  end

  // Valid flip-flops with async reset, 1-cycle flush, and aligned synchronous read output
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      for (int i = 0; i < 64; i++) begin
        valid_sram[i][0] <= 1'b0;
        valid_sram[i][1] <= 1'b0;
      end
      rd_valid_way0_q <= 1'b0;
      rd_valid_way1_q <= 1'b0;
    end else if (flush_all_i) begin
      for (int i = 0; i < 64; i++) begin
        valid_sram[i][0] <= 1'b0;
        valid_sram[i][1] <= 1'b0;
      end
      rd_valid_way0_q <= 1'b0;
      rd_valid_way1_q <= 1'b0;
    end else begin
      if (wr_en) begin
        valid_sram[wr_set][wr_way] <= wr_valid;
      end else begin
        rd_valid_way0_q <= valid_sram[rd_set][0];
        rd_valid_way1_q <= valid_sram[rd_set][1];
      end
    end
  end

  assign rd_tag_way0   = rd_tag_way0_q;
  assign rd_valid_way0 = rd_valid_way0_q;
  assign rd_tag_way1   = rd_tag_way1_q;
  assign rd_valid_way1 = rd_valid_way1_q;

  // PLRU write (64-bit FF array)
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      for (int i = 0; i < 64; i++)
        plru_sram[i] <= 1'b0;
    end else if (plru_wr_en) begin
      plru_sram[plru_wr_set] <= plru_wr_val;
    end
  end

  // PLRU read with 1-cycle write-to-read bypass for pipelined back-to-back lookups
  assign plru_rd_val = (plru_wr_en && (plru_wr_set == plru_rd_set))
                       ? plru_wr_val
                       : plru_sram[plru_rd_set];

endmodule