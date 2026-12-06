// IC-007: request ACK and first refill beat accepted on the same edge.
// Reference: C:/KLTN/main/specs.md, sections 1.5 and 2.3-2.6.
module tb_icache_first_beat_with_ack;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int REFILL_BEATS = 8;
  localparam int WATCHDOG_CYCLES = 256;
  localparam logic [31:0] LINE_BASE = 32'h0000_0100;

  logic clk_i = 0;
  logic rst_ni = 0;
  logic instr_req_i = 0;
  logic [31:2] instr_addr_i = 0;
  logic instr_gnt_o, instr_rvalid_o, instr_err_o;
  logic [31:0] instr_rdata_o;
  logic mem_req_o, mem_we_o;
  logic mem_ack_i = 0;
  logic [31:0] mem_addr_o;
  logic mem_rvalid_i = 0;
  logic [63:0] mem_rdata_i = 0;
  logic mem_rready_o, flush_ack_o;
  logic memory_busy = 0;
  logic memory_done = 0;
  logic [31:0] memory_base = 0;
  int memory_beat = 0;

  int cycle_count = 0;
  int request_count = 0;
  int response_count = 0;
  int memory_request_count = 0;
  int beat_count = 0;
  int simultaneous_count = 0;
  int install_count = 0;
  int accepted_cycle = 0;
  int ack_cycle = 0;
  int first_beat_cycle = 0;
  int response_latency = 0;
  logic pending = 0;
  logic [31:0] pending_addr = 0;
  logic [511:0] expected_refill = 0;
  logic stalled_beat = 0;
  logic [63:0] stalled_data = 0;
  logic wait_active = 0;
  logic [31:0] saved_mem_addr = 0;

  always #(CLOCK_PERIOD / 2.0) clk_i = ~clk_i;

  icache_top dut (
    .clk_i(clk_i), .rst_ni(rst_ni),
    .instr_req_i(instr_req_i), .instr_addr_i(instr_addr_i),
    .instr_gnt_o(instr_gnt_o), .instr_rvalid_o(instr_rvalid_o),
    .instr_rdata_o(instr_rdata_o), .instr_err_o(instr_err_o),
    .mem_req_o(mem_req_o), .mem_addr_o(mem_addr_o), .mem_we_o(mem_we_o),
    .mem_ack_i(mem_ack_i), .mem_rvalid_i(mem_rvalid_i),
    .mem_rdata_i(mem_rdata_i), .mem_rready_o(mem_rready_o),
    .flush_req_i(1'b0), .flush_ack_o(flush_ack_o)
  );

  // Observation only; no DUT state or array is driven by this testbench.
  wire [2:0] refill_index = dut.icache_wrapper_inst.refill_counter;
  wire [511:0] refill_buffer = dut.icache_wrapper_inst.refill_data_r;
  wire install = dut.icache_wrapper_inst.wr_en;
  wire line_valid =
    dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][0] |
    dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][1];

  function automatic logic [31:0] fetch_address(input int index);
    case (index)
      0: return 32'h0000_0100;
      1: return 32'h0000_0104;
      2: return 32'h0000_013C;
      default: return 32'hFFFF_FFFC;
    endcase
  endfunction

  function automatic logic [31:0] reference_word(input logic [31:0] address);
    return 32'hA500_0000 ^ (address >> 2);
  endfunction

  function automatic logic [63:0] reference_beat(
    input logic [31:0] base_address, input int index
  );
    return {reference_word(base_address + 32'(8 * index + 4)),
            reference_word(base_address + 32'(8 * index))};
  endfunction

  initial begin : memory_driver
    wait (rst_ni === 1'b1);
    do @(negedge clk_i); while (mem_req_o !== 1'b1);
    memory_base = mem_addr_o;
    memory_busy = 1;
    memory_beat = 0;
    mem_ack_i = 1;
    mem_rvalid_i = 1;
    mem_rdata_i = reference_beat(memory_base, 0);
    @(posedge clk_i);
    // Do not defer beat 0 if ready is low: this test requires concurrency.
    if (mem_req_o !== 1'b1 || mem_rready_o !== 1'b1)
      $fatal(1, "FAIL IC-007: first beat not accepted at the ACK edge");
    for (int k = 1; k < REFILL_BEATS; k++) begin
      @(negedge clk_i);
      mem_ack_i = 0;
      memory_beat = k;
      mem_rdata_i = reference_beat(memory_base, k);
      do @(posedge clk_i); while (mem_rready_o !== 1'b1);
    end
    @(negedge clk_i);
    mem_ack_i = 0;
    mem_rvalid_i = 0;
    mem_rdata_i = 64'hDEAD_BEEF_CAFE_FFFF;
    memory_busy = 0;
    memory_done = 1;
  end

  // All scoreboard state has one owner. Inputs are sampled before NBA.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      cycle_count = 0;
      request_count = 0;
      response_count = 0;
      memory_request_count = 0;
      beat_count = 0;
      simultaneous_count = 0;
      install_count = 0;
      accepted_cycle = 0;
      ack_cycle = 0;
      first_beat_cycle = 0;
      response_latency = 0;
      pending = 0;
      pending_addr = 0;
      expected_refill = 0;
      stalled_beat = 0;
      stalled_data = 0;
      wait_active = 0;
      saved_mem_addr = 0;
      if (instr_rvalid_o !== 1'b0 || mem_req_o !== 1'b0)
        $fatal(1, "FAIL IC-007: active/unknown control during reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL IC-007: watchdog timeout");
      if ($isunknown({instr_gnt_o, instr_rvalid_o, mem_req_o, mem_rready_o}))
        $fatal(1, "FAIL IC-007: unknown DUT handshake");
      if (mem_we_o !== 1'b0)
        $fatal(1, "FAIL IC-007: ICache issued a write");
      if (stalled_beat &&
          (mem_rvalid_i !== 1'b1 || mem_rdata_i !== stalled_data))
        $fatal(1, "FAIL IC-007: driver changed an unaccepted beat");
      stalled_beat = mem_rvalid_i && !mem_rready_o;
      stalled_data = mem_rdata_i;

      if (instr_req_i && instr_gnt_o) begin
        if (pending || request_count >= 3)
          $fatal(1, "FAIL IC-007: extra/outstanding CPU acceptance");
        if ({instr_addr_i, 2'b00} !== fetch_address(request_count))
          $fatal(1, "FAIL IC-007: wrong accepted CPU address/order");
        pending = 1;
        pending_addr = {instr_addr_i, 2'b00};
        accepted_cycle = cycle_count;
        request_count = request_count + 1;
      end

      if (wait_active && (mem_req_o !== 1'b1 || mem_addr_o !== saved_mem_addr))
        $fatal(1, "FAIL IC-007: request/address changed before ACK");
      if (mem_req_o) begin
        if (!pending || request_count != 1 || memory_request_count != 0 ||
            mem_addr_o !== LINE_BASE)
          $fatal(1, "FAIL IC-007: duplicate/warm/wrong-address memory request");
        if (!wait_active) saved_mem_addr = mem_addr_o;
      end
      wait_active = mem_req_o && !mem_ack_i;

      // Installation/response must use all eight previously accepted beats.
      if (install) begin
        if (beat_count != REFILL_BEATS || install_count != 0)
          $fatal(1, "FAIL IC-007: early/duplicate line installation");
        install_count = install_count + 1;
      end
      if (instr_rvalid_o) begin
        if (!pending || response_count >= 3 || beat_count != REFILL_BEATS ||
            install_count != 1 || simultaneous_count != 1)
          $fatal(1, "FAIL IC-007: early/extra/unsolicited CPU response");
        if (pending_addr !== fetch_address(response_count) ||
            instr_err_o !== 1'b0 || instr_rdata_o !== reference_word(pending_addr))
          $fatal(1, "FAIL IC-007: addr=%h data=%h expected=%h error=%b",
                 pending_addr, instr_rdata_o, reference_word(pending_addr), instr_err_o);
        response_latency = cycle_count - accepted_cycle;
        if (response_count != 0 && response_latency != 2)
          $fatal(1, "FAIL IC-007: warm latency=%0d expected=2", response_latency);
        $display("CHECK: addr=%h data=%h latency=%0d cycles time=%t",
                 pending_addr, instr_rdata_o, response_latency, $realtime);
        response_count = response_count + 1;
        pending = 0;
      end

      // Account for ACK before beat 0, both using the SAME receiving edge.
      if (mem_req_o && mem_ack_i) begin
        if (beat_count != 0 || mem_rvalid_i !== 1'b1 || mem_rready_o !== 1'b1)
          $fatal(1, "FAIL IC-007: ACK did not coincide with first-beat handshake");
        memory_request_count = memory_request_count + 1;
        simultaneous_count = simultaneous_count + 1;
        ack_cycle = cycle_count;
        $display("ACK_AND_BEAT0: addr=%h data=%h cycle=%0d time=%t",
                 mem_addr_o, mem_rdata_i, cycle_count, $realtime);
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (!pending || memory_request_count != 1 || beat_count >= REFILL_BEATS)
          $fatal(1, "FAIL IC-007: unsolicited/extra refill beat");
        if (beat_count == 0) begin
          if (!(mem_req_o && mem_ack_i))
            $fatal(1, "FAIL IC-007: first beat arrived after ACK");
          first_beat_cycle = cycle_count;
        end
        if (mem_rdata_i !== reference_beat(LINE_BASE, beat_count))
          $fatal(1, "FAIL IC-007: beat=%0d data=%h expected=%h",
                 beat_count, mem_rdata_i, reference_beat(LINE_BASE, beat_count));
        expected_refill[beat_count * 64 +: 64] = reference_beat(LINE_BASE, beat_count);
        $display("BEAT: index=%0d data=%h time=%t", beat_count, mem_rdata_i, $realtime);
        beat_count = beat_count + 1;
      end
    end
  end

  // Settled post-NBA checks, including the update immediately after ACK.
  always @(negedge clk_i) begin
    if (rst_ni && memory_request_count == 1) begin
      if (refill_buffer !== expected_refill)
        $fatal(1, "FAIL IC-007: incorrect buffer after accepted beat count=%0d", beat_count);
      if ($isunknown(refill_index) ||
          int'(refill_index) != ((beat_count < REFILL_BEATS) ? beat_count : 7))
        $fatal(1, "FAIL IC-007: index=%h accepted=%0d", refill_index, beat_count);
      if (beat_count < REFILL_BEATS &&
          (install !== 1'b0 || line_valid !== 1'b0 || instr_rvalid_o !== 1'b0))
        $fatal(1, "FAIL IC-007: partial line installed/responded early");
      if (install_count == 1 && line_valid !== 1'b1)
        $fatal(1, "FAIL IC-007: installed line not marked valid");
    end
  end

  task automatic fetch(input logic [31:0] address);
    int response_target;
    response_target = response_count + 1;
    @(negedge clk_i);
    instr_req_i = 1;
    instr_addr_i = address[31:2];
    do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i = 0;
    instr_addr_i = 0;
    while (response_count < response_target) @(negedge clk_i);
  endtask

  initial begin : cpu_driver
    $timeformat(-9, 2, " ns", 12);
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    fetch(fetch_address(0));
    fetch(fetch_address(1));
    fetch(fetch_address(2));
    repeat (4) @(negedge clk_i);
    if (request_count != 3 || response_count != 3 || memory_request_count != 1 ||
        beat_count != 8 || simultaneous_count != 1 || install_count != 1 ||
        ack_cycle == 0 || ack_cycle != first_beat_cycle || pending || wait_active ||
        memory_busy || !memory_done || mem_ack_i || mem_rvalid_i || stalled_beat)
      $fatal(1, "FAIL IC-007 totals: req=%0d rsp=%0d refill=%0d beats=%0d same_edge=%0d installs=%0d",
             request_count, response_count, memory_request_count,
             beat_count, simultaneous_count, install_count);
    $display("PASS: IC-007 first_beat_with_ack req=3 rsp=3 refill=1 beats=8 same_edge=1 installs=1 ack_cycle=%0d first_beat_cycle=%0d",
             ack_cycle, first_beat_cycle);
    $finish;
  end
endmodule
