// Reference: C:/KLTN/main/specs.md, sections 2.1-2.6.
// One standalone ICache testcase: cold miss, repeat hit, last-word hit.
module tb_icache_smoke;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime CLOCK_PERIOD = 12.5ns; // 80 MHz
  localparam int LINE_BYTES = 64;
  localparam int REFILL_BEATS = 8;
  localparam int WATCHDOG_CYCLES = 200;
  localparam logic [31:0] ADDR_A = 32'h0000_0100;
  localparam logic [31:0] ADDR_B = ADDR_A + LINE_BYTES - 4;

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
  int memory_beat = 0;
  int cycle_count = 0;
  int request_count = 0;
  int response_count = 0;
  int memory_request_count = 0;
  int beat_count = 0;
  int accepted_cycle = 0;
  int response_latency;
  logic pending = 0;
  logic [31:0] pending_addr;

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

  // Distinct valid ADDI encodings; independent of DUT extraction function.
  function automatic logic [31:0] memory_word(input int word_index);
    return 32'h0010_0013 + (32'(word_index) << 20);
  endfunction

  function automatic logic [63:0] memory_data(input int beat_index);
    return {memory_word(2 * beat_index + 1), memory_word(2 * beat_index)};
  endfunction

  assign mem_ack_i = rst_ni && !memory_busy;

  // Accept one line request, then hold each beat until its handshake.
  // No fixed delay is used to assume DUT completion.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_beat <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else begin
      if (mem_req_o && mem_ack_i) begin
        memory_busy <= 1;
        memory_beat <= 0;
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

  // Sample at the receiving clock edge, before DUT nonblocking updates.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      cycle_count = 0;
      request_count = 0;
      response_count = 0;
      memory_request_count = 0;
      beat_count = 0;
      pending = 0;
      if (instr_rvalid_o !== 1'b0)
        $fatal(1, "FAIL: CPU response asserted or unknown during reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL: watchdog timeout");
      if ($isunknown({instr_gnt_o, instr_rvalid_o, mem_req_o, mem_rready_o}))
        $fatal(1, "FAIL: unknown handshake signal");
      if (mem_we_o !== 1'b0)
        $fatal(1, "FAIL: ICache must issue reads only");

      if (instr_req_i && instr_gnt_o) begin
        if (pending) $fatal(1, "FAIL: unexpected second outstanding request");
        pending = 1;
        pending_addr = {instr_addr_i, 2'b00};
        accepted_cycle = cycle_count;
        request_count = request_count + 1;
      end

      if (mem_req_o) begin
        if (mem_addr_o !== ADDR_A || mem_addr_o[5:0] !== 6'b0)
          $fatal(1, "FAIL: incorrect refill line address %h", mem_addr_o);
        if (request_count != 1)
          $fatal(1, "FAIL: warm fetch issued another memory request");
      end
      if (mem_req_o && mem_ack_i) begin
        memory_request_count = memory_request_count + 1;
        if (memory_request_count > 1)
          $fatal(1, "FAIL: duplicate refill request");
      end
      if (mem_rvalid_i && mem_rready_o)
        beat_count = beat_count + 1;

      if (instr_rvalid_o) begin
        if (!pending) $fatal(1, "FAIL: response without accepted request");
        if (instr_err_o !== 1'b0 ||
            instr_rdata_o !== memory_word(int'(pending_addr[5:2])))
          $fatal(1, "FAIL: addr=%h data=%h expected=%h error=%b",
                 pending_addr, instr_rdata_o,
                 memory_word(int'(pending_addr[5:2])), instr_err_o);
        response_latency = cycle_count - accepted_cycle;
        if (response_count == 0) begin
          if (beat_count != REFILL_BEATS)
            $fatal(1, "FAIL: cold response before all 8 refill beats");
          if (response_latency < 10 || response_latency > 12)
            $fatal(1, "FAIL: miss latency=%0d, continuous-memory smoke target is 10-12", response_latency);
        end else if (response_latency != 2)
          $fatal(1, "FAIL: hit latency=%0d, specs requires 2", response_latency);
        $display("CHECK: addr=%h data=%h latency=%0d cycles",
                 pending_addr, instr_rdata_o, response_latency);
        response_count = response_count + 1;
        pending = 0;
      end
    end
  end

  task automatic fetch(input logic [31:0] address);
    int response_target;
    int grant_wait;
    response_target = response_count + 1;
    grant_wait = 0;
    @(negedge clk_i);
    instr_addr_i = address[31:2];
    instr_req_i = 1;
    do begin
      @(posedge clk_i);
      grant_wait = grant_wait + 1;
      if (grant_wait > 1)
        $fatal(1, "FAIL: idle request not granted within one cycle");
    end while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i = 0;
    // Change the external address to verify the DUT retains its request.
    instr_addr_i = '0;
    while (response_count < response_target) @(negedge clk_i);
  endtask

  initial begin
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    fetch(ADDR_A);
    fetch(ADDR_A);
    fetch(ADDR_B);
    // Observe a short guard window for duplicate responses/requests.
    repeat (4) @(negedge clk_i);
    if (request_count != 3 || response_count != 3 ||
        memory_request_count != 1 || beat_count != REFILL_BEATS || pending)
      $fatal(1, "FAIL: req=%0d rsp=%0d refill=%0d beats=%0d",
             request_count, response_count, memory_request_count, beat_count);
    $display("PASS: tc_icache_cold_miss_then_hit req=3 rsp=3 refill=1 beats=8");
    $finish;
  end
endmodule

