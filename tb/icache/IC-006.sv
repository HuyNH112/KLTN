// IC-006: exactly-once, ordered responses for a deterministic hit/miss stream.
// Reference: C:/KLTN/main/specs.md, sections 1.5 and 2.3-2.6.
module tb_icache_response_accounting;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int FETCH_COUNT = 12;
  localparam int REFILL_COUNT = 4;
  localparam int REFILL_BEATS = 8;
  localparam int GAP_CYCLES = 2;
  localparam int WATCHDOG_CYCLES = 2048;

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
  int model_wait_count = 0;
  int memory_beat = 0;
  int gap_remaining = 0;

  typedef struct packed {
    logic [31:0] address;
    logic [31:0] data;
    logic miss;
    int grant_cycle;
  } expected_t;
  expected_t expected_queue[$];
  expected_t entry;
  int cycle_count = 0;
  int request_count = 0;
  int response_count = 0;
  int memory_request_count = 0;
  int beat_count = 0;
  int gap_count = 0;
  int hit_count = 0;
  int miss_count = 0;
  int install_count = 0;
  int queue_depth = 0;
  int busy_offer_cycles = 0;
  int observed_wait_count = 0;
  int waits_per_refill [0:3];
  int gaps_per_refill [0:3];
  int beats_per_refill [0:3];
  int response_latency = 0;
  logic lookup_seen = 0;
  logic request_refill_sent = 0;
  logic refill_active = 0;
  logic wait_active = 0;
  logic [31:0] saved_mem_addr = 0;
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

  // Observation only: the oracle does not use these signals to predict data.
  wire lookup_hit = dut.icache_wrapper_inst.hit_o;
  wire lookup_miss = dut.icache_wrapper_inst.miss_o;
  wire install = dut.icache_wrapper_inst.wr_en;

  function automatic logic [31:0] fetch_address(input int index);
    case (index)
      0: return 32'h100;
      1: return 32'h104;
      2: return 32'h140;
      3: return 32'h100;
      4: return 32'h144;
      5: return 32'h180;
      6: return 32'h13C;
      7: return 32'h140;
      8: return 32'h184;
      9: return 32'h1C0;
      10: return 32'h100;
      11: return 32'h1FC;
      default: return 32'hFFFF_FFFC;
    endcase
  endfunction

  // Four distinct sets, initially invalid; no eviction in this sequence.
  function automatic bit expected_miss(input int index);
    return index == 0 || index == 2 || index == 5 || index == 9;
  endfunction

  function automatic int ack_wait(input int refill_index);
    case (refill_index)
      1: return 1;
      2: return 3;
      default: return 0;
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

  assign mem_ack_i = rst_ni && mem_req_o && !memory_busy &&
                     (model_wait_count >= ack_wait(model_request_count));

  always @(posedge clk_i) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_base <= 0;
      model_request_count <= 0;
      model_wait_count <= 0;
      memory_beat <= 0;
      gap_remaining <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else begin
      if (mem_req_o && !mem_ack_i && !memory_busy)
        model_wait_count <= model_wait_count + 1;
      if (mem_req_o && mem_ack_i) begin
        memory_busy <= 1;
        memory_base <= mem_addr_o;
        model_request_count <= model_request_count + 1;
        model_wait_count <= 0;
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
            if (memory_beat == 3) begin
              gap_remaining <= GAP_CYCLES;
              mem_rvalid_i <= 0;
              mem_rdata_i <= 64'hDEAD_BEEF_CAFE_0002;
            end else begin
              mem_rdata_i <= reference_beat(memory_base, memory_beat + 1);
            end
          end
        end
      end
    end
  end

  // One monitor owns all scoreboard state and samples before NBA updates.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      expected_queue.delete();
      cycle_count = 0;
      request_count = 0;
      response_count = 0;
      memory_request_count = 0;
      beat_count = 0;
      gap_count = 0;
      hit_count = 0;
      miss_count = 0;
      install_count = 0;
      queue_depth = 0;
      busy_offer_cycles = 0;
      observed_wait_count = 0;
      response_latency = 0;
      lookup_seen = 0;
      request_refill_sent = 0;
      refill_active = 0;
      wait_active = 0;
      saved_mem_addr = 0;
      cpu_stalled = 0;
      held_cpu_addr = 0;
      beat_stalled = 0;
      held_beat_data = 0;
      for (int n = 0; n < REFILL_COUNT; n++) begin
        waits_per_refill[n] = 0;
        gaps_per_refill[n] = 0;
        beats_per_refill[n] = 0;
      end
      if (instr_rvalid_o !== 1'b0 || mem_req_o !== 1'b0)
        $fatal(1, "FAIL IC-006: active/unknown control during reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL IC-006: watchdog req=%0d rsp=%0d", request_count, response_count);
      if ($isunknown({instr_gnt_o, instr_rvalid_o, mem_req_o, mem_rready_o,
                      lookup_hit, lookup_miss, install}))
        $fatal(1, "FAIL IC-006: unknown DUT control");
      if (mem_we_o !== 1'b0)
        $fatal(1, "FAIL IC-006: ICache issued a write");
      if (cpu_stalled && (instr_req_i !== 1'b1 || instr_addr_i !== held_cpu_addr))
        $fatal(1, "FAIL IC-006: CPU driver changed an unaccepted request");
      cpu_stalled = instr_req_i && !instr_gnt_o;
      held_cpu_addr = instr_addr_i;
      if (cpu_stalled) busy_offer_cycles = busy_offer_cycles + 1;
      if (beat_stalled && (mem_rvalid_i !== 1'b1 || mem_rdata_i !== held_beat_data))
        $fatal(1, "FAIL IC-006: memory driver changed an unaccepted beat");
      beat_stalled = mem_rvalid_i && !mem_rready_o;
      held_beat_data = mem_rdata_i;

      if (expected_queue.size() != 0 && instr_gnt_o !== 1'b0)
        $fatal(1, "FAIL IC-006: grant while previous request pending");
      if (instr_req_i && instr_gnt_o) begin
        if (request_count >= FETCH_COUNT || expected_queue.size() != 0)
          $fatal(1, "FAIL IC-006: extra/outstanding acceptance");
        if ({instr_addr_i, 2'b00} !== fetch_address(request_count))
          $fatal(1, "FAIL IC-006: accepted address out of stimulus order");
        entry.address = {instr_addr_i, 2'b00};
        entry.data = reference_word(entry.address);
        entry.miss = expected_miss(request_count);
        entry.grant_cycle = cycle_count;
        expected_queue.push_back(entry);
        request_count = request_count + 1;
        lookup_seen = 0;
        request_refill_sent = 0;
        $display("GRANT: index=%0d addr=%h expected_miss=%b time=%t",
                 request_count - 1, entry.address, entry.miss, $realtime);
      end
      if (lookup_hit || lookup_miss) begin
        if (expected_queue.size() != 1 || lookup_seen || (lookup_hit && lookup_miss))
          $fatal(1, "FAIL IC-006: extra/invalid lookup");
        entry = expected_queue[0];
        if (lookup_miss !== entry.miss || lookup_hit !== !entry.miss)
          $fatal(1, "FAIL IC-006: incorrect hit/miss addr=%h", entry.address);
        lookup_seen = 1;
        if (lookup_hit) hit_count = hit_count + 1;
        else miss_count = miss_count + 1;
      end

      if (wait_active && (mem_req_o !== 1'b1 || mem_addr_o !== saved_mem_addr))
        $fatal(1, "FAIL IC-006: request/address changed before ACK");
      if (mem_req_o) begin
        if (expected_queue.size() != 1 || memory_request_count >= REFILL_COUNT)
          $fatal(1, "FAIL IC-006: unsolicited/extra memory request");
        entry = expected_queue[0];
        if (!entry.miss || !lookup_seen || request_refill_sent ||
            mem_addr_o !== {entry.address[31:6], 6'b0})
          $fatal(1, "FAIL IC-006: duplicate/warm/wrong-context memory request");
        if (!wait_active) saved_mem_addr = mem_addr_o;
        if (!mem_ack_i) observed_wait_count = observed_wait_count + 1;
        else begin
          if (observed_wait_count != ack_wait(memory_request_count))
            $fatal(1, "FAIL IC-006: wrong ACK wait at refill=%0d", memory_request_count);
          waits_per_refill[memory_request_count] = observed_wait_count;
          $display("ACK: refill=%0d addr=%h waits=%0d time=%t",
                   memory_request_count, mem_addr_o, observed_wait_count, $realtime);
          memory_request_count = memory_request_count + 1;
          observed_wait_count = 0;
          request_refill_sent = 1;
          refill_active = 1;
        end
      end
      wait_active = mem_req_o && !mem_ack_i;

      // Exclude the ACK edge; this memory model starts beat 0 afterwards.
      if (refill_active && !(mem_req_o && mem_ack_i) && !mem_rvalid_i) begin
        if (beats_per_refill[memory_request_count - 1] != 4)
          $fatal(1, "FAIL IC-006: gap at wrong beat position");
        gaps_per_refill[memory_request_count - 1] =
          gaps_per_refill[memory_request_count - 1] + 1;
        gap_count = gap_count + 1;
        $display("GAP: refill=%0d edge=%0d time=%t", memory_request_count - 1,
                 gaps_per_refill[memory_request_count - 1], $realtime);
      end
      if (install) begin
        if (memory_request_count == 0 || refill_active ||
            install_count != memory_request_count - 1)
          $fatal(1, "FAIL IC-006: early/duplicate line installation");
        install_count = install_count + 1;
      end
      // Process response before this edge's beat to reject premature completion.
      if (instr_rvalid_o) begin
        if (expected_queue.size() != 1 || !lookup_seen)
          $fatal(1, "FAIL IC-006: unsolicited/duplicate response");
        entry = expected_queue[0];
        if (entry.address !== fetch_address(response_count) ||
            instr_rdata_o !== entry.data || instr_err_o !== 1'b0)
          $fatal(1, "FAIL IC-006: response=%0d addr=%h data=%h expected=%h",
                 response_count, entry.address, instr_rdata_o, entry.data);
        if (entry.miss && (!request_refill_sent || refill_active ||
                          install_count != memory_request_count))
          $fatal(1, "FAIL IC-006: miss response without complete installed line");
        if (!entry.miss && request_refill_sent)
          $fatal(1, "FAIL IC-006: warm response generated refill");
        response_latency = cycle_count - entry.grant_cycle;
        if (!entry.miss && response_latency != 2)
          $fatal(1, "FAIL IC-006: warm latency=%0d expected=2", response_latency);
        $display("CHECK: index=%0d addr=%h data=%h miss=%b latency=%0d cycles time=%t",
                 response_count, entry.address, instr_rdata_o,
                 entry.miss, response_latency, $realtime);
        entry = expected_queue.pop_front();
        response_count = response_count + 1;
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (!refill_active || expected_queue.size() != 1)
          $fatal(1, "FAIL IC-006: unsolicited/extra refill beat");
        entry = expected_queue[0];
        if (mem_rdata_i !== reference_beat({entry.address[31:6], 6'b0},
                                beats_per_refill[memory_request_count - 1]))
          $fatal(1, "FAIL IC-006: wrong beat data/context");
        beats_per_refill[memory_request_count - 1] =
          beats_per_refill[memory_request_count - 1] + 1;
        beat_count = beat_count + 1;
        if (beats_per_refill[memory_request_count - 1] == REFILL_BEATS) begin
          if (gaps_per_refill[memory_request_count - 1] != GAP_CYCLES)
            $fatal(1, "FAIL IC-006: incomplete gap schedule");
          refill_active = 0;
        end
      end
      queue_depth = expected_queue.size();
      if (request_count - response_count != queue_depth || queue_depth > 1)
        $fatal(1, "FAIL IC-006: conservation/outstanding mismatch");
    end
  end

  initial begin : cpu_driver
    $timeformat(-9, 2, " ns", 12);
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    // Offer the next payload immediately after each grant, even while busy.
    // A continuously asserted req is legal; each grant accepts one payload.
    for (int n = 0; n < FETCH_COUNT; n++) begin
      @(negedge clk_i);
      instr_req_i = 1;
      instr_addr_i = fetch_address(n) >> 2;
      do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    end
    @(negedge clk_i);
    instr_req_i = 0;
    instr_addr_i = 0;
    while (response_count < FETCH_COUNT) @(negedge clk_i);
    repeat (4) @(negedge clk_i);
    for (int n = 0; n < REFILL_COUNT; n++)
      if (waits_per_refill[n] != ack_wait(n) ||
          gaps_per_refill[n] != GAP_CYCLES || beats_per_refill[n] != REFILL_BEATS)
        $fatal(1, "FAIL IC-006: incomplete schedule at refill=%0d", n);
    if (request_count != 12 || response_count != 12 || memory_request_count != 4 ||
        model_request_count != 4 || beat_count != 32 || gap_count != 8 ||
        hit_count != 8 || miss_count != 4 || install_count != 4 ||
        expected_queue.size() != 0 || queue_depth != 0 || busy_offer_cycles == 0 ||
        wait_active || observed_wait_count != 0 || refill_active || memory_busy ||
        mem_rvalid_i || cpu_stalled || beat_stalled)
      $fatal(1, "FAIL IC-006 totals: req=%0d rsp=%0d refill=%0d beats=%0d gaps=%0d hit=%0d miss=%0d",
             request_count, response_count, memory_request_count,
             beat_count, gap_count, hit_count, miss_count);
    $display("PASS: IC-006 response_accounting req=12 rsp=12 hit=8 miss=4 refill=4 beats=32 gaps=8 ack_waits=0,1,3,0 queue=0");
    $finish;
  end
endmodule
