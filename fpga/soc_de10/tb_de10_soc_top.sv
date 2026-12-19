// =============================================================================
// tb_de10_soc_top.sv
// End-to-End Verification of DE10-Standard SoC Top (Both No-Cache & With-Cache)
// Simulates physical KEY[0] Reset, KEY[1] Start, SW[0] Domino, SW[2:1] Latency
// =============================================================================

module tb_de10_soc_top;
  timeunit 1ns;
  timeprecision 1ps;

  logic       clk = 1'b0;
  always #10ns clk = ~clk; // 50 MHz DE10-Standard clock

  // No-Cache instance signals (start in active-low reset KEY[0]=0 at t=0)
  logic [3:0] key_nc = 4'b1110;
  logic [9:0] sw_nc  = 10'h0;
  logic [9:0] ledr_nc;
  logic [6:0] hex0_nc, hex1_nc, hex2_nc, hex3_nc, hex4_nc, hex5_nc;

  // With-Cache instance signals (start in active-low reset KEY[0]=0 at t=0)
  logic [3:0] key_wc = 4'b1110;
  logic [9:0] sw_wc  = 10'h0;
  logic [9:0] ledr_wc;
  logic [6:0] hex0_wc, hex1_wc, hex2_wc, hex3_wc, hex4_wc, hex5_wc;

  de10_soc_top #(.USE_CACHE(1'b0), .SIM_FAST(1'b1)) u_de10_nocache (
    .CLOCK_50 (clk),
    .KEY      (key_nc),
    .SW       (sw_nc),
    .LEDR     (ledr_nc),
    .HEX0     (hex0_nc), .HEX1(hex1_nc), .HEX2(hex2_nc),
    .HEX3     (hex3_nc), .HEX4(hex4_nc), .HEX5(hex5_nc)
  );

  de10_soc_top #(.USE_CACHE(1'b1), .SIM_FAST(1'b1)) u_de10_with_cache (
    .CLOCK_50 (clk),
    .KEY      (key_wc),
    .SW       (sw_wc),
    .LEDR     (ledr_wc),
    .HEX0     (hex0_wc), .HEX1(hex1_wc), .HEX2(hex2_wc),
    .HEX3     (hex3_wc), .HEX4(hex4_wc), .HEX5(hex5_wc)
  );

  task automatic run_nocache(input logic [1:0] lat_sel, input string label);
    int wd;
    sw_nc      = {7'd0, lat_sel, 1'b0};
    key_nc     = 4'b1110; // Press KEY[0] Reset
    repeat (10) @(posedge clk);
    key_nc     = 4'b1111; // Release Reset
    repeat (6) @(posedge clk);
    key_nc     = 4'b1101; // Press KEY[1] Start
    repeat (4) @(posedge clk);
    key_nc     = 4'b1111; // Release Start

    wd = 0;
    while (!(ledr_nc[0] && ledr_nc[4])) begin // DONE && CORE_SLEEP
      @(posedge clk);
      wd++;
      if (wd > 200000) $fatal(1, "[DE10_NOCACHE][%s] TIMEOUT!", label);
    end
    repeat (10) @(posedge clk);
    if (!ledr_nc[1] || ledr_nc[2]) begin
      $fatal(1, "[DE10_NOCACHE][%s] FAIL! LEDR=%b sig=%08h done=%08h fail=%08h",
             label, ledr_nc, u_de10_nocache.mb_sig, u_de10_nocache.mb_done, u_de10_nocache.mb_fail);
    end
    $display("PASS [DE10_NOCACHE][%s] cycles=%0d (0x%06h) sig=0x%08h LEDR=%b",
             label, u_de10_nocache.cycle_cnt_q, u_de10_nocache.cycle_cnt_q, u_de10_nocache.mb_sig, ledr_nc);
  endtask

  task automatic run_with_cache(input logic pf_en, input logic [1:0] lat_sel, input string label);
    int wd;
    sw_wc      = {7'd0, lat_sel, pf_en};
    key_wc     = 4'b1110; // Press KEY[0] Reset
    repeat (10) @(posedge clk);
    key_wc     = 4'b1111; // Release Reset
    repeat (6) @(posedge clk);
    key_wc     = 4'b1101; // Press KEY[1] Start
    repeat (4) @(posedge clk);
    key_wc     = 4'b1111; // Release Start

    wd = 0;
    while (!(ledr_wc[0] && ledr_wc[4])) begin // DONE && CORE_SLEEP
      @(posedge clk);
      wd++;
      if (wd > 200000) $fatal(1, "[DE10_WITH_CACHE][%s] TIMEOUT!", label);
    end
    repeat (10) @(posedge clk);
    if (!ledr_wc[1] || ledr_wc[2]) begin
      $fatal(1, "[DE10_WITH_CACHE][%s] FAIL! LEDR=%b sig=%08h done=%08h fail=%08h",
             label, ledr_wc, u_de10_with_cache.mb_sig, u_de10_with_cache.mb_done, u_de10_with_cache.mb_fail);
    end
    if (pf_en && !ledr_wc[3]) begin
      $fatal(1, "[DE10_WITH_CACHE][%s] Expected DOMINO_FIRED LEDR[3]=1 when PF=1!", label);
    end
    $display("PASS [DE10_WITH_CACHE][%s] cycles=%0d (0x%06h) sig=0x%08h domino_led=%0b LEDR=%b",
             label, u_de10_with_cache.cycle_cnt_q, u_de10_with_cache.cycle_cnt_q, u_de10_with_cache.mb_sig, ledr_wc[3], ledr_wc);
  endtask

  initial begin
    $display("======================================================================");
    $display(" DE10-STANDARD SOC TOP VERIFICATION (axi4_bram_l2_slave + de10_soc_top)");
    $display("======================================================================");

    // 1. BRAM_0WAIT (SW[2:1] = 00)
    run_nocache   (2'b00, "BRAM_0WAIT");
    run_with_cache(1'b0, 2'b00, "BRAM_0WAIT_PF0");
    run_with_cache(1'b1, 2'b00, "BRAM_0WAIT_PF1");

    // 2. DE10_SDRAM (SW[2:1] = 10)
    run_nocache   (2'b10, "DE10_SDRAM");
    run_with_cache(1'b0, 2'b10, "DE10_SDRAM_PF0");
    run_with_cache(1'b1, 2'b10, "DE10_SDRAM_PF1");

    $display("======================================================================");
    $display(" ALL 6/6 DE10-STANDARD SOC RUNS PASSED (0 ERRORS)!");
    $display("======================================================================");
    $finish;
  end

endmodule
