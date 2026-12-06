// IC-010: both PLRU victim directions at set 4 (formerly IC-015).
// Reference: C:/KLTN/main/specs.md, sections 1.5, 2.1, 2.2 and 2.6.
module tb_icache_plru_both_victims;
  timeunit 1ns;
  timeprecision 1ps;
  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int WATCHDOG_CYCLES = 256;
  localparam logic [31:0] ADDR_A = 32'h0000_0100;
  localparam logic [31:0] ADDR_B = 32'h0000_1100;
  localparam logic [31:0] ADDR_C = 32'h0000_2100;

  logic clk_i = 0, rst_ni = 0;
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
  int memory_beat = 0;
  int run_id = 0;

  // Independent two-entry reference: timestamps determine LRU, not DUT bits.
  logic ref_valid [0:1];
  logic [31:0] ref_base [0:1];
  logic [511:0] ref_data [0:1];
  int last_access [0:1];
  int selected_way = 0;
  logic expected_hit = 0;
  logic expected_full = 0;
  logic pending = 0, lookup_seen = 0, refill_sent = 0;
  logic [31:0] pending_addr = 0;
  int cycle_count = 0, accepted_cycle = 0, response_latency = 0;
  int request_count = 0, response_count = 0, memory_request_count = 0;
  int beat_count = 0, transaction_beats = 0;
  int hit_count = 0, miss_count = 0, install_count = 0;
  int invalid_allocations = 0, full_replacements = 0;
  logic [511:0] expected_refill = 0;
  logic beat_stalled = 0;
  logic [63:0] held_beat = 0;

  // Aggregate counters/coverage are not reset between the two runs.
  int passed_subruns = 0;
  int total_requests = 0, total_responses = 0, total_refills = 0;
  int total_beats = 0, total_hits = 0, total_misses = 0;
  logic [1:0] victim_directions = 0;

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
  wire victim_way = dut.icache_wrapper_inst.victim_way_r;
  wire plru_bit = dut.icache_wrapper_inst.tag_array_inst.plru_sram[4];
  wire valid_way0 = dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][0];
  wire valid_way1 = dut.icache_wrapper_inst.tag_array_inst.valid_sram[4][1];
  wire [19:0] tag_way0 = dut.icache_wrapper_inst.tag_array_inst.tag_sram[4][0];
  wire [19:0] tag_way1 = dut.icache_wrapper_inst.tag_array_inst.tag_sram[4][1];
  wire [511:0] data_way0 = dut.icache_wrapper_inst.data_array_inst.sram[4][0];
  wire [511:0] data_way1 = dut.icache_wrapper_inst.data_array_inst.sram[4][1];
  wire [511:0] refill_buffer = dut.icache_wrapper_inst.refill_data_r;

  function automatic logic [31:0] sequence_address(input int id, input int index);
    case (index)
      0: return ADDR_A;
      1: return ADDR_B;
      2: return (id == 0) ? ADDR_A : ADDR_B;
      3: return ADDR_C;
      4: return (id == 0) ? ADDR_A : ADDR_B;
      5: return ADDR_C;
      6: return (id == 0) ? ADDR_B : ADDR_A;
      default: return 32'hFFFF_FFFC;
    endcase
  endfunction
  function automatic logic [31:0] reference_word(input logic [31:0] address);
    return 32'hA500_0000 ^ (address >> 2);
  endfunction
  function automatic logic [63:0] reference_beat(input logic [31:0] base, input int k);
    return {reference_word(base + 32'(8*k+4)), reference_word(base + 32'(8*k))};
  endfunction
  function automatic logic [511:0] reference_line(input logic [31:0] base);
    logic [511:0] line_data;
    for (int k = 0; k < 16; k++) line_data[32*k +: 32] = reference_word(base + 32'(4*k));
    return line_data;
  endfunction

  assign mem_ack_i = rst_ni && !memory_busy;
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_base <= 0;
      memory_beat <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else if (mem_req_o && mem_ack_i) begin
      memory_busy <= 1;
      memory_base <= mem_addr_o;
      memory_beat <= 0;
      mem_rvalid_i <= 1;
      mem_rdata_i <= reference_beat(mem_addr_o, 0);
    end else if (mem_rvalid_i && mem_rready_o) begin
      if (memory_beat == 7) begin
        memory_busy <= 0;
        mem_rvalid_i <= 0;
        mem_rdata_i <= 64'hDEAD_BEEF_CAFE_FFFF;
      end else begin
        memory_beat <= memory_beat + 1;
        mem_rdata_i <= reference_beat(memory_base, memory_beat + 1);
      end
    end
  end

  // A single monitor owns the reference and counters; sample before NBA.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      for (int w = 0; w < 2; w++) begin
        ref_valid[w] = 0; ref_base[w] = 0; ref_data[w] = 0; last_access[w] = 0;
      end
      selected_way = 0; expected_hit = 0; expected_full = 0;
      pending = 0; lookup_seen = 0; refill_sent = 0; pending_addr = 0;
      cycle_count = 0; accepted_cycle = 0; response_latency = 0;
      request_count = 0; response_count = 0; memory_request_count = 0;
      beat_count = 0; transaction_beats = 0;
      hit_count = 0; miss_count = 0; install_count = 0;
      invalid_allocations = 0; full_replacements = 0;
      expected_refill = 0; beat_stalled = 0; held_beat = 0;
      if (instr_rvalid_o !== 1'b0 || mem_req_o !== 1'b0)
        $fatal(1, "FAIL IC-010: active/unknown control in reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL IC-010: watchdog run=%0d", run_id);
      if ($isunknown({instr_gnt_o,instr_rvalid_o,mem_req_o,mem_rready_o,lookup_hit,lookup_miss,install}))
        $fatal(1, "FAIL IC-010: unknown DUT control");
      if (mem_we_o !== 1'b0) $fatal(1, "FAIL IC-010: memory write");
      if (beat_stalled && (mem_rvalid_i !== 1'b1 || mem_rdata_i !== held_beat))
        $fatal(1, "FAIL IC-010: model changed stalled beat");
      beat_stalled = mem_rvalid_i && !mem_rready_o;
      held_beat = mem_rdata_i;
      if (pending && instr_gnt_o !== 1'b0)
        $fatal(1, "FAIL IC-010: grant while pending");

      if (instr_req_i && instr_gnt_o) begin
        if (pending || request_count >= 7 ||
            {instr_addr_i,2'b00} !== sequence_address(run_id,request_count))
          $fatal(1, "FAIL IC-010: wrong/extra CPU acceptance");
        pending_addr = {instr_addr_i,2'b00};
        expected_hit = 0;
        selected_way = -1;
        for (int w = 0; w < 2; w++)
          if (ref_valid[w] && ref_base[w] == pending_addr) begin
            expected_hit = 1;
            selected_way = w;
          end
        expected_full = ref_valid[0] && ref_valid[1];
        if (!expected_hit) begin
          if (!ref_valid[0]) selected_way = 0;
          else if (!ref_valid[1]) selected_way = 1;
          else selected_way = (last_access[0] < last_access[1]) ? 0 : 1;
        end
        // Fixed sequence independently requires misses at positions 0,1,3,6.
        if (expected_hit !== !(request_count == 0 || request_count == 1 ||
                              request_count == 3 || request_count == 6))
          $fatal(1, "FAIL IC-010: reference sequence inconsistent");
        pending = 1; lookup_seen = 0; refill_sent = 0;
        transaction_beats = 0; accepted_cycle = cycle_count;
        request_count = request_count + 1;
        $display("GRANT: run=%0d step=%0d addr=%h expected_hit=%b expected_way=%0d full=%b time=%t",
                 run_id,request_count,pending_addr,expected_hit,selected_way,expected_full,$realtime);
      end
      if (lookup_hit || lookup_miss) begin
        if (!pending || lookup_seen || lookup_hit !== expected_hit || lookup_miss !== !expected_hit)
          $fatal(1, "FAIL IC-010: incorrect/duplicate lookup");
        lookup_seen = 1;
        if (lookup_hit) hit_count = hit_count + 1;
        else miss_count = miss_count + 1;
      end
      if (mem_req_o) begin
        if (!pending || !lookup_seen || expected_hit || refill_sent ||
            mem_addr_o !== {pending_addr[31:6],6'b0} ||
            victim_way !== (selected_way == 1) || mem_ack_i !== 1'b1)
          $fatal(1, "FAIL IC-010: wrong victim/context or duplicate/warm refill");
      end
      if (mem_req_o && mem_ack_i) begin
        memory_request_count = memory_request_count + 1;
        refill_sent = 1; expected_refill = 0;
        if (expected_full) full_replacements = full_replacements + 1;
        else invalid_allocations = invalid_allocations + 1;
        if (request_count == 4) begin
          if (!expected_full || selected_way != 1-run_id)
            $fatal(1, "FAIL IC-010: wrong C victim direction");
          victim_directions[selected_way] = 1;
        end
        $display("VICTIM: run=%0d addr=%h selected=%b expected=%0d full=%b time=%t",
                 run_id,pending_addr,victim_way,selected_way,expected_full,$realtime);
      end
      if (install) begin
        if (!pending || expected_hit || !refill_sent || transaction_beats != 8 ||
            install_count != memory_request_count-1 || victim_way !== (selected_way == 1))
          $fatal(1, "FAIL IC-010: early/duplicate/wrong-way install");
        ref_valid[selected_way] = 1;
        ref_base[selected_way] = pending_addr;
        ref_data[selected_way] = reference_line(pending_addr);
        install_count = install_count + 1;
      end
      if (instr_rvalid_o) begin
        if (!pending || !lookup_seen || response_count >= 7 ||
            pending_addr !== sequence_address(run_id,response_count))
          $fatal(1, "FAIL IC-010: unsolicited/duplicate/out-of-order response");
        if (instr_err_o !== 1'b0 || instr_rdata_o !== reference_word(pending_addr))
          $fatal(1, "FAIL IC-010: addr=%h data=%h expected=%h",
                 pending_addr,instr_rdata_o,reference_word(pending_addr));
        if ((!expected_hit && (!refill_sent || transaction_beats != 8 ||
                              install_count != memory_request_count)) ||
            (expected_hit && refill_sent))
          $fatal(1, "FAIL IC-010: wrong refill/response accounting");
        response_latency = cycle_count - accepted_cycle;
        if (expected_hit && response_latency != 2)
          $fatal(1, "FAIL IC-010: hit latency=%0d expected=2",response_latency);
        if (!expected_hit && (response_latency < 10 || response_latency > 12))
          $fatal(1, "FAIL IC-010: continuous-memory miss latency=%0d",response_latency);
        // Commit access recency only after completing the transaction.
        last_access[selected_way] = request_count;
        $display("CHECK: run=%0d step=%0d addr=%h data=%h hit=%b way=%0d latency=%0d cycles time=%t",
                 run_id,response_count+1,pending_addr,instr_rdata_o,
                 expected_hit,selected_way,response_latency,$realtime);
        response_count = response_count + 1;
        pending = 0;
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (!pending || expected_hit || !refill_sent || transaction_beats >= 8)
          $fatal(1, "FAIL IC-010: unsolicited/extra beat");
        if (mem_rdata_i !== reference_beat(pending_addr,transaction_beats))
          $fatal(1, "FAIL IC-010: wrong beat data/context");
        expected_refill[64*transaction_beats +: 64] = reference_beat(pending_addr,transaction_beats);
        transaction_beats = transaction_beats + 1;
        beat_count = beat_count + 1;
      end
      if (request_count-response_count < 0 || request_count-response_count > 1)
        $fatal(1, "FAIL IC-010: outstanding mismatch");
    end
  end

  // Settled array checks catch accidental corruption of the non-victim way.
  // PLRU is checked after response, allowing replacement/tag pipeline stages.
  always @(negedge clk_i) begin
    if (rst_ni) begin
      if (valid_way0 !== ref_valid[0] || valid_way1 !== ref_valid[1])
        $fatal(1, "FAIL IC-010: tag valid allocation mismatch");
      if (ref_valid[0] && (tag_way0 !== ref_base[0][31:12] || data_way0 !== ref_data[0]))
        $fatal(1, "FAIL IC-010: way0 tag/data corrupted");
      if (ref_valid[1] && (tag_way1 !== ref_base[1][31:12] || data_way1 !== ref_data[1]))
        $fatal(1, "FAIL IC-010: way1 tag/data corrupted");
      if (pending && refill_sent && refill_buffer !== expected_refill)
        $fatal(1, "FAIL IC-010: refill buffer mismatch");
      if (!pending && response_count > 0 &&
          plru_bit !== (last_access[0] > last_access[1]))
        $fatal(1, "FAIL IC-010: settled PLRU=%b expected=%b",
               plru_bit,(last_access[0] > last_access[1]));
    end
  end

  task automatic fetch(input logic [31:0] address);
    int response_target;
    response_target = response_count + 1;
    @(negedge clk_i);
    instr_req_i = 1; instr_addr_i = address[31:2];
    do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i = 0; instr_addr_i = 0;
    while (response_count < response_target) @(negedge clk_i);
  endtask
  task automatic run_subtest(input int id);
    @(negedge clk_i);
    rst_ni = 0; instr_req_i = 0; instr_addr_i = 0; run_id = id;
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    for (int n = 0; n < 7; n++) fetch(sequence_address(id,n));
    repeat (4) @(negedge clk_i);
    if (request_count != 7 || response_count != 7 || memory_request_count != 4 ||
        beat_count != 32 || hit_count != 3 || miss_count != 4 || install_count != 4 ||
        invalid_allocations != 2 || full_replacements != 2 || pending ||
        memory_busy || mem_rvalid_i || beat_stalled)
      $fatal(1, "FAIL IC-010 totals: run=%0d req=%0d rsp=%0d refill=%0d beats=%0d hit=%0d miss=%0d",
             id,request_count,response_count,memory_request_count,beat_count,hit_count,miss_count);
    total_requests += request_count; total_responses += response_count;
    total_refills += memory_request_count; total_beats += beat_count;
    total_hits += hit_count; total_misses += miss_count;
    passed_subruns = passed_subruns + 1;
    $display("SUBRUN PASS: IC-010 run=%0d C_victim=%0d req=7 rsp=7 refill=4 beats=32 hit=3 miss=4",
             id,1-id);
  endtask
  initial begin
    $timeformat(-9,2," ns",12);
    run_subtest(0);
    run_subtest(1);
    if (passed_subruns != 2 || victim_directions !== 2'b11 ||
        total_requests != 14 || total_responses != 14 || total_refills != 8 ||
        total_beats != 64 || total_hits != 6 || total_misses != 8)
      $fatal(1, "FAIL IC-010: incomplete subruns/victim coverage/aggregate counts");
    $display("PASS: IC-010 plru_both_victims subruns=2 victims=0,1 req=14 rsp=14 refill=8 beats=64 hit=6 miss=8");
    $finish;
  end
endmodule
