// Thin Quartus top-level wrapper for DE10-Standard (With L1 Cache + Domino)
module de10_with_cache_top (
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
  de10_soc_top #(.USE_CACHE(1'b1), .SIM_FAST(1'b0)) u_soc (.*);
endmodule
