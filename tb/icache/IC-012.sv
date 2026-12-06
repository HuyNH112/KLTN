// IC-012: execute an RV32I program on the real CV32E40P through ICache.
// Reference: C:/KLTN/main/specs.md, sections 1.4/1.5 and 2.1/2.5/2.6.
// Data OBI terminates in a testbench memory, without DCache or AXI.
module tb_icache_cpu_integration;
  timeunit 1ns;
  timeprecision 1ps;
  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int WATCHDOG_CYCLES = 5000;
  localparam logic [31:0] BOOT_ADDR = 32'h100;
  localparam logic [31:0] SIGNATURE_ADDR = 32'h1000;
  localparam logic [31:0] DONE_ADDR = 32'h1004;
  localparam logic [31:0] EXPECTED_SIGNATURE = 32'd55;

  logic clk_i = 0, rst_ni = 0, fetch_enable_i = 0;
  logic core_sleep_o;
  logic instr_req, instr_gnt, instr_rvalid, instr_err;
  logic [31:0] instr_addr, instr_rdata;
  logic data_req, data_gnt, data_rvalid = 0, data_we;
  logic [3:0] data_be;
  logic [31:0] data_addr, data_wdata, data_rdata = 0;
  logic mem_req, mem_ack, mem_rvalid = 0, mem_rready, mem_we;
  logic [31:0] mem_addr;
  logic [63:0] mem_rdata = 0;
  logic [31:0] program_rom [0:63];
  string image_path = "C:/KLTN/work/tb/icache/ic012_program.hex";
  int run_id = 0, ack_delay = 0, beat_gap = 0;
  logic memory_busy = 0;
  logic [31:0] memory_base = 0;
  int memory_beat = 0, memory_wait = 0, gap_remaining = 0;
  logic [31:0] signature_value = 0, done_value = 0;

  logic pending = 0, expected_hit = 0, lookup_seen = 0, refill_sent = 0;
  logic [31:0] pending_addr = 0;
  logic [511:0] expected_refill = 0;
  // This program occupies distinct sets: an independent valid-line model is sufficient.
  logic [3:0] reference_lines = 0;
  logic cpu_stalled = 0, memory_stalled = 0, beat_stalled = 0, data_stalled = 0;
  logic [31:0] held_cpu_addr = 0, held_mem_addr = 0;
  logic [68:0] held_data_payload = 0;
  logic [63:0] held_beat = 0;
  logic signature_seen = 0, done_seen = 0, data_pending = 0;
  int cycle_count = 0, accepted_cycle = 0, response_latency = 0;
  int request_count = 0, response_count = 0, memory_request_count = 0;
  int beat_count = 0, transaction_beats = 0, install_count = 0;
  int hit_count = 0, miss_count = 0, loop_fetch_count = 0;
  int data_request_count = 0, data_response_count = 0;
  int ack_wait_count = 0, gap_count = 0;
  int passed_subruns = 0, total_requests = 0, total_responses = 0;
  int total_refills = 0, total_beats = 0, total_hits = 0, total_misses = 0;

  always #(CLOCK_PERIOD / 2.0) clk_i = ~clk_i;
  cv32e40p_core #(.COREV_PULP(0), .COREV_CLUSTER(0), .FPU(0),
                   .ZFINX(0), .NUM_MHPMCOUNTERS(1)) cpu (
    .clk_i(clk_i), .rst_ni(rst_ni), .pulp_clock_en_i(1'b1), .scan_cg_en_i(1'b0),
    .boot_addr_i(BOOT_ADDR), .mtvec_addr_i(32'b0), .dm_halt_addr_i(32'b0),
    .hart_id_i(32'b0), .dm_exception_addr_i(32'b0),
    .instr_req_o(instr_req), .instr_gnt_i(instr_gnt), .instr_rvalid_i(instr_rvalid),
    .instr_addr_o(instr_addr), .instr_rdata_i(instr_rdata),
    .data_req_o(data_req), .data_gnt_i(data_gnt), .data_rvalid_i(data_rvalid),
    .data_we_o(data_we), .data_be_o(data_be), .data_addr_o(data_addr),
    .data_wdata_o(data_wdata), .data_rdata_i(data_rdata),
    .apu_busy_o(), .apu_req_o(), .apu_gnt_i(1'b0), .apu_operands_o(),
    .apu_op_o(), .apu_flags_o(), .apu_rvalid_i(1'b0), .apu_result_i(32'b0),
    .apu_flags_i(5'b0), .irq_i(32'b0), .irq_ack_o(), .irq_id_o(),
    .debug_req_i(1'b0), .debug_havereset_o(), .debug_running_o(), .debug_halted_o(),
    .fetch_enable_i(fetch_enable_i), .core_sleep_o(core_sleep_o)
  );
  icache_top dut (
    .clk_i(clk_i), .rst_ni(rst_ni), .instr_req_i(instr_req),
    .instr_addr_i(instr_addr[31:2]), .instr_gnt_o(instr_gnt),
    .instr_rvalid_o(instr_rvalid), .instr_rdata_o(instr_rdata), .instr_err_o(instr_err),
    .mem_req_o(mem_req), .mem_addr_o(mem_addr), .mem_we_o(mem_we),
    .mem_ack_i(mem_ack), .mem_rvalid_i(mem_rvalid), .mem_rdata_i(mem_rdata),
    .mem_rready_o(mem_rready), .flush_req_i(1'b0), .flush_ack_o()
  );
  wire lookup_hit = dut.icache_wrapper_inst.hit_o;
  wire lookup_miss = dut.icache_wrapper_inst.miss_o;
  wire install = dut.icache_wrapper_inst.wr_en;
  wire [2:0] refill_index = dut.icache_wrapper_inst.refill_counter;
  wire [511:0] refill_buffer = dut.icache_wrapper_inst.refill_data_r;

  function automatic logic [31:0] rom_word(input logic [31:0] address);
    if ($isunknown(address) || address < 32'h100 || address >= 32'h200 || address[1:0] != 0)
      $fatal(1, "IC-012: instruction address outside image/alignment: %08h", address);
    return program_rom[(address - 32'h100) >> 2];
  endfunction
  function automatic logic [63:0] rom_beat(input logic [31:0] base, input int k);
    return {rom_word(base + 32'(8*k+4)), rom_word(base + 32'(8*k))};
  endfunction

  // Deterministic latency, measured in receiving clock edges, not random delays.
  assign mem_ack = rst_ni && !memory_busy && (memory_wait >= ack_delay);
  always @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      memory_busy <= 0;
      memory_base <= 0;
      memory_beat <= 0;
      memory_wait <= 0;
      gap_remaining <= 0;
      mem_rvalid <= 0;
      mem_rdata <= 0;
    end else if (mem_req && mem_ack) begin
      memory_busy <= 1;
      memory_base <= mem_addr;
      memory_beat <= 0;
      memory_wait <= 0;
      mem_rvalid <= 1;
      mem_rdata <= rom_beat(mem_addr, 0);
    end else begin
      if (mem_req && !memory_busy) memory_wait <= memory_wait + 1;
      if (mem_rvalid && mem_rready) begin
        if (memory_beat == 7) begin
          memory_busy <= 0;
          mem_rvalid <= 0;
          mem_rdata <= 64'hDEAD_BEEF_CAFE_FFFF;
        end else begin
          memory_beat <= memory_beat + 1;
          mem_rdata <= rom_beat(memory_base, memory_beat + 1);
          if (memory_beat == 3 && beat_gap > 0) begin
            mem_rvalid <= 0;
            gap_remaining <= beat_gap;
          end
        end
      end else if (memory_busy && !mem_rvalid && gap_remaining > 0) begin
        gap_remaining <= gap_remaining - 1;
        if (gap_remaining == 1) mem_rvalid <= 1;
      end
    end
  end

  // Data OBI: one outstanding, one response for every accepted store.
  // No expected result is injected into the CPU or its register file.
  assign data_gnt = rst_ni && !data_rvalid;
  always @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      data_rvalid <= 0;
      data_rdata <= 0;
      signature_value <= 0;
      done_value <= 0;
    end else begin
      data_rvalid <= data_req && data_gnt;
      if (data_req && data_gnt && data_we && data_be == 4'hf) begin
        if (data_addr == SIGNATURE_ADDR) signature_value <= data_wdata;
        if (data_addr == DONE_ADDR) done_value <= data_wdata;
      end
    end
  end

  // Public-port scoreboard: accepted fetches include speculative requests.
  // Do not compare raw fetch order against architectural execution order.
  always @(posedge clk_i) begin
    if (!rst_ni) begin
      pending = 0; expected_hit = 0; lookup_seen = 0; refill_sent = 0;
      pending_addr = 0; expected_refill = 0; reference_lines = 0;
      cpu_stalled = 0; memory_stalled = 0; beat_stalled = 0; data_stalled = 0;
      signature_seen = 0; done_seen = 0; data_pending = 0;
      cycle_count = 0; accepted_cycle = 0; response_latency = 0;
      request_count = 0; response_count = 0; memory_request_count = 0;
      beat_count = 0; transaction_beats = 0; install_count = 0;
      hit_count = 0; miss_count = 0; loop_fetch_count = 0;
      data_request_count = 0; data_response_count = 0;
      ack_wait_count = 0; gap_count = 0;
    end else begin
      cycle_count++;
      if (cycle_count > WATCHDOG_CYCLES)
        $fatal(1, "IC-012: watchdog run=%0d signature=%08h done=%08h fetch=%0d/%0d",
               run_id, signature_value, done_value, request_count, response_count);
      if ($isunknown({instr_req, instr_gnt, instr_rvalid, instr_err, mem_req,
                      mem_we, mem_rready, data_req, data_gnt, data_rvalid, core_sleep_o}))
        $fatal(1, "IC-012: unknown control signal");
      if (mem_we !== 0 || instr_err !== 0) $fatal(1, "IC-012: unexpected cache write/error");
      if (cpu_stalled && (instr_req !== 1 || instr_addr !== held_cpu_addr))
        $fatal(1, "IC-012: CPU changed/retracted instruction request before grant");
      cpu_stalled = instr_req && !instr_gnt;
      if (cpu_stalled) held_cpu_addr = instr_addr;
      if (memory_stalled && (mem_req !== 1 || mem_addr !== held_mem_addr))
        $fatal(1, "IC-012: refill request changed before ACK");
      memory_stalled = mem_req && !mem_ack;
      if (memory_stalled) begin held_mem_addr = mem_addr; ack_wait_count++; end
      if (beat_stalled && (mem_rvalid !== 1 || mem_rdata !== held_beat))
        $fatal(1, "IC-012: memory beat changed before ready");
      beat_stalled = mem_rvalid && !mem_rready;
      if (beat_stalled) held_beat = mem_rdata;
      if (data_stalled && (data_req !== 1 || {data_addr,data_we,data_be,data_wdata} !== held_data_payload))
        $fatal(1, "IC-012: data request changed before grant");
      data_stalled = data_req && !data_gnt;
      if (data_stalled) held_data_payload = {data_addr,data_we,data_be,data_wdata};

      if (instr_req && instr_gnt) begin
        if (pending) $fatal(1, "IC-012: ICache accepted a second outstanding request");
        // Validate full CPU address before narrowing it at the ICache port.
        if ($isunknown(rom_word(instr_addr))) $fatal(1, "IC-012: unknown image word");
        if (request_count == 0 && instr_addr !== BOOT_ADDR)
          $fatal(1, "IC-012: first fetch is not boot address");
        pending = 1; pending_addr = instr_addr;
        expected_hit = reference_lines[(instr_addr - 32'h100) >> 6];
        lookup_seen = 0; refill_sent = 0; transaction_beats = 0; expected_refill = 0;
        accepted_cycle = cycle_count;
        request_count++;
        if (instr_addr == 32'h140) loop_fetch_count++;
      end
      if (lookup_hit || lookup_miss) begin
        if (!pending || lookup_seen || lookup_hit !== expected_hit || lookup_miss !== !expected_hit)
          $fatal(1, "IC-012: lookup disagrees with independent valid-line model");
        lookup_seen = 1;
        if (lookup_hit) hit_count++; else miss_count++;
      end
      if (mem_req) begin
        if (!pending || expected_hit || refill_sent || mem_addr !== {pending_addr[31:6],6'b0})
          $fatal(1, "IC-012: unsolicited/duplicate/wrong-address memory request");
        if (mem_ack) begin refill_sent = 1; memory_request_count++; end
      end
      if (pending && refill_sent && transaction_beats > 0 && transaction_beats < 8 && !mem_rvalid)
        gap_count++;
      if (mem_rvalid && mem_rready) begin
        if (!pending || !refill_sent || transaction_beats >= 8 ||
            mem_rdata !== rom_beat({pending_addr[31:6],6'b0}, transaction_beats))
          $fatal(1, "IC-012: refill data/order/context mismatch");
        expected_refill[transaction_beats*64 +: 64] = mem_rdata;
        transaction_beats++; beat_count++;
      end
      if (install) begin
        if (!pending || expected_hit || !refill_sent || transaction_beats != 8 ||
            refill_buffer !== expected_refill || reference_lines[(pending_addr-32'h100)>>6])
          $fatal(1, "IC-012: premature/duplicate/corrupt install");
        reference_lines[(pending_addr-32'h100)>>6] = 1;
        install_count++;
      end
      if (instr_rvalid) begin
        if (!pending || !lookup_seen || instr_rdata !== rom_word(pending_addr) ||
            (!expected_hit && (!refill_sent || transaction_beats != 8)) || (expected_hit && refill_sent))
          $fatal(1, "IC-012: instruction response differs from accepted address/image");
        response_latency = cycle_count - accepted_cycle;
        if (expected_hit && response_latency != 2) $fatal(1, "IC-012: hit latency is not two cycles");
        pending = 0; response_count++;
      end
      // Responses precede new requests in data accounting (no ready on R channel).
      if (data_rvalid) begin
        if (!data_pending) $fatal(1, "IC-012: unsolicited data response");
        data_pending = 0; data_response_count++;
      end
      if (data_req && data_gnt) begin
        if (data_pending || data_we !== 1 || data_be !== 4'hf)
          $fatal(1, "IC-012: unexpected data operation");
        case (data_request_count)
          0: begin
            if (data_addr !== SIGNATURE_ADDR || data_wdata !== EXPECTED_SIGNATURE)
              $fatal(1, "IC-012: signature mismatch address=%08h value=%08h expected=00000037", data_addr, data_wdata);
            signature_seen = 1;
            $display("[IC-012] SIGNATURE run=%0d value=%08h time=%0t", run_id, data_wdata, $time);
          end
          1: begin
            if (!signature_seen || data_addr !== DONE_ADDR || data_wdata !== 1)
              $fatal(1, "IC-012: incorrect/out-of-order DONE store");
            done_seen = 1;
          end
          default: $fatal(1, "IC-012: unexpected extra store");
        endcase
        data_pending = 1; data_request_count++;
      end
      if (request_count != response_count + int'(pending) ||
          data_request_count != data_response_count + int'(data_pending))
        $fatal(1, "IC-012: request/response conservation failed");
    end
  end

  initial begin : stimulus
    int image_fd;
    $timeformat(-9, 2, " ns", 12);
    if ($value$plusargs("IC012_IMAGE=%s", image_path)) begin end
    image_fd = $fopen(image_path, "r");
    if (image_fd == 0) $fatal(1, "IC-012: cannot open program image %s", image_path);
    $fclose(image_fd);
    for (int k = 0; k < 64; k++) program_rom[k] = 'x;
    $readmemh(image_path, program_rom);
    for (int k = 0; k < 64; k++)
      if ($isunknown(program_rom[k])) $fatal(1, "IC-012: incomplete program image at word %0d", k);
    for (int run = 0; run < 2; run++) begin
      @(negedge clk_i);
      rst_ni = 0; fetch_enable_i = 0;
      run_id = run; ack_delay = (run == 0) ? 0 : 3; beat_gap = (run == 0) ? 0 : 2;
      repeat (4) @(negedge clk_i);
      rst_ni = 1;
      repeat (2) @(negedge clk_i);
      fetch_enable_i = 1;
      $display("[IC-012] START run=%0d ack_delay=%0d beat_gap=%0d", run_id, ack_delay, beat_gap);
      // WFI closes instruction generation naturally; do not mask CPU req or force state.
      while (!(done_seen && core_sleep_o && !pending && !memory_busy && !data_pending &&
               !instr_req && !data_req && !instr_rvalid && !data_rvalid)) @(negedge clk_i);
      fetch_enable_i = 0;
      repeat (4) @(negedge clk_i);
      if (signature_value !== EXPECTED_SIGNATURE || done_value !== 1 || !signature_seen ||
          request_count != response_count || data_request_count != 2 || data_response_count != 2 ||
          pending || data_pending || memory_busy || instr_req || instr_rvalid || data_req || data_rvalid ||
          !core_sleep_o || reference_lines[1:0] !== 2'b11 || hit_count < 1 || miss_count < 2 ||
          loop_fetch_count < 2 || hit_count + miss_count != request_count ||
          install_count != miss_count || memory_request_count != miss_count ||
          beat_count != 8*memory_request_count || ack_wait_count != ack_delay*memory_request_count ||
          gap_count != beat_gap*memory_request_count)
        $fatal(1, "IC-012: completion/coverage/drain check failed run=%0d", run_id);
      passed_subruns++;
      total_requests += request_count; total_responses += response_count;
      total_refills += memory_request_count; total_beats += beat_count;
      total_hits += hit_count; total_misses += miss_count;
      $display("[IC-012] SUBRUN_PASS run=%0d signature=%08h fetch=%0d responses=%0d hits=%0d misses=%0d refills=%0d beats=%0d loop_fetches=%0d stores=%0d store_responses=%0d cycles=%0d",
        run_id, signature_value, request_count, response_count, hit_count, miss_count,
        memory_request_count, beat_count, loop_fetch_count, data_request_count, data_response_count, cycle_count);
    end
    $display("[IC-012] PASS subruns=%0d signature=00000037 fetch=%0d responses=%0d hits=%0d misses=%0d refills=%0d beats=%0d",
      passed_subruns, total_requests, total_responses, total_hits, total_misses, total_refills, total_beats);
    $finish;
  end
endmodule
