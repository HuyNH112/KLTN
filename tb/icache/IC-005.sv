// IC-005: retain the accepted address when invalid CPU payload changes.
// Reference: C:/KLTN/main/specs.md, sections 1.5 and 2.3-2.6.
module tb_icache_address_retention;
  timeunit 1ns;
  timeprecision 1ps;

  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int ACK_WAIT_CYCLES = 3;
  localparam int REFILL_BEATS = 8;
  localparam int WATCHDOG_CYCLES = 256;
  localparam logic [31:0] ADDR_A = 32'h0000_0134;
  localparam logic [31:0] ADDR_Z = 32'h0000_2240;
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

  logic memory_busy = 0;
  logic memory_served = 0;
  logic [31:0] memory_base = 0;
  int memory_beat = 0;
  int model_wait_count = 0;
  int cycle_count = 0;
  int request_count = 0;
  int response_count = 0;
  int memory_request_count = 0;
  int beat_count = 0;
  int observed_wait_count = 0;
  int accepted_cycle = 0;
  int response_latency = 0;
  int invalid_address_changes = 0;
  int changed_payload_edges = 0;
  int install_count = 0;
  logic pending = 0;
  logic [31:0] pending_addr = 0;
  logic wait_active = 0;
  logic [31:0] saved_mem_addr = 0;
  logic [31:2] previous_input_addr = 0;
  logic saw_z = 0;
  logic saw_same_line_other_word = 0;
  logic saw_other_set = 0;
  logic stalled_beat = 0;
  logic [63:0] stalled_data = 0;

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

  // Read-only observation; neither alias drives the DUT.
  wire [31:0] retained_addr = dut.icache_wrapper_inst.req_addr_r;
  wire install = dut.icache_wrapper_inst.wr_en;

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

  assign mem_ack_i = rst_ni && mem_req_o && !memory_busy &&
                     !memory_served && (model_wait_count >= ACK_WAIT_CYCLES);

  // Memory uses the address actually presented by the DUT. The scoreboard
  // independently checks that address against the accepted CPU payload.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_served <= 0;
      memory_base <= 0;
      memory_beat <= 0;
      model_wait_count <= 0;
      mem_rvalid_i <= 0;
      mem_rdata_i <= 0;
    end else begin
      if (mem_req_o && !mem_ack_i && !memory_served)
        model_wait_count <= model_wait_count + 1;
      if (mem_req_o && mem_ack_i) begin
        memory_busy <= 1;
        memory_served <= 1;
        memory_base <= mem_addr_o;
        memory_beat <= 0;
        mem_rvalid_i <= 1;
        mem_rdata_i <= reference_beat(mem_addr_o, 0);
      end else if (mem_rvalid_i && mem_rready_o) begin
        if (memory_beat == REFILL_BEATS - 1) begin
          memory_busy <= 0;
          mem_rvalid_i <= 0;
        end else begin
          memory_beat <= memory_beat + 1;
          mem_rdata_i <= reference_beat(memory_base, memory_beat + 1);
        end
      end
    end
  end

  // Receiving-edge monitor: values precede DUT/model NBA updates.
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
      invalid_address_changes = 0;
      changed_payload_edges = 0;
      install_count = 0;
      pending = 0;
      pending_addr = 0;
      wait_active = 0;
      saved_mem_addr = 0;
      previous_input_addr = 0;
      saw_z = 0;
      saw_same_line_other_word = 0;
      saw_other_set = 0;
      stalled_beat = 0;
      stalled_data = 0;
      if (instr_rvalid_o !== 1'b0 || mem_req_o !== 1'b0)
        $fatal(1, "FAIL IC-005: active/unknown control during reset");
    end else begin
      cycle_count = cycle_count + 1;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1, "FAIL IC-005: watchdog timeout");
      if ($isunknown({instr_gnt_o, instr_rvalid_o, mem_req_o, mem_rready_o}))
        $fatal(1, "FAIL IC-005: unknown DUT handshake");
      if (mem_we_o !== 1'b0)
        $fatal(1, "FAIL IC-005: ICache issued a write");
      if (stalled_beat &&
          (mem_rvalid_i !== 1'b1 || mem_rdata_i !== stalled_data))
        $fatal(1, "FAIL IC-005: memory driver changed an unaccepted beat");
      stalled_beat = mem_rvalid_i && !mem_rready_o;
      stalled_data = mem_rdata_i;

      if (pending) begin
        if (retained_addr !== pending_addr)
          $fatal(1, "FAIL IC-005: retained address=%h expected=%h",
                 retained_addr, pending_addr);
        if (instr_req_i !== 1'b0)
          $fatal(1, "FAIL IC-005: CPU driver must invalidate payload after grant");
        if (instr_addr_i !== pending_addr[31:2])
          changed_payload_edges = changed_payload_edges + 1;
        if (instr_addr_i !== previous_input_addr) begin
          invalid_address_changes = invalid_address_changes + 1;
          $display("INVALID_ADDR: live=%h retained=%h time=%t",
                   {instr_addr_i, 2'b00}, retained_addr, $realtime);
        end
        if (instr_addr_i === ADDR_Z[31:2]) saw_z = 1;
        if (instr_addr_i === LINE_BASE[31:2]) saw_same_line_other_word = 1;
        if (instr_addr_i === (32'h0000_03BC >> 2)) saw_other_set = 1;
      end
      previous_input_addr = instr_addr_i;
      if (instr_req_i && instr_gnt_o) begin
        if (pending || request_count != 0 || {instr_addr_i, 2'b00} !== ADDR_A)
          $fatal(1, "FAIL IC-005: wrong/extra CPU acceptance");
        pending = 1;
        pending_addr = {instr_addr_i, 2'b00};
        request_count = request_count + 1;
        accepted_cycle = cycle_count;
        $display("GRANT: addr=%h time=%t", pending_addr, $realtime);
      end

      if (wait_active && (mem_req_o !== 1'b1 || mem_addr_o !== saved_mem_addr))
        $fatal(1, "FAIL IC-005: memory request/address changed before ACK");
      if (mem_req_o) begin
        if (!pending || request_count != 1 || memory_request_count != 0)
          $fatal(1, "FAIL IC-005: unsolicited/duplicate memory request");
        if (mem_addr_o !== {pending_addr[31:6], 6'b0})
          $fatal(1, "FAIL IC-005: memory followed invalid input, address=%h", mem_addr_o);
        if (!wait_active) saved_mem_addr = mem_addr_o;
        if (!mem_ack_i) begin
          observed_wait_count = observed_wait_count + 1;
          $display("WAIT: edge=%0d line=%h live=%h retained=%h time=%t",
                   observed_wait_count, mem_addr_o, {instr_addr_i, 2'b00},
                   retained_addr, $realtime);
        end else begin
          if (observed_wait_count != ACK_WAIT_CYCLES)
            $fatal(1, "FAIL IC-005: wait=%0d expected=3", observed_wait_count);
          memory_request_count = memory_request_count + 1;
          $display("ACK: addr=%h waits=%0d time=%t",
                   mem_addr_o, observed_wait_count, $realtime);
        end
      end
      wait_active = mem_req_o && !mem_ack_i;

      if (install) begin
        if (beat_count != REFILL_BEATS || install_count != 0)
          $fatal(1, "FAIL IC-005: early/duplicate line installation");
        install_count = install_count + 1;
      end
      // Check before counting this edge's beat to reject early responses.
      if (instr_rvalid_o) begin
        if (!pending || response_count != 0 || beat_count != REFILL_BEATS ||
            install_count != 1)
          $fatal(1, "FAIL IC-005: early/extra/unsolicited CPU response");
        if (instr_err_o !== 1'b0 || instr_rdata_o !== reference_word(pending_addr))
          $fatal(1, "FAIL IC-005: addr=%h data=%h expected=%h error=%b",
                 pending_addr, instr_rdata_o, reference_word(pending_addr), instr_err_o);
        response_latency = cycle_count - accepted_cycle;
        response_count = response_count + 1;
        pending = 0;
        $display("CHECK: addr=%h data=%h live=%h latency=%0d cycles time=%t",
                 pending_addr, instr_rdata_o, {instr_addr_i, 2'b00},
                 response_latency, $realtime);
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (memory_request_count != 1 || beat_count >= REFILL_BEATS || !pending)
          $fatal(1, "FAIL IC-005: unsolicited/extra refill beat");
        if (mem_rdata_i !== reference_beat(LINE_BASE, beat_count))
          $fatal(1, "FAIL IC-005: incorrect refill context/data beat=%0d", beat_count);
        $display("BEAT: index=%0d data=%h time=%t", beat_count, mem_rdata_i, $realtime);
        beat_count = beat_count + 1;
      end
    end
  end

  // Observe settled request register after the preceding rising-edge NBA.
  always @(negedge clk_i) begin
    if (rst_ni && pending && retained_addr !== pending_addr)
      $fatal(1, "FAIL IC-005: accepted address not retained after register update");
  end

  initial begin : cpu_driver
    int change_index;
    $timeformat(-9, 2, " ns", 12);
    repeat (4) @(negedge clk_i);
    rst_ni = 1;
    @(negedge clk_i);
    instr_req_i = 1;
    instr_addr_i = ADDR_A[31:2];
    do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i = 0;
    instr_addr_i = ADDR_Z[31:2];
    change_index = 0;
    while (response_count == 0) begin
      @(negedge clk_i);
      if (response_count == 0) begin
        case (change_index % 3)
          0: instr_addr_i = LINE_BASE[31:2]; // Same line, different word.
          1: instr_addr_i = 32'h0000_03BC >> 2; // Different set and offset.
          2: instr_addr_i = ADDR_Z[31:2]; // Different tag and set.
        endcase
        change_index = change_index + 1;
      end
    end
    repeat (4) @(negedge clk_i);
    if (request_count != 1 || response_count != 1 ||
        memory_request_count != 1 || beat_count != REFILL_BEATS ||
        observed_wait_count != ACK_WAIT_CYCLES || install_count != 1 ||
        invalid_address_changes < 3 || changed_payload_edges < 3 ||
        !saw_z || !saw_same_line_other_word || !saw_other_set ||
        pending || wait_active || memory_busy || mem_rvalid_i || stalled_beat)
      $fatal(1, "FAIL IC-005 totals: req=%0d rsp=%0d refill=%0d beats=%0d waits=%0d changes=%0d",
             request_count, response_count, memory_request_count,
             beat_count, observed_wait_count, invalid_address_changes);
    $display("PASS: IC-005 accepted_address_retention addr=00000134 data=a500004d req=1 rsp=1 refill=1 beats=8 waits=3 changes=%0d",
             invalid_address_changes);
    $finish;
  end
endmodule
