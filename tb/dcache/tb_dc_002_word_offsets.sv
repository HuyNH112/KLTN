// =============================================================================
// tb_dc_002_word_offsets.sv: DC-002 Cacheline Word Offsets Sweep Test
// Architecture: Native HPDcache 8 KB (64 sets x 2 ways x 64 B)
// Milestone: M2 (DC-002)
// Verifies:
//   1. Cold miss at word 0 initiates 8-beat 64-bit refill.
//   2. Forward sweep: All 7 subsequent words (offsets 0x08..0x38) hit 100%.
//   3. Non-zero offset cold miss (offset 0x28) initiates 8-beat refill.
//   4. Reverse sweep: All words hit without new memory transactions.
//   5. Scoreboard confirms 100% byte-accurate data match for all 16 accesses.
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_002_word_offsets;

    // 1. Clock Generation (100 MHz, 10 ns period)
    bit clk = 0;
    always #5 clk = ~clk;

    // 2. Include DUT Scaffold & Harness
    `include "dcache_native_dut.svh"
    `include "dcache_cfg_driver.svh"
    `include "dcache_requester_bfm.svh"
    `include "dcache_memory_model.svh"
    `include "dcache_scoreboard.svh"

    assign clk_i = clk;

    // Test Control & Counters
    int unsigned fails = 0;
    hpdcache_rsp_t rsp;

    task automatic chk(input bit condition, input string msg);
        if (!condition) begin
            fails++;
            $error("[CHECK FAIL @ %0t ns] %s", $time, msg);
        end else begin
            $display("[CHECK PASS @ %0t ns] %s", $time, msg);
        end
    endtask

    // Helper task to execute LOAD and wait for response
    task automatic do_load(
        input logic [31:0] addr,
        input int unsigned tid,
        output logic [63:0] rdata
    );
        send_load(
            .port(REQ_PORT_DEMAND),
            .addr(addr),
            .size(3'b011), // 8 bytes (64-bit)
            .tid(hpdcache_req_tid_t'(tid))
        );
        wait_response(REQ_PORT_DEMAND, rsp);
        chk(rsp.tid === hpdcache_req_tid_t'(tid), $sformatf("Response TID matches request TID %0d", tid));
        chk(rsp.error === 1'b0, "Response error flag is 0");
        chk(rsp.aborted === 1'b0, "Response aborted flag is 0");
        rdata = rsp.rdata[0];
    endtask

    // -------------------------------------------------------------------------
    // Main Test Sequence
    // -------------------------------------------------------------------------
    initial begin
        logic [63:0] data_out;
        logic [63:0] exp_data;
        logic [31:0] base_addr_a;
        logic [31:0] base_addr_b;
        logic [31:0] target_addr;

        // Waveform dump setup for Questa/GTKWave
        automatic string vcd_path = "tb/dcache/dc_002.vcd";
        void'($value$plusargs("VCD_FILE=%s", vcd_path));
        $dumpfile(vcd_path);
        $dumpvars(0, tb_dc_002_word_offsets);

        $display("\n=======================================================");
        $display("   DC-002 TEST START: Cacheline Word Offsets Sweep     ");
        $display("=======================================================");

        // Step 1: Initialize all harness components
        mm_reset();
        sb_reset();
        requester_init();

        // Step 2: Apply reset and wait for 64-cycle directory clear
        $display("[STEP 1] Applying reset and waiting for directory initialization...");
        apply_reset_and_wait_ready();
        repeat (5) @(posedge clk_i);
        chk(u_dcache.hpdcache_ctrl_i.hpdcache_init_ready === 1'b1, "Cache directory init complete");

        // ---------------------------------------------------------------------
        // PART 1: Line A (0x8000_2000) - Forward Sweep (0x00 -> 0x38)
        // ---------------------------------------------------------------------
        base_addr_a = 32'h8000_2000;
        $display("\n=======================================================");
        $display("[PART 1] Line A: 0x%08h forward sweep (offsets 0x00..0x38)", base_addr_a);
        $display("=======================================================");

        // Offset 0x00: Cold Miss
        $display("\n--> Accessing Word 0 (Offset 0x00): 0x%08h (Expect COLD MISS)...", base_addr_a);
        do_load(base_addr_a, 0, data_out);
        repeat (5) @(posedge clk_i);

        exp_data = mm_default_word(base_addr_a);
        chk(mm_rd_reqs == 1, $sformatf("Part 1 Cold Miss: Issued exactly 1 memory request (got %0d)", mm_rd_reqs));
        chk(mm_rd_beats == 8, $sformatf("Part 1 Cold Miss: Received exactly 8 refill beats (got %0d)", mm_rd_beats));
        chk(data_out === exp_data, $sformatf("Word 0 data match: got 0x%016h, exp 0x%016h", data_out, exp_data));

        // Offsets 0x08 .. 0x38: Sequential Warm Hits
        for (int w = 1; w < 8; w++) begin
            target_addr = base_addr_a + (w * 8);
            exp_data = mm_default_word(target_addr);
            $display("\n--> Accessing Word %0d (Offset 0x%02h): 0x%08h (Expect WARM HIT)...", w, w*8, target_addr);
            do_load(target_addr, w % 4, data_out);
            repeat (2) @(posedge clk_i);

            chk(mm_rd_reqs == 1, $sformatf("Word %0d: Mem read requests strictly unchanged at 1 (got %0d)", w, mm_rd_reqs));
            chk(mm_rd_beats == 8, $sformatf("Word %0d: Mem read beats strictly unchanged at 8 (got %0d)", w, mm_rd_beats));
            chk(data_out === exp_data, $sformatf("Word %0d data match: got 0x%016h, exp 0x%016h", w, data_out, exp_data));
        end

        // ---------------------------------------------------------------------
        // PART 2: Line B (0x8000_4400) - Non-zero start & Reverse Sweep
        // ---------------------------------------------------------------------
        base_addr_b = 32'h8000_4400;
        $display("\n=======================================================");
        $display("[PART 2] Line B: 0x%08h non-zero start (0x28) & reverse sweep", base_addr_b);
        $display("=======================================================");

        // Offset 0x28 (Word 5): Cold Miss starting at mid-line
        target_addr = base_addr_b + 32'h28;
        exp_data = mm_default_word(target_addr);
        $display("\n--> Accessing Word 5 (Offset 0x28): 0x%08h (Expect COLD MISS at mid-line)...", target_addr);
        do_load(target_addr, 0, data_out);
        repeat (5) @(posedge clk_i);

        chk(mm_rd_reqs == 2, $sformatf("Part 2 Cold Miss: Total memory requests = 2 (got %0d)", mm_rd_reqs));
        chk(mm_rd_beats == 16, $sformatf("Part 2 Cold Miss: Total refill beats = 16 (got %0d)", mm_rd_beats));
        chk(data_out === exp_data, $sformatf("Word 5 data match: got 0x%016h, exp 0x%016h", data_out, exp_data));

        // Reverse sweep: Words 7, 6, 4, 3, 2, 1, 0 (all must hit!)
        for (int w = 7; w >= 0; w--) begin
            if (w == 5) continue; // Already accessed
            target_addr = base_addr_b + (w * 8);
            exp_data = mm_default_word(target_addr);
            $display("\n--> Accessing Word %0d (Offset 0x%02h): 0x%08h (Expect WARM HIT in reverse)...", w, w*8, target_addr);
            do_load(target_addr, w % 4, data_out);
            repeat (2) @(posedge clk_i);

            chk(mm_rd_reqs == 2, $sformatf("Reverse Word %0d: Mem read requests strictly unchanged at 2 (got %0d)", w, mm_rd_reqs));
            chk(mm_rd_beats == 16, $sformatf("Reverse Word %0d: Mem read beats strictly unchanged at 16 (got %0d)", w, mm_rd_beats));
            chk(data_out === exp_data, $sformatf("Reverse Word %0d data match: got 0x%016h, exp 0x%016h", w, data_out, exp_data));
        end

        // ---------------------------------------------------------------------
        // PART 3: Scoreboard Final Accounting
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[PART 3] Scoreboard Final Check for DC-002");
        $display("=======================================================");
        repeat (10) @(posedge clk_i);
        sb_check_final("DC-002");
        chk(sb_err_cnt == 0, $sformatf("Scoreboard reported 0 errors (got %0d)", sb_err_cnt));
        chk(sb_n_req == 16 && sb_n_rsp == 16, $sformatf("All 16 requests completed: req=%0d, rsp=%0d", sb_n_req, sb_n_rsp));
        chk(sb_n_load_chk == 16, $sformatf("All 16 loads checked by shadow model: got %0d", sb_n_load_chk));

        // Summary
        $display("\n=======================================================");
        $display("   DC-002 TEST EXECUTION SUMMARY                       ");
        $display("=======================================================");
        $display(" - Line A Forward Sweep (Offsets 0x00..0x38) : PASS (1 Miss + 7 Hits)");
        $display(" - Line B Reverse Sweep (Non-zero start 0x28): PASS (1 Miss + 7 Hits)");
        $display(" - Total Cacheline Refills Issued            : %0d (Expected: 2)", mm_rd_reqs);
        $display(" - Total Refill Beats Received               : %0d (Expected: 16)", mm_rd_beats);
        $display(" - Total Load Transactions Verified          : %0d / 16", sb_n_load_chk);
        $display(" - Overall Scoreboard Errors                 : %0d", sb_err_cnt);
        $display("=======================================================");

        if (fails == 0) begin
            $display(">>> ALL DC-002 CHECKS PASSED SUCCESSFULLY! <<<\n");
        end else begin
            $fatal(1, ">>> DC-002 FAILED WITH %0d ERROR(S)! <<<\n", fails);
        end

        $dumpflush;
        $finish;
    end

    // Real-time bus event monitor
    always @(posedge clk_i) begin
        if (rst_ni) begin
            if (mem_req_read_valid_o && mem_req_read_ready_i) begin
                $display("[BUS_MON @ %0t ns] MEM_READ_REQ: Addr=0x%08h, Len=%0d (8 beats), Id=0x%0h",
                         $time, mem_req_read_o.mem_req_addr, mem_req_read_o.mem_req_len, mem_req_read_o.mem_req_id);
            end
            if (mem_resp_read_valid_i && mem_resp_read_ready_o) begin
                $display("[BUS_MON @ %0t ns] MEM_READ_RESP: Data=0x%016h, Last=%0b, Id=0x%0h",
                         $time, mem_resp_read_i.mem_resp_r_data, mem_resp_read_i.mem_resp_r_last, mem_resp_read_i.mem_resp_r_id);
            end
            if (core_rsp_valid_o[REQ_PORT_DEMAND]) begin
                $display("[BUS_MON @ %0t ns] CORE_RSP: Port=0, TID=%0d, Data=0x%016h",
                         $time, core_rsp_o[REQ_PORT_DEMAND].tid, core_rsp_o[REQ_PORT_DEMAND].rdata[0]);
            end
        end
    end

    // Watchdog Timeout (300 us)
    initial begin
        #300us;
        $fatal(1, "[WATCHDOG TIMEOUT] Simulation exceeded 300 us limit!");
    end

endmodule
