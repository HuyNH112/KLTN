// IC-013: full 8 KiB residency/readback and both PLRU directions on every set.
// Reference: C:/KLTN/main/specs.md sections 1.5, 2.1, 2.2, 2.3 and 2.6.
// Stimulus drives public ports only. Hierarchical accesses are observations.
module tb_icache_full_capacity_plru;
  timeunit 1ns;
  timeprecision 1ps;
  localparam realtime CLOCK_PERIOD = 12.5ns;
  localparam int WATCHDOG_CYCLES = 100000;
  localparam logic [31:0] BASE = 32'h0001_0000;

  logic clk_i = 0, rst_ni = 0, instr_req_i = 0;
  logic [31:2] instr_addr_i = 0;
  logic instr_gnt_o, instr_rvalid_o, instr_err_o;
  logic [31:0] instr_rdata_o;
  logic mem_req_o, mem_we_o, mem_ack_i, mem_rready_o, flush_ack_o;
  logic [31:0] mem_addr_o;
  logic mem_rvalid_i = 0;
  logic [63:0] mem_rdata_i = 0;
  logic memory_busy = 0;
  logic [31:0] memory_base = 0;
  int memory_beat = 0;

  // Phase 1=fill, 2=readback (same reset epoch), 3=PLRU sweep.
  int phase_id = 0, active_set = 0, run_id = 0, step_id = 0;
  logic [31:0] offered_addr = 0;
  logic offered_hit = 0;
  logic pending = 0, expected_hit = 0, expected_full = 0;
  logic lookup_seen = 0, refill_sent = 0;
  logic [31:0] pending_addr = 0;
  int pending_set = 0, selected_way = 0;
  logic [511:0] expected_refill = 0;

  // Independent model: arithmetic address mapping and access timestamps.
  logic ref_valid [0:63][0:1];
  logic [31:0] ref_base [0:63][0:1];
  logic [511:0] ref_data [0:63][0:1];
  int last_access [0:63][0:1];
  int cycle_count = 0, accepted_cycle = 0, response_latency = 0;
  int request_count = 0, response_count = 0, memory_request_count = 0;
  int beat_count = 0, transaction_beats = 0, install_count = 0;
  int hit_count = 0, miss_count = 0, invalid_allocations = 0, full_replacements = 0;
  logic beat_stalled = 0;
  logic [63:0] held_beat = 0;

  // Aggregate counts and coverage intentionally survive all subrun resets.
  int total_requests = 0, total_responses = 0, total_refills = 0;
  int total_beats = 0, total_hits = 0, total_misses = 0, total_installs = 0;
  int capacity_lines = 0, checked_words = 0, checked_victims = 0;
  int passed_subruns = 0;
  logic [127:0] line_loaded = 0;
  logic [2047:0] words_checked = 0;
  logic [127:0] plru_victims = 0, subruns_checked = 0;
  logic capacity_passed = 0, test_passed = 0;
  string output_dir = "C:/KLTN/work/tb/icache";
  int prerequisite_ok = 0;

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
  wire [2:0] refill_index = dut.icache_wrapper_inst.refill_counter;
  wire [511:0] refill_buffer = dut.icache_wrapper_inst.refill_data_r;
  // Trace one selected set, rather than dumping all SRAM contents.
  wire valid_way0 = dut.icache_wrapper_inst.tag_array_inst.valid_sram[active_set][0];
  wire valid_way1 = dut.icache_wrapper_inst.tag_array_inst.valid_sram[active_set][1];
  wire [19:0] tag_way0 = dut.icache_wrapper_inst.tag_array_inst.tag_sram[active_set][0];
  wire [19:0] tag_way1 = dut.icache_wrapper_inst.tag_array_inst.tag_sram[active_set][1];
  wire plru_bit = dut.icache_wrapper_inst.tag_array_inst.plru_sram[active_set];

  function automatic logic [31:0] line_address(input int s, input int group_id);
    return BASE + 32'(s*64 + group_id*4096);
  endfunction
  function automatic logic [31:0] sequence_address(input int s, input int direction, input int index);
    case (index)
      0: return line_address(s,0);
      1: return line_address(s,1);
      2: return line_address(s,direction);
      3: return line_address(s,2);
      4: return line_address(s,direction);
      5: return line_address(s,2);
      6: return line_address(s,1-direction);
      default: return 32'hFFFF_FFFC;
    endcase
  endfunction
  function automatic logic [31:0] reference_word(input logic [31:0] address);
    return 32'hA500_0000 ^ (address >> 2);
  endfunction
  function automatic logic [63:0] reference_beat(input logic [31:0] base_address, input int k);
    return {reference_word(base_address+32'(8*k+4)),reference_word(base_address+32'(8*k))};
  endfunction
  function automatic logic [511:0] reference_line(input logic [31:0] base_address);
    logic [511:0] value;
    for (int k=0; k<16; k++) value[32*k +: 32] = reference_word(base_address+32'(4*k));
    return value;
  endfunction

  assign mem_ack_i = rst_ni && !memory_busy;
  always @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      memory_busy <= 0; memory_base <= 0; memory_beat <= 0;
      mem_rvalid_i <= 0; mem_rdata_i <= 0;
    end else if (mem_req_o && mem_ack_i) begin
      memory_busy <= 1; memory_base <= mem_addr_o; memory_beat <= 0;
      mem_rvalid_i <= 1; mem_rdata_i <= reference_beat(mem_addr_o,0);
    end else if (mem_rvalid_i && mem_rready_o) begin
      if (memory_beat == 7) begin
        memory_busy <= 0; mem_rvalid_i <= 0;
        mem_rdata_i <= 64'hDEAD_BEEF_CAFE_FFFF;
      end else begin
        memory_beat <= memory_beat+1;
        mem_rdata_i <= reference_beat(memory_base,memory_beat+1);
      end
    end
  end

  // Single owner for reference state and transaction counters; pre-NBA samples.
  always @(posedge clk_i) begin : scoreboard
    int bitmap_index;
    logic [31:0] aligned_address;
    if (!rst_ni) begin
      for (int s=0; s<64; s++)
        for (int w=0; w<2; w++) begin
          ref_valid[s][w]=0; ref_base[s][w]=0; ref_data[s][w]=0; last_access[s][w]=0;
        end
      pending=0; expected_hit=0; expected_full=0; lookup_seen=0; refill_sent=0;
      pending_addr=0; pending_set=0; selected_way=0; expected_refill=0;
      cycle_count=0; accepted_cycle=0; response_latency=0;
      request_count=0; response_count=0; memory_request_count=0;
      beat_count=0; transaction_beats=0; install_count=0;
      hit_count=0; miss_count=0; invalid_allocations=0; full_replacements=0;
      beat_stalled=0; held_beat=0;
      if (instr_rvalid_o !== 0 || mem_req_o !== 0 || mem_rready_o !== 0 || install !== 0)
        $fatal(1,"FAIL IC-013: active control during reset");
    end else begin
      cycle_count++;
      if (cycle_count >= WATCHDOG_CYCLES)
        $fatal(1,"FAIL IC-013: watchdog phase=%0d set=%0d run=%0d",phase_id,active_set,run_id);
      if ($isunknown({instr_gnt_o,instr_rvalid_o,instr_err_o,mem_req_o,mem_we_o,
                      mem_rready_o,lookup_hit,lookup_miss,install,victim_way}))
        $fatal(1,"FAIL IC-013: unknown DUT control");
      if (mem_we_o !== 0 || instr_err_o !== 0) $fatal(1,"FAIL IC-013: unexpected write/error");
      if (pending && instr_gnt_o !== 0) $fatal(1,"FAIL IC-013: grant while busy");
      if (phase_id == 2 && mem_req_o !== 0)
        $fatal(1,"FAIL IC-013: refill during capacity readback");
      if (beat_stalled && (mem_rvalid_i !== 1 || mem_rdata_i !== held_beat))
        $fatal(1,"FAIL IC-013: model changed beat while stalled");
      beat_stalled = mem_rvalid_i && !mem_rready_o;
      held_beat = mem_rdata_i;

      if (instr_req_i && instr_gnt_o) begin
        if (pending || {instr_addr_i,2'b00} !== offered_addr ||
            offered_addr < BASE || offered_addr >= BASE+32'h3000)
          $fatal(1,"FAIL IC-013: unexpected CPU acceptance");
        pending_addr = {instr_addr_i,2'b00};
        // Independent arithmetic, not icache_pkg::decode_addr/extract_instr.
        pending_set = int'((pending_addr / 64) % 64);
        aligned_address = (pending_addr / 64)*64;
        if (pending_set != active_set) $fatal(1,"FAIL IC-013: stimulus set mismatch");
        expected_hit=0; selected_way=-1;
        for (int w=0; w<2; w++)
          if (ref_valid[pending_set][w] && ref_base[pending_set][w] == aligned_address) begin
            if (expected_hit) $fatal(1,"FAIL IC-013: duplicate reference tag");
            expected_hit=1; selected_way=w;
          end
        expected_full = ref_valid[pending_set][0] && ref_valid[pending_set][1];
        if (!expected_hit) begin
          if (!ref_valid[pending_set][0]) selected_way=0;
          else if (!ref_valid[pending_set][1]) selected_way=1;
          else selected_way=(last_access[pending_set][0] < last_access[pending_set][1]) ? 0 : 1;
        end
        if (expected_hit !== offered_hit)
          $fatal(1,"FAIL IC-013: phase expectation/model disagree addr=%h",pending_addr);
        pending=1; lookup_seen=0; refill_sent=0; transaction_beats=0; expected_refill=0;
        accepted_cycle=cycle_count; request_count++; total_requests++;
      end
      if (lookup_hit || lookup_miss) begin
        if (!pending || lookup_seen || lookup_hit !== expected_hit || lookup_miss !== !expected_hit)
          $fatal(1,"FAIL IC-013: wrong/duplicate lookup addr=%h",pending_addr);
        lookup_seen=1;
        if (lookup_hit) begin hit_count++; total_hits++; end
        else begin miss_count++; total_misses++; end
      end
      if (mem_req_o) begin
        if (!pending || !lookup_seen || expected_hit || refill_sent || mem_ack_i !== 1 ||
            mem_addr_o !== (pending_addr/64)*64 || victim_way !== (selected_way == 1))
          $fatal(1,"FAIL IC-013: refill address/victim/context mismatch addr=%h",pending_addr);
        if (phase_id == 3 && step_id == 3 && (!expected_full || selected_way != 1-run_id))
          $fatal(1,"FAIL IC-013: C selected wrong PLRU direction set=%0d run=%0d",active_set,run_id);
      end
      if (mem_req_o && mem_ack_i) begin
        refill_sent=1; memory_request_count++; total_refills++;
        if (expected_full) full_replacements++; else invalid_allocations++;
      end
      if (mem_rvalid_i && mem_rready_o) begin
        if (!pending || expected_hit || !refill_sent || transaction_beats >= 8 ||
            mem_rdata_i !== reference_beat((pending_addr/64)*64,transaction_beats))
          $fatal(1,"FAIL IC-013: unsolicited/corrupt/out-of-order beat");
        expected_refill[transaction_beats*64 +: 64] = mem_rdata_i;
        transaction_beats++; beat_count++; total_beats++;
      end
      if (install) begin
        if (!pending || expected_hit || !refill_sent || transaction_beats != 8 ||
            install_count != memory_request_count-1 || victim_way !== (selected_way == 1) ||
            refill_buffer !== expected_refill ||
            refill_buffer !== reference_line((pending_addr/64)*64))
          $fatal(1,"FAIL IC-013: premature/duplicate/corrupt/wrong-way install");
        ref_valid[pending_set][selected_way]=1;
        ref_base[pending_set][selected_way]=(pending_addr/64)*64;
        ref_data[pending_set][selected_way]=reference_line((pending_addr/64)*64);
        install_count++; total_installs++;
      end
      if (instr_rvalid_o) begin
        if (!pending || !lookup_seen || instr_rdata_o !== reference_word(pending_addr) ||
            (!expected_hit && (!refill_sent || transaction_beats != 8 || install_count != memory_request_count)) ||
            (expected_hit && refill_sent))
          $fatal(1,"FAIL IC-013: incorrect/unsolicited CPU response addr=%h",pending_addr);
        response_latency=cycle_count-accepted_cycle;
        if ((expected_hit && response_latency != 2) ||
            (!expected_hit && (response_latency < 10 || response_latency > 12)))
          $fatal(1,"FAIL IC-013: incorrect continuous-memory latency=%0d",response_latency);
        last_access[pending_set][selected_way]=request_count;
        if (phase_id == 1) begin
          bitmap_index=pending_set*2+selected_way;
          if (expected_hit || line_loaded[bitmap_index]) $fatal(1,"FAIL IC-013: duplicate capacity fill");
          line_loaded[bitmap_index]=1; capacity_lines++;
        end else if (phase_id == 2) begin
          bitmap_index=(pending_set*2+selected_way)*16+int'((pending_addr%64)/4);
          if (!expected_hit || words_checked[bitmap_index]) $fatal(1,"FAIL IC-013: duplicate/non-hit readback");
          words_checked[bitmap_index]=1; checked_words++;
        end else if (phase_id == 3 && step_id == 3) begin
          bitmap_index=pending_set*2+selected_way;
          if (!expected_full || selected_way != 1-run_id || plru_victims[bitmap_index])
            $fatal(1,"FAIL IC-013: victim coverage mismatch");
          plru_victims[bitmap_index]=1; checked_victims++;
        end
        pending=0; response_count++; total_responses++;
      end
      if (request_count != response_count+int'(pending) ||
          total_requests != total_responses+int'(pending))
        $fatal(1,"FAIL IC-013: request/response conservation");
    end
  end

  // Check all sets at settled falling edges, including non-selected sets.
  // This catches aliasing/corruption outside the line currently under test.
  always @(negedge clk_i) begin
    if (rst_ni) begin
      for (int s=0; s<64; s++) begin
        for (int w=0; w<2; w++) begin
          if (dut.icache_wrapper_inst.tag_array_inst.valid_sram[s][w] !== ref_valid[s][w])
            $fatal(1,"FAIL IC-013: valid mismatch set=%0d way=%0d",s,w);
          if (ref_valid[s][w] &&
              (dut.icache_wrapper_inst.tag_array_inst.tag_sram[s][w] !== (ref_base[s][w] >> 12) ||
               dut.icache_wrapper_inst.data_array_inst.sram[s][w] !== ref_data[s][w]))
            $fatal(1,"FAIL IC-013: retained tag/data corrupted set=%0d way=%0d",s,w);
        end
        // Recency commits at response; allow the existing PLRU update pipeline.
        if (!pending && (ref_valid[s][0] || ref_valid[s][1]) &&
            dut.icache_wrapper_inst.tag_array_inst.plru_sram[s] !== (last_access[s][0] > last_access[s][1]))
          $fatal(1,"FAIL IC-013: settled PLRU mismatch set=%0d",s);
      end
      if (pending && refill_sent && refill_buffer !== expected_refill)
        $fatal(1,"FAIL IC-013: settled refill buffer mismatch");
    end
  end

  task automatic fetch(input logic [31:0] address, input logic should_hit);
    int target;
    target=response_count+1;
    @(negedge clk_i);
    offered_addr=address; offered_hit=should_hit;
    instr_req_i=1; instr_addr_i=address[31:2];
    do @(posedge clk_i); while (instr_gnt_o !== 1'b1);
    @(negedge clk_i);
    instr_req_i=0; instr_addr_i=0;
    while (response_count < target) @(negedge clk_i);
  endtask
  task automatic reset_epoch;
    @(negedge clk_i);
    if (pending || memory_busy || mem_rvalid_i) $fatal(1,"FAIL IC-013: reset with unfinished transaction");
    rst_ni=0; instr_req_i=0; instr_addr_i=0;
    repeat (4) @(negedge clk_i);
    rst_ni=1;
  endtask
  task automatic check_drain;
    repeat (4) @(negedge clk_i);
    if (pending || memory_busy || mem_rvalid_i || instr_rvalid_o || mem_req_o || beat_stalled)
      $fatal(1,"FAIL IC-013: bus not drained");
  endtask
  task automatic export_coverage;
    int fd;
    fd=$fopen({output_dir,"/ic013_capacity_coverage.csv"},"w");
    if (!fd) $fatal(1,"FAIL IC-013: cannot write capacity coverage");
    $fdisplay(fd,"set,way,line_address,line_loaded,words_checked_hex");
    for (int s=0;s<64;s++)
      for (int w=0;w<2;w++)
        $fdisplay(fd,"%0d,%0d,%08h,%0b,%04h",s,w,line_address(s,w),
                  line_loaded[s*2+w],words_checked[(s*2+w)*16 +: 16]);
    $fclose(fd);
    fd=$fopen({output_dir,"/ic013_plru_coverage.csv"},"w");
    if (!fd) $fatal(1,"FAIL IC-013: cannot write PLRU coverage");
    $fdisplay(fd,"set,direction,expected_C_victim,victim_checked,subrun_passed");
    for (int s=0;s<64;s++)
      for (int d=0;d<2;d++)
        $fdisplay(fd,"%0d,%0d,%0d,%0b,%0b",s,d,1-d,plru_victims[s*2+1-d],subruns_checked[s*2+d]);
    $fclose(fd);
  endtask

  initial begin
    $timeformat(-9,2," ns",12);
    if ($value$plusargs("IC013_OUTPUT=%s",output_dir)) begin end
    if (!$value$plusargs("IC013_PREREQUISITES_OK=%d",prerequisite_ok) || prerequisite_ok != 1)
      $fatal(1,"FAIL IC-013: run the supplied script to verify regression/source prerequisites");
    reset_epoch();
    phase_id=1;
    $display("[IC-013] FILL_START base=%h sets=64 ways=2",BASE);
    for (int s=0;s<64;s++) begin
      active_set=s;
      fetch(line_address(s,0),0);
      fetch(line_address(s,1),0);
    end
    check_drain();
    if (capacity_lines != 128 || line_loaded !== {128{1'b1}} || request_count != 128 ||
        response_count != 128 || hit_count != 0 || miss_count != 128 ||
        memory_request_count != 128 || beat_count != 1024 || install_count != 128 ||
        invalid_allocations != 128 || full_replacements != 0)
      $fatal(1,"FAIL IC-013: capacity fill counts/coverage");
    $display("[IC-013] FILL_PASS lines=128 req=128 rsp=128 refill=128 beats=1024");

    // Deliberately no reset here: all 8192 data bytes must remain resident.
    phase_id=2;
    $display("[IC-013] READBACK_START no_reset=1 expected_words=2048");
    for (int group_id=0;group_id<2;group_id++)
      for (int s=0;s<64;s++) begin
        active_set=s;
        for (int w=0;w<16;w++) fetch(line_address(s,group_id)+32'(4*w),1);
      end
    check_drain();
    if (checked_words != 2048 || words_checked !== {2048{1'b1}} ||
        request_count != 2176 || response_count != 2176 || hit_count != 2048 || miss_count != 128 ||
        memory_request_count != 128 || beat_count != 1024 || install_count != 128)
      $fatal(1,"FAIL IC-013: capacity readback counts/coverage");
    capacity_passed=1;
    $display("[IC-013] CAPACITY_PASS bytes=8192 lines=128 words=2048 readback_hits=2048 new_refills=0");

    phase_id=3;
    for (int s=0;s<64;s++)
      for (int d=0;d<2;d++) begin
        active_set=s; run_id=d;
        reset_epoch();
        for (int k=0;k<7;k++) begin
          step_id=k;
          fetch(sequence_address(s,d,k),!(k == 0 || k == 1 || k == 3 || k == 6));
        end
        check_drain();
        if (request_count != 7 || response_count != 7 || hit_count != 3 || miss_count != 4 ||
            memory_request_count != 4 || beat_count != 32 || install_count != 4 ||
            invalid_allocations != 2 || full_replacements != 2 || !plru_victims[s*2+1-d])
          $fatal(1,"FAIL IC-013: PLRU subrun counts set=%0d direction=%0d",s,d);
        subruns_checked[s*2+d]=1; passed_subruns++;
        $display("[IC-013] PLRU_PASS set=%0d direction=%0d C_victim=%0d req=7 rsp=7 hit=3 miss=4 refill=4 beats=32",
                 s,d,1-d);
      end
    if (!capacity_passed || passed_subruns != 128 || checked_victims != 128 ||
        plru_victims !== {128{1'b1}} || subruns_checked !== {128{1'b1}} ||
        total_requests != 3072 || total_responses != 3072 || total_hits != 2432 ||
        total_misses != 640 || total_refills != 640 || total_beats != 5120 || total_installs != 640)
      $fatal(1,"FAIL IC-013: aggregate counts/coverage");
    export_coverage();
    test_passed=1;
    $display("[IC-013] PASS req=3072 rsp=3072 hit=2432 miss=640 refill=640 beats=5120 installs=640 lines=128 words=2048 victims=128 subruns=128");
    $finish;
  end
endmodule
