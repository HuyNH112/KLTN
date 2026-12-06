// IC-004: offer request B while request A is still being refilled.
// Reference: C:/KLTN/main/specs.md, sections 1.5 and 2.3-2.6.
// CPU and memory BFMs drive ports only; no DUT state is forced.
module tb_icache_request_while_busy;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int REFILL_BEATS = 8;
  localparam int A_GAP_CYCLES = 4;
  localparam int WATCHDOG_CYCLES = 256;
  localparam logic [31:0] ADDR_A = 32'h0000_0100;
  localparam logic [31:0] ADDR_B = 32'h0000_0240;

  logic clk_i = 0;
  logic rst_ni = 0;
  logic instr_req_i = 0;
  logic [31:2] instr_addr_i = 0;
  logic instr_gnt_o, instr_rvalid_o, instr_err_o;
  logic [31:0] instr_rdata_o;
  logic mem_req_o, mem_we_o, mem_ack_i;
  logic [31:0] mem_addr_o;
  logic mem_rvalid_i = 0;
  logic [63:0] mem_rdata_i = 0;
  logic mem_rready_o, flush_ack_o;

  logic memory_busy = 0;
  logic [31:0] memory_base = 0;
  int model_request_count = 0;
  int memory_beat = 0;
  int gap_remaining = 0;

  int cycle_count = 0;
  int request_count = 0;
  int response_count = 0;
  int memory_request_count = 0;
  int beat_count = 0;
  int line_beat_count [0:1];
  int accepted_cycle [0:1];
  int response_latency = 0;
  int gap_count = 0;
  int b_wait_cycles = 0;
  int b_gap_wait_cycles = 0;
  int a_response_cycle = 0;
  int b_grant_cycle = 0;
  logic pending = 0;
  logic [31:0] pending_addr = 0;
  logic b_offered = 0;
  logic b_accepted = 0;
  logic cpu_stalled = 0;
  logic [31:2] held_cpu_addr = 0;
  logic beat_stalled = 0;
  logic [63:0] held_beat_data = 0;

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

  function automatic logic [31:0] reference_word(input logic [31:0] address);
    return 32'hA500_0000 ^ (address >> 2);
  endfunction

  function automatic logic [63:0] reference_beat(
    input logic [31:0] base_address,
    input int beat_index
  );
    return {reference_word(base_address + 32'(8 * beat_index + 4)),
            reference_word(base_address + 32'(8 * beat_index))};
  endfunction

  assign mem_ack_i = rst_ni && !memory_busy;

  // Model state and outputs change through NBA after receiving edges.
  // A has a four-edge invalid gap before beat 3; B is continuous.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_base <= 0;
      model_request_count <= 0;
      memory_beat <= 0;
      gap_remaining <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else if (mem_req_o && mem_ack_i) begin
      memory_busy <= 1;
      memory_base <= mem_addr_o;
      model_request_count <= model_request_count + 1;
      memory_beat <= 0;
      gap_remaining <= 0;
      mem_rvalid_i <= 1;
      mem_rdata_i <= reference_beat(mem_addr_o, 0);
    end else if (memory_busy) begin
      if (gap_remaining > 0) begin
        gap_remaining <= gap_remaining - 1;
        if (gap_remaining == 1) begin
          mem_rvalid_i <= 1;
          mem_rdata_i <= reference_beat(memory_base, memory_beat);
        end else begin
          mem_rdata_i <= 64'hDEAD_BEEF_CAFE_0000 ^ 64'(gap_remaining);
        end
      end else if (mem_rvalid_i && mem_rready_o) begin
        if (memory_beat == REFILL_BEATS - 1) begin
          memory_busy <= 0;
          mem_rvalid_i <= 0;
          mem_rdata_i <= 64'hDEAD_BEEF_CAFE_FFFF;
        end else begin
          memory_beat <= memory_beat + 1;
          if (model_request_count == 1 && memory_beat == 2) begin
            gap_remaining <= A_GAP_CYCLES;
            mem_rvalid_i <= 0;
            mem_rdata_i <= 64'hDEAD_BEEF_CAFE_0004;
          end else begin
            mem_rdata_i <= reference_beat(memory_base, memory_beat + 1);
          end
        end
      end
    end
  end

  // Scoreboard samples receiving-edge values, before DUT/model NBA updates.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      cycle_count = 0;
      request_count = 0;
      response_count = 0;
      memory_request_count = 0;
      beat_count = 0;
      gap_count = 0;
      b_wait_cycles = 0;
      b_gap_wait_cycles = 0;
      a_response_cycle = 0;
      b_grant_cycle = 0;
      response_latency = 0;
      pending = 0;
      pending_addr = 0;
      b_accepted = 0;
      cpu_stalled = 0;
      held_cpu_addr = 0;
      beat_stalled = 0;
      held_beat_data = 0;
      for (int n = 0; n < 2; n++) begin
        line_beat_count[n] = 0;
        accepted_cycle[n] = 0;
      end
      if (instr_rvalid_o !== 1'b0 || mem_req_o !== 1'b0)
        $fatal(1, "FAIL IC-004: active/unknown control during reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL IC-004: watchdog timeout; req=%0d rsp=%0d",
               request_count, response_count);
      if ($isunknown({instr_gnt_o, instr_rvalid_o, mem_req_o, mem_rready_o}))
        $fatal(1, "FAIL IC-004: unknown DUT handshake");
      if (mem_we_o !== 1'b0)
        $fatal(1, "FAIL IC-004: ICache issued a write");

      if (cpu_stalled &&
          (instr_req_i !== 1'b1 || instr_addr_i !== held_cpu_addr))
        $fatal(1, "FAIL IC-004: CPU driver changed request before grant");
      cpu_stalled = instr_req_i && !instr_gnt_o;
      held_cpu_addr = instr_addr_i;
      if (beat_stalled &&
          (mem_rvalid_i !== 1'b1 || mem_rdata_i !== held_beat_data))
        $fatal(1, "FAIL IC-004: memory driver changed an unaccepted beat");
      beat_stalled = mem_rvalid_i && !mem_rready_o;
      held_beat_data = mem_rdata_i;

      // Current wrapper permits one outstanding and no grant in RESPONSE.
      // Check pending before processing this edge's grant/response.
      if (pending && instr_gnt_o !== 1'b0)
        $fatal(1, "FAIL IC-004: grant asserted while previous request pending");
      if (b_offered && !b_accepted) begin
        if (instr_req_i !== 1'b1 || instr_addr_i !== ADDR_B[31:2])
          $fatal(1, "FAIL IC-004: request B not held through grant");
        if (!instr_gnt_o && response_count == 0) begin
          if (!pending || request_count != 1 || pending_addr !== ADDR_A)
            $fatal(1, "FAIL IC-004: lost A context while B waits");
          b_wait_cycles = b_wait_cycles + 1;
          $display("WAIT_B: edge=%0d pending_addr=%h beats_A=%0d time=%t",
                   b_wait_cycles, pending_addr, line_beat_count[0], $realtime);
        end
      end

      if (instr_req_i && instr_gnt_o) begin
        if (pending || request_count >= 2)
          $fatal(1, "FAIL IC-004: extra/outstanding CPU acceptance");
        if ({instr_addr_i, 2'b00} !== ((request_count == 0) ? ADDR_A : ADDR_B))
          $fatal(1, "FAIL IC-004: wrong accepted address/order");
        if (request_count == 1) begin
          if (!b_offered || response_count != 1 ||
              b_gap_wait_cycles != A_GAP_CYCLES || b_wait_cycles < A_GAP_CYCLES)
            $fatal(1, "FAIL IC-004: B accepted without required busy-wait evidence");
          b_accepted = 1;
          b_grant_cycle = cycle_count;
        end
        accepted_cycle[request_count] = cycle_count;
        pending_addr = {instr_addr_i, 2'b00};
        pending = 1;
        request_count = request_count + 1;
        $display("GRANT: request=%0d addr=%h time=%t",
                 request_count, pending_addr, $realtime);
      end

      if (mem_req_o) begin
        if (!pending || memory_request_count >= 2 ||
            request_count != memory_request_count + 1)
          $fatal(1, "FAIL IC-004: unexpected/duplicate memory request");
        if (mem_addr_o !== {pending_addr[31:6], 6'b0})
          $fatal(1, "FAIL IC-004: memory address does not match accepted CPU request");
      end
      if (mem_req_o && mem_ack_i) begin
        memory_request_count = memory_request_count + 1;
        $display("ACK: refill=%0d addr=%h time=%t",
                 memory_request_count, mem_addr_o, $realtime);
      end
      if (memory_request_count == 1 && line_beat_count[0] == 3 &&
          !mem_rvalid_i) begin
        gap_count = gap_count + 1;
        if (b_offered && !b_accepted && instr_req_i && !instr_gnt_o)
          b_gap_wait_cycles = b_gap_wait_cycles + 1;
        $display("GAP_A: edge=%0d B_waiting=%b time=%t",
                 gap_count, b_offered && !b_accepted, $realtime);
      end

      // An early response cannot be hidden by counting the final beat on
      // the same edge. Verify complete line before handling new beat data.
      if (instr_rvalid_o) begin
        if (!pending || response_count >= 2 ||
            memory_request_count != response_count + 1)
          $fatal(1, "FAIL IC-004: extra/unsolicited/out-of-order response");
        if (line_beat_count[response_count] != REFILL_BEATS)
          $fatal(1, "FAIL IC-004: response before complete refill");
        if (pending_addr !== ((response_count == 0) ? ADDR_A : ADDR_B) ||
            instr_err_o !== 1'b0 || instr_rdata_o !== reference_word(pending_addr))
          $fatal(1, "FAIL IC-004: addr=%h data=%h expected=%h error=%b",
                 pending_addr, instr_rdata_o, reference_word(pending_addr), instr_err_o);
        response_latency = cycle_count - accepted_cycle[response_count];
        if (response_count == 0) a_response_cycle = cycle_count;
        response_count = response_count + 1;
        pending = 0;
        $display("CHECK: response=%0d addr=%h data=%h latency=%0d cycles time=%t",
                 response_count, pending_addr, instr_rdata_o, response_latency, $realtime);
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (memory_request_count < 1 || memory_request_count > 2 || !pending)
          $fatal(1, "FAIL IC-004: unsolicited refill beat");
        if (line_beat_count[memory_request_count - 1] >= REFILL_BEATS)
          $fatal(1, "FAIL IC-004: extra refill beat");
        if (mem_rdata_i !== reference_beat(
              (memory_request_count == 1) ? ADDR_A : ADDR_B,
              line_beat_count[memory_request_count - 1]))
          $fatal(1, "FAIL IC-004: wrong refill data/context");
        $display("BEAT: refill=%0d index=%0d data=%h time=%t",
                 memory_request_count, line_beat_count[memory_request_count - 1],
                 mem_rdata_i, $realtime);
        line_beat_count[memory_request_count - 1] =
          line_beat_count[memory_request_count - 1] + 1;
        beat_count = beat_count + 1;
      end
      if (request_count - response_count < 0 || request_count - response_count > 1)
        $fatal(1, "FAIL IC-004: invalid outstanding count");
    end
  end

  initial begin : cpu_driver
    $timeformat(-9, 2, " ns", 12);
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    @(negedge clk_i);
    instr_addr_i = ADDR_A[31:2];
    instr_req_i = 1;
    do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i = 0;
    instr_addr_i = 0;

    // Offer B at the first falling edge after A's third accepted beat.
    // The monitor must prove all four gap edges were actually backpressured.
    while (line_beat_count[0] < 3) @(negedge clk_i);
    instr_addr_i = ADDR_B[31:2];
    instr_req_i = 1;
    b_offered = 1;
    $display("OFFER_B: addr=%h while_A_beats=%0d time=%t",
             ADDR_B, line_beat_count[0], $realtime);
    do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i = 0;
    instr_addr_i = 0;
    while (response_count < 2) @(negedge clk_i);
    repeat (4) @(negedge clk_i);

    if (request_count != 2 || response_count != 2 ||
        memory_request_count != 2 || model_request_count != 2 || beat_count != 16 ||
        line_beat_count[0] != 8 || line_beat_count[1] != 8 ||
        gap_count != A_GAP_CYCLES || b_gap_wait_cycles != A_GAP_CYCLES ||
        b_wait_cycles < A_GAP_CYCLES || !b_accepted ||
        b_grant_cycle <= a_response_cycle || pending || memory_busy ||
        mem_rvalid_i || cpu_stalled || beat_stalled)
      $fatal(1, "FAIL IC-004 totals: req=%0d rsp=%0d refill=%0d beats=%0d gaps=%0d busy_wait=%0d gap_wait=%0d",
             request_count, response_count, memory_request_count, beat_count,
             gap_count, b_wait_cycles, b_gap_wait_cycles);
    $display("PASS: IC-004 request_while_busy req=2 rsp=2 refill=2 beats=16 gaps=4 B_gap_wait=4 B_busy_wait=%0d order=A,B",
             b_wait_cycles);
    $finish;
  end
endmodule
