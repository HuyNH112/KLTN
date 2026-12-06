// IC-009 (formerly IC-012): read every word of a line under five patterns.
// Reference: C:/KLTN/main/specs.md, sections 1.5 and 2.1-2.6.
module tb_icache_all_refill_beats_data;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int PATTERN_COUNT = 5;
  localparam int WORD_COUNT = 16;
  localparam int REFILL_BEATS = 8;
  localparam int WATCHDOG_CYCLES = 4096;
  localparam logic [31:0] LINE_BASE = 32'h0000_0100;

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
  int pattern_id = 0;
  int memory_beat = 0;
  logic memory_busy = 0;
  logic memory_served = 0;
  logic [31:0] memory_base = 0;

  int cycle_count = 0;
  int request_count = 0;
  int response_count = 0;
  int memory_request_count = 0;
  int beat_count = 0;
  int hit_count = 0;
  int miss_count = 0;
  int install_count = 0;
  int accepted_cycle = 0;
  int response_latency = 0;
  int cold_latency = 0;
  logic pending = 0;
  logic lookup_seen = 0;
  logic [31:0] pending_addr = 0;
  logic [511:0] expected_refill = 0;
  logic [15:0] word_checked = 0;
  logic stalled_beat = 0;
  logic [63:0] stalled_data = 0;

  // Accumulated evidence survives reset between pattern subruns.
  logic [79:0] checked_words = 0;
  logic [4:0] passed_patterns = 0;
  int passed_subruns = 0;
  int total_requests = 0;
  int total_responses = 0;
  int total_refills = 0;
  int total_beats = 0;
  int total_hits = 0;
  int total_misses = 0;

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

  // Read-only observations; expected data never calls a DUT function.
  wire [2:0] refill_index = dut.icache_wrapper_inst.refill_counter;
  wire [511:0] refill_buffer = dut.icache_wrapper_inst.refill_data_r;
  wire install = dut.icache_wrapper_inst.wr_en;
  wire lookup_hit = dut.icache_wrapper_inst.hit_o;
  wire lookup_miss = dut.icache_wrapper_inst.miss_o;
  wire line_valid =
    dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][0] |
    dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][1];

  function automatic string pattern_name(input int id);
    case (id)
      0: return "ADDRESS";
      1: return "ZERO";
      2: return "ONES";
      3: return "AA";
      4: return "55";
      default: return "INVALID";
    endcase
  endfunction

  function automatic logic [31:0] reference_word(
    input int id, input logic [31:0] address
  );
    case (id)
      0: return 32'hA500_0000 ^ (address >> 2);
      1: return 32'h0000_0000;
      2: return 32'hFFFF_FFFF;
      3: return 32'hAAAA_AAAA;
      4: return 32'h5555_5555;
      default: return 'x;
    endcase
  endfunction

  function automatic logic [63:0] reference_beat(
    input int id, input logic [31:0] base_address, input int index
  );
    return {reference_word(id, base_address + 32'(8 * index + 4)),
            reference_word(id, base_address + 32'(8 * index))};
  endfunction

  assign mem_ack_i = rst_ni && !memory_busy && !memory_served;

  // Immediate ACK, followed by eight continuous data beats. The model
  // services the actual DUT address; the monitor independently validates it.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_served <= 0;
      memory_base <= 0;
      memory_beat <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else if (mem_req_o && mem_ack_i) begin
      memory_busy <= 1;
      memory_served <= 1;
      memory_base <= mem_addr_o;
      memory_beat <= 0;
      mem_rvalid_i <= 1;
      mem_rdata_i <= reference_beat(pattern_id, mem_addr_o, 0);
    end else if (mem_rvalid_i && mem_rready_o) begin
      if (memory_beat == REFILL_BEATS - 1) begin
        memory_busy <= 0;
        mem_rvalid_i <= 0;
        mem_rdata_i <= 64'hDEAD_BEEF_CAFE_FFFF;
      end else begin
        memory_beat <= memory_beat + 1;
        mem_rdata_i <= reference_beat(pattern_id, memory_base, memory_beat + 1);
      end
    end
  end

  // Receiving-edge values precede DUT/model NBA updates.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      cycle_count = 0;
      request_count = 0;
      response_count = 0;
      memory_request_count = 0;
      beat_count = 0;
      hit_count = 0;
      miss_count = 0;
      install_count = 0;
      accepted_cycle = 0;
      response_latency = 0;
      cold_latency = 0;
      pending = 0;
      lookup_seen = 0;
      pending_addr = 0;
      expected_refill = 0;
      word_checked = 0;
      stalled_beat = 0;
      stalled_data = 0;
      if (instr_rvalid_o !== 1'b0 || mem_req_o !== 1'b0)
        $fatal(1, "FAIL IC-009: active/unknown control during reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL IC-009: watchdog pattern=%0d", pattern_id);
      if (pattern_id < 0 || pattern_id >= PATTERN_COUNT)
        $fatal(1, "FAIL IC-009: invalid pattern selector");
      if ($isunknown({instr_gnt_o, instr_rvalid_o, mem_req_o, mem_rready_o,
                      lookup_hit, lookup_miss, install}))
        $fatal(1, "FAIL IC-009: unknown DUT control");
      if (mem_we_o !== 1'b0)
        $fatal(1, "FAIL IC-009: ICache issued a write");
      if (stalled_beat &&
          (mem_rvalid_i !== 1'b1 || mem_rdata_i !== stalled_data))
        $fatal(1, "FAIL IC-009: memory driver changed an unaccepted beat");
      stalled_beat = mem_rvalid_i && !mem_rready_o;
      stalled_data = mem_rdata_i;

      if (pending && instr_gnt_o !== 1'b0)
        $fatal(1, "FAIL IC-009: grant while a request is pending");
      if (instr_req_i && instr_gnt_o) begin
        if (pending || request_count >= WORD_COUNT ||
            {instr_addr_i, 2'b00} !== LINE_BASE + 32'(4 * request_count))
          $fatal(1, "FAIL IC-009: extra/outstanding/wrong-address CPU acceptance");
        pending = 1;
        lookup_seen = 0;
        pending_addr = {instr_addr_i, 2'b00};
        accepted_cycle = cycle_count;
        request_count = request_count + 1;
      end
      if (lookup_hit || lookup_miss) begin
        if (!pending || lookup_seen || (lookup_hit && lookup_miss) ||
            (request_count == 1 && !lookup_miss) || (request_count > 1 && !lookup_hit))
          $fatal(1, "FAIL IC-009: wrong/duplicate hit-miss classification");
        lookup_seen = 1;
        if (lookup_hit) hit_count = hit_count + 1;
        else miss_count = miss_count + 1;
      end
      if (mem_req_o) begin
        if (!pending || request_count != 1 || memory_request_count != 0 ||
            mem_addr_o !== LINE_BASE || mem_ack_i !== 1'b1)
          $fatal(1, "FAIL IC-009: duplicate/warm/wrong-address or delayed memory request");
      end
      if (memory_request_count == 1 && beat_count < REFILL_BEATS && !mem_rvalid_i)
        $fatal(1, "FAIL IC-009: unexpected gap in continuous memory model");

      // Installation and responses must use beats completed before this edge.
      if (install) begin
        if (beat_count != REFILL_BEATS || install_count != 0)
          $fatal(1, "FAIL IC-009: early/duplicate line installation");
        install_count = install_count + 1;
      end
      if (instr_rvalid_o) begin
        if (!pending || !lookup_seen || response_count >= WORD_COUNT ||
            beat_count != REFILL_BEATS || install_count != 1 || line_valid !== 1'b1)
          $fatal(1, "FAIL IC-009: early/extra/unsolicited CPU response");
        if (pending_addr !== LINE_BASE + 32'(4 * response_count) ||
            instr_rdata_o !== reference_word(pattern_id, pending_addr) || instr_err_o !== 1'b0)
          $fatal(1, "FAIL IC-009: pattern=%0d word=%0d addr=%h data=%h expected=%h error=%b",
                 pattern_id, response_count, pending_addr, instr_rdata_o,
                 reference_word(pattern_id, pending_addr), instr_err_o);
        if (word_checked[response_count] || checked_words[pattern_id * WORD_COUNT + response_count])
          $fatal(1, "FAIL IC-009: duplicate pattern/word check");
        response_latency = cycle_count - accepted_cycle;
        if (response_count == 0) begin
          cold_latency = response_latency;
          if (cold_latency < 10 || cold_latency > 12)
            $fatal(1, "FAIL IC-009: continuous-memory miss latency=%0d", cold_latency);
        end else if (response_latency != 2)
          $fatal(1, "FAIL IC-009: warm latency=%0d expected=2", response_latency);
        word_checked[response_count] = 1;
        checked_words[pattern_id * WORD_COUNT + response_count] = 1;
        $display("CHECK: pattern=%0d name=%s word=%0d addr=%h data=%h latency=%0d cycles time=%t",
                 pattern_id, pattern_name(pattern_id), response_count, pending_addr,
                 instr_rdata_o, response_latency, $realtime);
        response_count = response_count + 1;
        pending = 0;
      end
      if (mem_req_o && mem_ack_i) begin
        memory_request_count = memory_request_count + 1;
        $display("ACK: pattern=%0d line=%h time=%t", pattern_id, mem_addr_o, $realtime);
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (!pending || memory_request_count != 1 || beat_count >= REFILL_BEATS)
          $fatal(1, "FAIL IC-009: unsolicited/extra refill beat");
        if (mem_rdata_i !== reference_beat(pattern_id, LINE_BASE, beat_count))
          $fatal(1, "FAIL IC-009: incorrect memory data/context at beat=%0d", beat_count);
        expected_refill[beat_count * 64 +: 64] = reference_beat(pattern_id, LINE_BASE, beat_count);
        $display("BEAT: pattern=%0d index=%0d data=%h time=%t",
                 pattern_id, beat_count, mem_rdata_i, $realtime);
        beat_count = beat_count + 1;
      end
    end
  end

  always @(negedge clk_i) begin
    if (rst_ni && memory_request_count == 1) begin
      if (refill_buffer !== expected_refill || $isunknown(refill_index) ||
          int'(refill_index) != ((beat_count < REFILL_BEATS) ? beat_count : 7))
        $fatal(1, "FAIL IC-009: settled refill buffer/index mismatch");
      if (beat_count < REFILL_BEATS &&
          (install !== 1'b0 || line_valid !== 1'b0 || instr_rvalid_o !== 1'b0))
        $fatal(1, "FAIL IC-009: partial cache line exposed");
      if (install_count == 1 && line_valid !== 1'b1)
        $fatal(1, "FAIL IC-009: installed cache line not valid");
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

  task automatic run_pattern(input int id);
    @(negedge clk_i);
    rst_ni = 0;
    instr_req_i = 0;
    instr_addr_i = 0;
    pattern_id = id;
    if (passed_patterns[id]) $fatal(1, "FAIL IC-009: repeated pattern subrun");
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    for (int word_index = 0; word_index < WORD_COUNT; word_index++)
      fetch(LINE_BASE + 32'(4 * word_index));
    repeat (4) @(negedge clk_i);
    if (request_count != 16 || response_count != 16 || memory_request_count != 1 ||
        beat_count != 8 || hit_count != 15 || miss_count != 1 || install_count != 1 ||
        word_checked !== 16'hFFFF || pending || memory_busy || !memory_served ||
        mem_rvalid_i || stalled_beat)
      $fatal(1, "FAIL IC-009 totals: pattern=%0d req=%0d rsp=%0d refill=%0d beats=%0d words=%h",
             id, request_count, response_count, memory_request_count, beat_count, word_checked);
    total_requests = total_requests + request_count;
    total_responses = total_responses + response_count;
    total_refills = total_refills + memory_request_count;
    total_beats = total_beats + beat_count;
    total_hits = total_hits + hit_count;
    total_misses = total_misses + miss_count;
    passed_patterns[id] = 1;
    passed_subruns = passed_subruns + 1;
    $display("SUBRUN PASS: IC-009 pattern=%0d name=%s req=16 rsp=16 refill=1 beats=8 hit=15 miss=1 words=ffff cold_latency=%0d",
             id, pattern_name(id), cold_latency);
  endtask

  initial begin
    $timeformat(-9, 2, " ns", 12);
    for (int id = 0; id < PATTERN_COUNT; id++) run_pattern(id);
    if (passed_subruns != 5 || passed_patterns !== 5'b11111 ||
        checked_words !== {80{1'b1}} || total_requests != 80 || total_responses != 80 ||
        total_refills != 5 || total_beats != 40 || total_hits != 75 || total_misses != 5)
      $fatal(1, "FAIL IC-009: incomplete patterns/words/aggregate counts");
    $display("PASS: IC-009 all_refill_beats_data patterns=5 checked_words=80 req=80 rsp=80 refill=5 beats=40 hit=75 miss=5");
    $finish;
  end
endmodule
