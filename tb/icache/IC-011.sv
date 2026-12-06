// IC-011: common DUT/memory reset after exactly three accepted refill beats.
// Reference: C:/KLTN/main/specs.md: asynchronous active-low reset,
// one outstanding CPU request, 64-byte line, eight 64-bit refill beats.
// CPU and memory stimulus use public ports only; hierarchy is observation only.
module tb_icache_reset_during_refill;
  timeunit 1ns;
  timeprecision 1ps;
  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int WATCHDOG_CYCLES = 256;
  localparam logic [31:0] ADDR_A = 32'h0000_0100;

  logic clk_i = 0, rst_ni = 0;
  logic instr_req_i = 0;
  logic [31:2] instr_addr_i = 0;
  logic instr_gnt_o, instr_rvalid_o, instr_err_o;
  logic [31:0] instr_rdata_o;
  logic mem_req_o, mem_we_o, mem_ack_i, mem_rready_o, flush_ack_o;
  logic [31:0] mem_addr_o;
  logic mem_rvalid_i = 0;
  logic [63:0] mem_rdata_i = 0;
  logic memory_busy = 0, memory_paused = 0;
  logic [31:0] memory_base = 0;
  int memory_beat = 0, epoch_id = 0;

  logic pending = 0, refill_sent = 0, lookup_seen = 0;
  logic expected_hit = 0;
  logic [31:0] pending_addr = 0;
  logic [511:0] expected_refill = 0;
  int cycle_count = 0, accepted_cycle = 0, response_latency = 0;
  int request_count = 0, response_count = 0, memory_request_count = 0;
  int beat_count = 0, transaction_beats = 0;
  int hit_count = 0, miss_count = 0, install_count = 0;
  // These totals deliberately survive reset, including the canceled request.
  int total_requests = 0, total_responses = 0, total_refills = 0;
  int total_beats = 0, canceled_requests = 0, aborted_beats = 0;
  int reset_check_count = 0;
  logic reset_during_refill_seen = 0;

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
  wire lookup_hit = dut.icache_wrapper_inst.hit_o;
  wire lookup_miss = dut.icache_wrapper_inst.miss_o;
  wire install = dut.icache_wrapper_inst.wr_en;
  wire [2:0] cache_state = dut.icache_wrapper_inst.state;
  wire [2:0] refill_index = dut.icache_wrapper_inst.refill_counter;
  wire [511:0] refill_buffer = dut.icache_wrapper_inst.refill_data_r;
  wire valid_way0 = dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][0];
  wire valid_way1 = dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][1];

  function automatic logic [31:0] reference_word(input logic [31:0] address);
    return 32'hA500_0000 ^ (address >> 2);
  endfunction
  function automatic logic [63:0] reference_beat(input logic [31:0] base, input int k);
    return {reference_word(base + 32'(8*k+4)), reference_word(base + 32'(8*k))};
  endfunction

  // Common reset contract: memory discards its old transaction too.
  // Epoch 0 pauses after beat 2, so reset cannot race a fourth accepted beat.
  assign mem_ack_i = rst_ni && !memory_busy;
  always @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_paused <= 0;
      memory_base <= 0;
      memory_beat <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else begin
      if (mem_req_o && mem_ack_i) begin
        memory_busy <= 1;
        memory_base <= mem_addr_o;
        memory_beat <= 0;
        mem_rvalid_i <= 1;
        mem_rdata_i <= reference_beat(mem_addr_o, 0);
      end else if (mem_rvalid_i && mem_rready_o) begin
        if (epoch_id == 0 && memory_beat == 2) begin
          memory_paused <= 1;
          mem_rvalid_i <= 0;
          mem_rdata_i <= 64'hDEAD_BEEF_CAFE_FFFF;
        end else if (memory_beat == 7) begin
          memory_busy <= 0;
          mem_rvalid_i <= 0;
          mem_rdata_i <= 64'hDEAD_BEEF_CAFE_FFFF;
        end else begin
          memory_beat <= memory_beat + 1;
          mem_rdata_i <= reference_beat(memory_base, memory_beat + 1);
        end
      end
    end
  end

  // All counters below have one owner. Handshakes sample pre-NBA values.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      if (pending) begin
        if (epoch_id != 0 || canceled_requests != 0 || request_count != 1 ||
            response_count != 0 || memory_request_count != 1 || beat_count != 3 ||
            install_count != 0 || !reset_during_refill_seen)
          $fatal(1, "IC-011: reset did not cancel the intended partial refill");
        canceled_requests++;
        aborted_beats = beat_count;
        $display("[IC-011] RESET_CANCEL accepted=1 responses=0 beats=%0d time=%0t",
                 aborted_beats, $time);
      end
      pending = 0;
      refill_sent = 0;
      lookup_seen = 0;
      expected_hit = 0;
      pending_addr = 0;
      expected_refill = 0;
      cycle_count = 0;
      accepted_cycle = 0;
      response_latency = 0;
      request_count = 0;
      response_count = 0;
      memory_request_count = 0;
      beat_count = 0;
      transaction_beats = 0;
      hit_count = 0;
      miss_count = 0;
      install_count = 0;
      // Reset was driven on a falling edge: asynchronous updates have settled.
      if (instr_gnt_o !== 0 || instr_rvalid_o !== 0 || mem_req_o !== 0 ||
          mem_rready_o !== 0 || install !== 0 || cache_state !== 3'd0 ||
          refill_index !== 0 || refill_buffer !== 0 || mem_rvalid_i !== 0)
        $fatal(1, "IC-011: control/refill state not cleared during reset");
      for (int s = 0; s < 64; s++)
        for (int w = 0; w < 2; w++)
          if (dut.icache_wrapper_inst.tag_array_inst.valid_sram[s][w] !== 0)
            $fatal(1, "IC-011: valid bit survived reset: set=%0d way=%0d", s, w);
      reset_check_count++;
    end else begin
      cycle_count++;
      if (cycle_count > WATCHDOG_CYCLES)
        $fatal(1, "IC-011: watchdog epoch=%0d", epoch_id);
      if ($isunknown({instr_gnt_o, instr_rvalid_o, instr_err_o,
                      mem_req_o, mem_we_o, mem_rready_o, lookup_hit, lookup_miss, install}))
        $fatal(1, "IC-011: unknown control output");
      if (mem_we_o !== 0 || instr_err_o !== 0)
        $fatal(1, "IC-011: unexpected write/error");

      if (instr_req_i && instr_gnt_o) begin
        if (pending || {instr_addr_i, 2'b00} !== ADDR_A || request_count >= 2 ||
            (epoch_id == 0 && request_count != 0))
          $fatal(1, "IC-011: unexpected CPU acceptance");
        pending = 1;
        pending_addr = {instr_addr_i, 2'b00};
        expected_hit = (epoch_id == 1 && request_count == 1);
        refill_sent = 0;
        lookup_seen = 0;
        transaction_beats = 0;
        expected_refill = 0;
        accepted_cycle = cycle_count;
        request_count++;
        total_requests++;
      end
      if (lookup_hit || lookup_miss) begin
        if (!pending || lookup_seen || lookup_hit !== expected_hit ||
            lookup_miss !== !expected_hit)
          $fatal(1, "IC-011: incorrect lookup after reset or duplicate lookup");
        lookup_seen = 1;
        if (lookup_hit) hit_count++;
        else miss_count++;
      end
      if (mem_req_o) begin
        if (!pending || expected_hit || refill_sent || mem_addr_o !== ADDR_A)
          $fatal(1, "IC-011: unexpected memory request/address");
        if (mem_ack_i) begin
          refill_sent = 1;
          memory_request_count++;
          total_refills++;
        end
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (!pending || !refill_sent || transaction_beats >= 8 ||
            (epoch_id == 0 && transaction_beats >= 3) ||
            mem_rdata_i !== reference_beat(ADDR_A, transaction_beats))
          $fatal(1, "IC-011: unexpected/corrupt refill beat");
        expected_refill[64*transaction_beats +: 64] = mem_rdata_i;
        transaction_beats++;
        beat_count++;
        total_beats++;
      end
      if (install) begin
        if (epoch_id != 1 || !pending || expected_hit || transaction_beats != 8 ||
            refill_buffer !== expected_refill || install_count != 0)
          $fatal(1, "IC-011: premature/incorrect/duplicate install");
        install_count++;
      end
      if (instr_rvalid_o) begin
        if (epoch_id != 1 || !pending || !lookup_seen ||
            instr_rdata_o !== reference_word(pending_addr) ||
            (!expected_hit && (transaction_beats != 8 || install_count != 1)) ||
            (expected_hit && refill_sent))
          $fatal(1, "IC-011: stale, unsolicited, premature or incorrect response");
        response_latency = cycle_count - accepted_cycle;
        if (response_latency != (expected_hit ? 2 : 12))
          $fatal(1, "IC-011: response latency=%0d expected=%0d",
                 response_latency, expected_hit ? 2 : 12);
        pending = 0;
        response_count++;
        total_responses++;
        $display("[IC-011] RECOVERY response=%0d hit=%0b data=%08h latency=%0d time=%0t",
                 response_count, expected_hit, instr_rdata_o, response_latency, $time);
      end
    end
    if (total_requests != total_responses + canceled_requests + int'(pending))
      $fatal(1, "IC-011: accepted/response/canceled accounting mismatch");
  end

  // Settled observation only: never write or force any internal DUT signal.
  always @(negedge clk_i) begin
    if (rst_ni && pending && refill_sent && !expected_hit) begin
      if (refill_buffer !== expected_refill)
        $fatal(1, "IC-011: refill buffer differs from accepted beats");
      if (transaction_beats < 8 && (valid_way0 || valid_way1 || install))
        $fatal(1, "IC-011: partial line became valid before full refill");
    end
  end

  task automatic offer_request;
    @(negedge clk_i);
    instr_req_i = 1;
    instr_addr_i = ADDR_A[31:2];
    do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i = 0;
    instr_addr_i = 0;
  endtask
  task automatic fetch_and_wait;
    int target;
    target = response_count + 1;
    offer_request();
    while (response_count < target) @(negedge clk_i);
  endtask

  initial begin
    $timeformat(-9, 2, " ns", 12);
    $display("[IC-011] Common reset during refill; DUT-only reset/late memory responses are outside scope.");
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    offer_request();
    while (beat_count < 3) @(negedge clk_i);
    if (!pending || !memory_busy || !memory_paused || mem_rvalid_i !== 0 ||
        refill_index !== 3'd3 || valid_way0 || valid_way1 || instr_rvalid_o ||
        response_count != 0 || install_count != 0)
      $fatal(1, "IC-011: abort stimulus not positioned after exactly three beats");
    reset_during_refill_seen = 1;
    rst_ni = 0;
    repeat (4) @(negedge clk_i);
    if (canceled_requests != 1 || aborted_beats != 3)
      $fatal(1, "IC-011: canceled transaction was not recorded");
    epoch_id = 1;
    rst_ni = 1;
    fetch_and_wait();
    fetch_and_wait();
    repeat (4) @(negedge clk_i);
    if (pending || memory_busy || mem_rvalid_i || request_count != 2 || response_count != 2 ||
        memory_request_count != 1 || beat_count != 8 || miss_count != 1 || hit_count != 1 ||
        install_count != 1 || total_requests != 3 || total_responses != 2 ||
        canceled_requests != 1 || total_refills != 2 || total_beats != 11 ||
        reset_check_count < 8 || !valid_way0 || valid_way1)
      $fatal(1, "IC-011: final recovery counts/state mismatch");
    $display("[IC-011] PASS accepted=%0d responses=%0d canceled=%0d refills=%0d beats=%0d recovery_hit=%0d recovery_miss=%0d",
             total_requests, total_responses, canceled_requests, total_refills,
             total_beats, hit_count, miss_count);
    $finish;
  end
endmodule
