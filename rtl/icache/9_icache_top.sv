module icache_top #(
  parameter bit PIPELINED_GNT = 1'b0
) (
  input  logic         clk_i,
  input  logic         rst_ni,
  
  // === CV32E40P Instruction Fetch Interface ===
  input  logic         instr_req_i,
  input  logic [31:2]  instr_addr_i,
  output logic         instr_gnt_o,
  output logic         instr_rvalid_o,
  output logic [31:0]  instr_rdata_o,
  output logic         instr_err_o,
  
  // === L2 Memory Interface (OBI Compliant) ===
  output logic         mem_req_o,
  output logic [31:0]  mem_addr_o,
  output logic         mem_we_o,
  input  logic         mem_ack_i,
  input  logic         mem_rvalid_i,
  input  logic [63:0]  mem_rdata_i,
  output logic         mem_rready_o,
  
  // Control signals
  input  logic         flush_req_i,       // Invalidate cache (waits safely for active refill)
  output logic         flush_ack_o,       // 1-cycle flush complete pulse

  // L2 refill error propagation (default preserves standalone TB compatibility)
  input  logic         mem_err_i = 1'b0,

  // Performance monitoring
  output logic         hit_o,
  output logic         miss_o
);

  // ========== SUBMODULE INSTANTIATIONS ==========

  logic icache_hit;
  logic icache_miss;
  
  icache_wrapper #(
    .PIPELINED_GNT (PIPELINED_GNT)
  ) icache_wrapper_inst (
    .clk_i           (clk_i),
    .rst_ni          (rst_ni),
    .instr_req_i     (instr_req_i),
    .instr_addr_i    (instr_addr_i),
    .instr_gnt_o     (instr_gnt_o),
    .instr_rvalid_o  (instr_rvalid_o),
    .instr_rdata_o   (instr_rdata_o),
    .instr_err_o     (instr_err_o),
    .mem_req_o       (mem_req_o),
    .mem_addr_o      (mem_addr_o),
    .mem_we_o        (mem_we_o),
    .mem_ack_i       (mem_ack_i),
    .mem_rvalid_i    (mem_rvalid_i),
    .mem_rdata_i     (mem_rdata_i),
    .mem_rready_o    (mem_rready_o),
    .hit_o           (icache_hit),
    .miss_o          (icache_miss),
    .mem_err_i       (mem_err_i),
    .flush_req_i     (flush_req_i),
    .flush_ack_o     (flush_ack_o)
  );
  
  // Data + Tag arrays are internal to wrapper
  // Control FSM + PLRU are internal
  assign hit_o  = icache_hit;
  assign miss_o = icache_miss;

endmodule
