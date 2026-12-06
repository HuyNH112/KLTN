module icache_replacement (
  input  logic         clk_i,
  input  logic         rst_ni,
  
  // On hit: update PLRU state
  input  logic         hit,
  input  logic         hit_way,        // 0=way0 hit, 1=way1 hit
  input  logic [5:0]   hit_set,
  
  // On miss: get victim way
  input  logic         miss,
  input  logic [5:0]   miss_set,
  output logic         victim_way,     // 0=evict way0, 1=evict way1
  
  // Tag array interface
  output logic         plru_wr_en,
  output logic [5:0]   plru_wr_set,
  output logic         plru_wr_val,
  input  logic         plru_rd_val
);

  // PLRU (Pseudo-LRU) = 1-bit per set
  // Bit = 0 → Way0 is LRU (least recently used)
  // Bit = 1 → Way1 is LRU
  
  // On hit: toggle PLRU bit for that way
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      plru_wr_en <= 1'b0;
    end else if (hit) begin
      plru_wr_en  <= 1'b1;
      plru_wr_set <= hit_set;
      plru_wr_val <= ~hit_way;  // Mark the OTHER way as LRU
    end else begin
      plru_wr_en <= 1'b0;
    end
  end
  
  // On miss: victim way is the LRU one
  assign victim_way = plru_rd_val;  // 0=way0 is LRU, 1=way1 is LRU

endmodule