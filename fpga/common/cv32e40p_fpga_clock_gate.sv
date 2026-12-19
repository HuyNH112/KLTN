// =============================================================================
// cv32e40p_fpga_clock_gate.sv
// FPGA-Safe Clock Gate Replacement for CV32E40P (Manual v1.8.3 Sec 3.4 & 3.5)
// Passes global clock directly without latch-based gated-clock skew on Cyclone V.
// =============================================================================

module cv32e40p_clock_gate (
  input  logic clk_i,
  input  logic en_i,
  input  logic scan_cg_en_i,
  output logic clk_o
);

  logic _unused_cg;
  assign _unused_cg = &{1'b0, en_i, scan_cg_en_i};
  assign clk_o      = clk_i;

endmodule : cv32e40p_clock_gate
