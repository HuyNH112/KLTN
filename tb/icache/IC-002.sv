// IC-002: memory request must persist through 1, 3 and 8 ACK wait edges.
// Requirements: C:/KLTN/main/specs.md, sections 1.5, 2.3 and 2.6.
// Filename follows the testcase ID; the legal SV module name is below.
module tb_icache_memory_ack_delay;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int REFILL_BEATS = 8;
  localparam int WATCHDOG_CYCLES = 256;
  localparam logic [31:0] FETCH_ADDR = 32'h0000_0100;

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

  int ack_delay = 1;
  int model_wait_count = 0;
  int memory_beat = 0;
  logic memory_busy = 0;
  logic memory_served = 0;

  int cycle_count = 0;
  int request_count = 0;
  int response_count = 0;
  int memory_request_count = 0;
  int beat_count = 0;
  int observed_wait_count = 0;
  int accepted_cycle = 0;
  int response_latency = 0;
  int passed_subruns = 0;
  int total_requests = 0;
  int total_responses = 0;
  int total_refills = 0;
  int total_beats = 0;
  logic pending = 0;
  logic wait_active = 0;
  logic [31:0] pending_addr = 0;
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

  function automatic logic [31:0] memory_word(input int word_index);
    return 32'h0010_0013 + (32'(word_index) << 20);
  endfunction

  function automatic logic [63:0] memory_data(input int beat_index);
    return {memory_word(2 * beat_index + 1), memory_word(2 * beat_index)};
  endfunction

  // ack_delay counts actual rising edges with mem_req && !mem_ack.
  // The counter changes after a sampled edge, so the next edge can ACK.
  assign mem_ack_i = rst_ni && mem_req_o && !memory_busy &&
                     !memory_served && (model_wait_count >= ack_delay);

  always @(posedge clk_i) begin
    if (!rst_ni) begin
      model_wait_count <= 0;
      memory_beat <= 0;
      memory_busy <= 0;
      memory_served <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else begin
      if (mem_req_o && !mem_ack_i && !memory_served)
        model_wait_count <= model_wait_count + 1;
      if (mem_req_o && mem_ack_i) begin
        memory_busy <= 1;
        memory_served <= 1;
        memory_beat <= 0;
        // Beat 0 is accepted no earlier than the edge after request ACK.
        mem_rvalid_i <= 1;
        mem_rdata_i <= memory_data(0);
      end else if (mem_rvalid_i && mem_rready_o) begin
        if (memory_beat == REFILL_BEATS - 1) begin
          memory_busy <= 0;
          mem_rvalid_i <= 0;
        end else begin
          memory_beat <= memory_beat + 1;
          mem_rdata_i <= memory_data(memory_beat + 1);
        end
      end
    end
  end

  // Monitor uses receiving-edge values before sequential NBA updates.
  // All TB stimulus/reset changes outside these edges.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      cycle_count = 0;
      request_count = 0;
      response_count = 0;
      memory_request_count = 0;
      beat_count = 0;
      observed_wait_count = 0;
      accepted_cycle = 0;
      response_latency = 0;
      pending = 0;
      wait_active = 0;
      pending_addr = 0;
      saved_mem_addr = 0;
      if (instr_rvalid_o !== 1'b0 || mem_req_o !== 1'b0)
        $fatal(1, "FAIL IC-002: request/response active or unknown in reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL IC-002: watchdog delay=%0d", ack_delay);
      if ($isunknown({instr_gnt_o, instr_rvalid_o, mem_req_o, mem_rready_o}))
        $fatal(1, "FAIL IC-002: unknown control delay=%0d", ack_delay);
      if (mem_we_o !== 1'b0)
        $fatal(1, "FAIL IC-002: ICache issued a write");

      if (instr_req_i && instr_gnt_o) begin
        if (pending || request_count != 0)
          $fatal(1, "FAIL IC-002: unexpected extra CPU acceptance");
        request_count = request_count + 1;
        pending = 1;
        pending_addr = {instr_addr_i, 2'b00};
        accepted_cycle = cycle_count;
      end

      // This runs even if DUT drops mem_req prematurely: do not hide a drop
      // by putting the persistence check only inside if (mem_req_o).
      if (wait_active) begin
        if (mem_req_o !== 1'b1 || mem_addr_o !== saved_mem_addr)
          $fatal(1, "FAIL IC-002: request/address changed before ACK delay=%0d", ack_delay);
      end
      if (mem_req_o) begin
        if (!pending || request_count != 1 || memory_request_count != 0)
          $fatal(1, "FAIL IC-002: unexpected/duplicate memory request");
        if (mem_addr_o !== {pending_addr[31:6], 6'b0})
          $fatal(1, "FAIL IC-002: wrong line address %h", mem_addr_o);
        if (!wait_active) saved_mem_addr = mem_addr_o;
        if (!mem_ack_i) begin
          observed_wait_count = observed_wait_count + 1;
          $display("WAIT: delay=%0d edge=%0d req=%b addr=%h ack=%b time=%t",
                   ack_delay, observed_wait_count, mem_req_o, mem_addr_o, mem_ack_i, $realtime);
        end else begin
          if (observed_wait_count != ack_delay)
            $fatal(1, "FAIL IC-002: expected %0d wait edges, saw %0d",
                   ack_delay, observed_wait_count);
          memory_request_count = memory_request_count + 1;
          $display("ACK: delay=%0d observed_wait=%0d addr=%h time=%t",
                   ack_delay, observed_wait_count, mem_addr_o, $realtime);
        end
      end
      wait_active = mem_req_o && !mem_ack_i;

      if (mem_rvalid_i && mem_rready_o) begin
        if (memory_request_count != 1 || beat_count >= REFILL_BEATS)
          $fatal(1, "FAIL IC-002: unsolicited/extra refill beat");
        if (mem_rdata_i !== memory_data(beat_count))
          $fatal(1, "FAIL IC-002: memory model data mismatch beat=%0d", beat_count);
        beat_count = beat_count + 1;
      end
      if (instr_rvalid_o) begin
        if (!pending || response_count != 0 || beat_count != REFILL_BEATS)
          $fatal(1, "FAIL IC-002: early/extra/unsolicited CPU response");
        if (instr_err_o !== 1'b0 ||
            instr_rdata_o !== memory_word(int'(pending_addr[5:2])))
          $fatal(1, "FAIL IC-002: data=%h expected=%h error=%b",
                 instr_rdata_o, memory_word(int'(pending_addr[5:2])), instr_err_o);
        response_latency = cycle_count - accepted_cycle;
        response_count = response_count + 1;
        pending = 0;
        // Intentionally report latency without the continuous-memory <=12 bound.
        $display("RESPONSE: delay=%0d data=%h latency=%0d cycles time=%t",
                 ack_delay, instr_rdata_o, response_latency, $realtime);
      end
    end
  end

  task automatic run_subtest(input int delay_edges);
    @(negedge clk_i);
    rst_ni = 0;
    instr_req_i = 0;
    instr_addr_i = 0;
    ack_delay = delay_edges;
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    @(negedge clk_i);
    instr_addr_i = FETCH_ADDR[31:2];
    instr_req_i = 1;
    do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i = 0;
    instr_addr_i = 0; // Payload may change after grant.
    while (response_count != 1) @(negedge clk_i);
    repeat (4) @(negedge clk_i);
    if (request_count != 1 || response_count != 1 ||
        memory_request_count != 1 || beat_count != REFILL_BEATS ||
        observed_wait_count != delay_edges || pending || wait_active ||
        memory_busy || mem_rvalid_i)
      $fatal(1, "FAIL IC-002 totals: delay=%0d req=%0d rsp=%0d refill=%0d beats=%0d waits=%0d",
             delay_edges, request_count, response_count, memory_request_count,
             beat_count, observed_wait_count);
    total_requests = total_requests + request_count;
    total_responses = total_responses + response_count;
    total_refills = total_refills + memory_request_count;
    total_beats = total_beats + beat_count;
    passed_subruns = passed_subruns + 1;
    $display("SUBRUN PASS: IC-002 ack_delay=%0d waits=%0d req=1 rsp=1 refill=1 beats=8 latency=%0d",
             delay_edges, observed_wait_count, response_latency);
  endtask

  initial begin
    $timeformat(-9, 2, " ns", 12);
    run_subtest(1);
    run_subtest(3);
    run_subtest(8);
    if (passed_subruns != 3 || total_requests != 3 || total_responses != 3 ||
        total_refills != 3 || total_beats != 24)
      $fatal(1, "FAIL IC-002: incomplete subruns/aggregate counts");
    $display("PASS: IC-002 memory_ack_delay subruns=3 delays=1,3,8 req=3 rsp=3 refill=3 beats=24");
    $finish;
  end
endmodule

