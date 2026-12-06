// IC-008: delay the final refill beat; never expose a partial cache line.
// Reference: C:/KLTN/main/specs.md, sections 1.5 and 2.3-2.6.
module tb_icache_last_beat_gap;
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
  logic mem_req_o, mem_we_o, mem_ack_i;
  logic [31:0] mem_addr_o;
  logic mem_rvalid_i = 0;
  logic [63:0] mem_rdata_i = 0;
  logic mem_rready_o, flush_ack_o;

  int last_gap = 1;
  int memory_beat = 0;
  int gap_remaining = 0;
  logic memory_busy = 0;
  logic memory_served = 0;
  logic [31:0] memory_base = 0;

  int cycle_count = 0;
  int request_count = 0;
  int response_count = 0;
  int memory_request_count = 0;
  int beat_count = 0;
  int gap_count = 0;
  int install_count = 0;
  int hit_count = 0;
  int miss_count = 0;
  int accepted_cycle = 0;
  int response_latency = 0;
  int cold_latency = 0;
  int final_beat_cycle = 0;
  int install_cycle = 0;
  logic pending = 0;
  logic [31:0] pending_addr = 0;
  logic [511:0] expected_refill = 0;
  logic stalled_beat = 0;
  logic [63:0] stalled_data = 0;

  // These totals are deliberately NOT cleared by each subrun reset.
  int passed_subruns = 0;
  int total_requests = 0;
  int total_responses = 0;
  int total_refills = 0;
  int total_beats = 0;
  int total_gaps = 0;
  int total_installs = 0;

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

  // Read-only aliases; the testbench never writes internal DUT state.
  wire [2:0] refill_index = dut.icache_wrapper_inst.refill_counter;
  wire [511:0] refill_buffer = dut.icache_wrapper_inst.refill_data_r;
  wire install = dut.icache_wrapper_inst.wr_en;
  wire lookup_hit = dut.icache_wrapper_inst.hit_o;
  wire lookup_miss = dut.icache_wrapper_inst.miss_o;
  wire line_valid =
    dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][0] |
    dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][1];

  function automatic logic [31:0] fetch_address(input int index);
    case (index)
      0: return 32'h0000_013C; // Cold word 15, requires the final beat.
      1: return 32'h0000_0138; // Warm word 14, low half of final beat.
      2: return 32'h0000_013C; // Warm word 15, high half of final beat.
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

  assign mem_ack_i = rst_ni && !memory_busy && !memory_served;

  // Resettable model for all three epochs. Beat 0 follows ACK; beats 0..6
  // are continuous. Only beat 7 is delayed by the selected number of edges.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_served <= 0;
      memory_base <= 0;
      memory_beat <= 0;
      gap_remaining <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else if (mem_req_o && mem_ack_i) begin
      memory_busy <= 1;
      memory_served <= 1;
      memory_base <= mem_addr_o;
      memory_beat <= 0;
      gap_remaining <= 0;
      mem_rvalid_i <= 1;
      mem_rdata_i <= reference_beat(mem_addr_o, 0);
    end else if (memory_busy) begin
      if (gap_remaining > 0) begin
        gap_remaining <= gap_remaining - 1;
        if (gap_remaining == 1) begin
          mem_rvalid_i <= 1;
          mem_rdata_i <= reference_beat(memory_base, 7);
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
          if (memory_beat == 6) begin
            gap_remaining <= last_gap;
            mem_rvalid_i <= 0;
            mem_rdata_i <= 64'hDEAD_BEEF_CAFE_0000 ^ 64'(last_gap);
          end else begin
            mem_rdata_i <= reference_beat(memory_base, memory_beat + 1);
          end
        end
      end
    end
  end

  // Receiving-edge monitor uses values before nonblocking register updates.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      cycle_count = 0;
      request_count = 0;
      response_count = 0;
      memory_request_count = 0;
      beat_count = 0;
      gap_count = 0;
      install_count = 0;
      hit_count = 0;
      miss_count = 0;
      accepted_cycle = 0;
      response_latency = 0;
      cold_latency = 0;
      final_beat_cycle = 0;
      install_cycle = 0;
      pending = 0;
      pending_addr = 0;
      expected_refill = 0;
      stalled_beat = 0;
      stalled_data = 0;
      if (instr_rvalid_o !== 1'b0 || mem_req_o !== 1'b0)
        $fatal(1, "FAIL IC-008: active/unknown control during reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL IC-008: watchdog last_gap=%0d", last_gap);
      if ($isunknown({instr_gnt_o, instr_rvalid_o, mem_req_o, mem_rready_o,
                      install, lookup_hit, lookup_miss}))
        $fatal(1, "FAIL IC-008: unknown DUT control");
      if (mem_we_o !== 1'b0)
        $fatal(1, "FAIL IC-008: ICache issued a write");
      if (stalled_beat &&
          (mem_rvalid_i !== 1'b1 || mem_rdata_i !== stalled_data))
        $fatal(1, "FAIL IC-008: memory driver changed an unaccepted beat");
      stalled_beat = mem_rvalid_i && !mem_rready_o;
      stalled_data = mem_rdata_i;

      if (instr_req_i && instr_gnt_o) begin
        if (pending || request_count >= 3 ||
            {instr_addr_i, 2'b00} !== fetch_address(request_count))
          $fatal(1, "FAIL IC-008: extra/outstanding/wrong-address acceptance");
        pending = 1;
        pending_addr = {instr_addr_i, 2'b00};
        accepted_cycle = cycle_count;
        request_count = request_count + 1;
      end
      if (lookup_hit || lookup_miss) begin
        if (!pending || (lookup_hit && lookup_miss) ||
            (request_count == 1 && !lookup_miss) ||
            (request_count > 1 && !lookup_hit))
          $fatal(1, "FAIL IC-008: incorrect hit/miss sequence");
        if (lookup_hit) hit_count = hit_count + 1;
        else miss_count = miss_count + 1;
      end
      if (mem_req_o) begin
        if (!pending || request_count != 1 || memory_request_count != 0 ||
            mem_addr_o !== LINE_BASE)
          $fatal(1, "FAIL IC-008: duplicate/warm/wrong-address memory request");
        if (mem_ack_i !== 1'b1)
          $fatal(1, "FAIL IC-008: memory model did not ACK immediately");
      end

      // Exclude ACK itself from response-gap counting.
      if (memory_request_count == 1 && beat_count < REFILL_BEATS && !mem_rvalid_i) begin
        if (beat_count != 7 || !pending || line_valid !== 1'b0 ||
            install !== 1'b0 || instr_rvalid_o !== 1'b0)
          $fatal(1, "FAIL IC-008: wrong gap position or partial line visible");
        gap_count = gap_count + 1;
        if (gap_count > last_gap)
          $fatal(1, "FAIL IC-008: excessive last-beat gap");
        $display("LAST_GAP: delay=%0d edge=%0d accepted=7 install=%b valid=%b rsp=%b time=%t",
                 last_gap, gap_count, install, line_valid, instr_rvalid_o, $realtime);
      end

      // These checks precede new-beat accounting; a final beat cannot hide
      // installation/response incorrectly asserted on its receiving edge.
      if (install) begin
        if (beat_count != REFILL_BEATS || install_count != 0 ||
            final_beat_cycle == 0 || cycle_count <= final_beat_cycle)
          $fatal(1, "FAIL IC-008: early/duplicate line installation");
        install_count = install_count + 1;
        install_cycle = cycle_count;
        $display("INSTALL: delay=%0d cycle=%0d final_beat_cycle=%0d time=%t",
                 last_gap, cycle_count, final_beat_cycle, $realtime);
      end
      if (instr_rvalid_o) begin
        if (!pending || response_count >= 3 || beat_count != REFILL_BEATS ||
            install_count != 1 || line_valid !== 1'b1 ||
            cycle_count <= install_cycle)
          $fatal(1, "FAIL IC-008: early/extra/unsolicited CPU response");
        if (pending_addr !== fetch_address(response_count) ||
            instr_rdata_o !== reference_word(pending_addr) || instr_err_o !== 1'b0)
          $fatal(1, "FAIL IC-008: addr=%h data=%h expected=%h error=%b",
                 pending_addr, instr_rdata_o, reference_word(pending_addr), instr_err_o);
        response_latency = cycle_count - accepted_cycle;
        if (response_count == 0) cold_latency = response_latency;
        else if (response_latency != 2)
          $fatal(1, "FAIL IC-008: warm latency=%0d expected=2", response_latency);
        $display("CHECK: delay=%0d addr=%h data=%h latency=%0d cycles time=%t",
                 last_gap, pending_addr, instr_rdata_o, response_latency, $realtime);
        response_count = response_count + 1;
        pending = 0;
      end
      if (mem_req_o && mem_ack_i) begin
        memory_request_count = memory_request_count + 1;
        $display("ACK: delay=%0d addr=%h time=%t", last_gap, mem_addr_o, $realtime);
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (!pending || memory_request_count != 1 || beat_count >= REFILL_BEATS)
          $fatal(1, "FAIL IC-008: unsolicited/extra refill beat");
        if (mem_rdata_i !== reference_beat(LINE_BASE, beat_count))
          $fatal(1, "FAIL IC-008: beat=%0d data=%h expected=%h",
                 beat_count, mem_rdata_i, reference_beat(LINE_BASE, beat_count));
        if (beat_count == 7) begin
          if (gap_count != last_gap)
            $fatal(1, "FAIL IC-008: final gap=%0d expected=%0d", gap_count, last_gap);
          final_beat_cycle = cycle_count;
        end
        expected_refill[beat_count * 64 +: 64] = reference_beat(LINE_BASE, beat_count);
        $display("BEAT: delay=%0d index=%0d data=%h time=%t",
                 last_gap, beat_count, mem_rdata_i, $realtime);
        beat_count = beat_count + 1;
      end
    end
  end

  // Observe registers after the preceding rising-edge NBA has settled.
  // Comparing all 512 bits exposes invalid captures during the final gap.
  always @(negedge clk_i) begin
    if (rst_ni && memory_request_count == 1) begin
      if (refill_buffer !== expected_refill || $isunknown(refill_index) ||
          int'(refill_index) != ((beat_count < REFILL_BEATS) ? beat_count : 7))
        $fatal(1, "FAIL IC-008: buffer/index mismatch after accepted=%0d", beat_count);
      if (beat_count < REFILL_BEATS &&
          (install !== 1'b0 || line_valid !== 1'b0 || instr_rvalid_o !== 1'b0))
        $fatal(1, "FAIL IC-008: partial line installed/responded after register update");
      if (install_count == 1 && line_valid !== 1'b1)
        $fatal(1, "FAIL IC-008: installed line is not valid");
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

  task automatic run_subtest(input int gap_edges);
    @(negedge clk_i);
    rst_ni = 0;
    instr_req_i = 0;
    instr_addr_i = 0;
    last_gap = gap_edges;
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    fetch(fetch_address(0));
    fetch(fetch_address(1));
    fetch(fetch_address(2));
    repeat (4) @(negedge clk_i);
    if (request_count != 3 || response_count != 3 || memory_request_count != 1 ||
        beat_count != 8 || gap_count != gap_edges || install_count != 1 ||
        hit_count != 2 || miss_count != 1 || final_beat_cycle == 0 ||
        install_cycle <= final_beat_cycle || pending || memory_busy ||
        !memory_served || gap_remaining != 0 || mem_rvalid_i || stalled_beat)
      $fatal(1, "FAIL IC-008 totals: delay=%0d req=%0d rsp=%0d refill=%0d beats=%0d gaps=%0d",
             last_gap, request_count, response_count, memory_request_count, beat_count, gap_count);
    total_requests = total_requests + request_count;
    total_responses = total_responses + response_count;
    total_refills = total_refills + memory_request_count;
    total_beats = total_beats + beat_count;
    total_gaps = total_gaps + gap_count;
    total_installs = total_installs + install_count;
    passed_subruns = passed_subruns + 1;
    $display("SUBRUN PASS: IC-008 last_gap=%0d req=3 rsp=3 refill=1 beats=8 installs=1 hit=2 miss=1 cold_latency=%0d",
             last_gap, cold_latency);
  endtask

  initial begin
    $timeformat(-9, 2, " ns", 12);
    run_subtest(1);
    run_subtest(4);
    run_subtest(8);
    if (passed_subruns != 3 || total_requests != 9 || total_responses != 9 ||
        total_refills != 3 || total_beats != 24 || total_gaps != 13 || total_installs != 3)
      $fatal(1, "FAIL IC-008: incomplete subruns/aggregate counts");
    $display("PASS: IC-008 last_beat_gap subruns=3 delays=1,4,8 req=9 rsp=9 refill=3 beats=24 gaps=13 installs=3");
    $finish;
  end
endmodule
