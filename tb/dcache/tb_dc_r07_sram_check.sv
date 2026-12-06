module tb_dc_r07_sram_check;
  import hpdcache_pkg::*;
  import dcache_tb_pkg::*;
  `include "dcache_native_dut.svh"

  // Standalone proof that the compiled SRAM macro is the behavioral one
  logic [7:0]  a;
  logic [63:0] wd;
  logic [0:0][63:0] wdd, rdd;
  logic [0:0][7:0]  be;
  logic cs, we;

  hpdcache_sram_wbyteenable_1rw #(.ADDR_SIZE(8), .DATA_SIZE(64), .DEPTH(256), .NDATA(1)) u_t (
    .clk_i(clk_i), .rst_ni(rst_ni), .cs(cs), .we(we), .addr(a),
    .wdata(wdd), .wbyteenable(be), .rdata(rdd));

  initial begin clk_i = 0; forever #6.25 clk_i = ~clk_i; end

  initial begin
    rst_ni = 0; cs = 0; we = 0; a = 0; wdd = '0; be = '0;
    #20 rst_ni = 1;
    @(negedge clk_i); cs = 1; we = 1; a = 5; wdd[0] = 64'hA5A5_1234_DEAD_BEEF; be[0] = 8'hFF;
    @(negedge clk_i); wdd[0] = 64'h0000_0000_0000_00CC; be[0] = 8'h01;
    @(negedge clk_i); we = 0;
    @(negedge clk_i); @(negedge clk_i);
    if (rdd[0] !== 64'hA5A5_1234_DEAD_BECC) $fatal(1, "SRAM RW/BE mismatch %h", rdd[0]);
    $display("[DC-R07] behavioral SRAM read/write + byte-enable OK: %h", rdd[0]);
    $finish;
  end
endmodule
