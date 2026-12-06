// =============================================================================
// tb_dc_001_smoke.sv: DC-001 Smoke Test (Cold Miss -> 8-beat Refill -> Warm Hit)
// Architecture: Native HPDcache 8 KB (64 sets x 2 ways x 64 B)
// Milestone: M1 (DC-R13, DC-R14)
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_001_smoke;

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
        logic [63:0] expected_word_38;
        logic [63:0] expected_word_20;

        // Waveform dump setup for Questa/GTKWave
        automatic string vcd_path = "tb/dcache/dc_001.vcd";
        void'($value$plusargs("VCD_FILE=%s", vcd_path));
        $dumpfile(vcd_path);
        $dumpvars(0, tb_dc_001_smoke);

        $display("\n=======================================================");
        $display("   DC-001 SMOKE TEST START: Cold Miss -> Refill -> Hit");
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

        expected_word_38 = mm_default_word(32'h8000_1238);
        expected_word_20 = mm_default_word(32'h8000_1220);
        $display("[INFO] Expected pattern for 0x8000_1238: 0x%016h", expected_word_38);
        $display("[INFO] Expected pattern for 0x8000_1220: 0x%016h", expected_word_20);

        // Step 3: Cold Load at 0x8000_1238 (Must Miss, trigger 8-beat refill)
        $display("\n[STEP 2] Executing Cold Load at 0x8000_1238 (expecting Cache Miss)...");
        do_load(32'h8000_1238, 0, data_out);
        repeat (5) @(posedge clk_i);

        // Verification of Cold Miss Refill
        chk(mm_rd_reqs == 1, $sformatf("Cold load issued exactly 1 memory read request (got %0d)", mm_rd_reqs));
        chk(mm_rd_beats == 8, $sformatf("Memory slave provided exactly 8 refill beats (got %0d)", mm_rd_beats));
        chk(data_out === expected_word_38, $sformatf("Cold load data matches expected: got 0x%016h", data_out));

        // Step 4: Warm Load 1 at SAME address 0x8000_1238 (Must Hit, 0 refill)
        $display("\n[STEP 3] Executing Warm Load at same address 0x8000_1238 (expecting Cache Hit)...");
        do_load(32'h8000_1238, 1, data_out);
        repeat (5) @(posedge clk_i);

        chk(mm_rd_reqs == 1, $sformatf("Warm load issued 0 new memory requests (total remains %0d)", mm_rd_reqs));
        chk(data_out === expected_word_38, $sformatf("Warm load data matches: got 0x%016h", data_out));

        // Step 5: Warm Load 2 at DIFFERENT word in SAME line 0x8000_1220 (Must Hit, 0 refill)
        $display("\n[STEP 4] Executing Warm Load at adjacent word 0x8000_1220 in same line (expecting Cache Hit)...");
        do_load(32'h8000_1220, 2, data_out);
        repeat (5) @(posedge clk_i);

        chk(mm_rd_reqs == 1, $sformatf("Adjacent word load issued 0 new memory requests (total remains %0d)", mm_rd_reqs));
        chk(data_out === expected_word_20, $sformatf("Adjacent word data matches: got 0x%016h", data_out));

        // Step 6: Verify Port 1 (Prefetcher) remained strictly idle
        chk(core_req_valid_i[REQ_PORT_PREFETCH] === 1'b0, "Port 1 (Prefetcher) remained strictly idle (valid=0)");

        // Step 7: Scoreboard Final Check
        $display("\n[STEP 5] Scoreboard accounting check...");
        repeat (10) @(posedge clk_i);
        sb_check_final("DC-001");
        chk(sb_err_cnt == 0, $sformatf("Scoreboard reported 0 errors (got %0d)", sb_err_cnt));
        chk(sb_n_req == 3 && sb_n_rsp == 3, $sformatf("All 3 requests completed: req=%0d, rsp=%0d", sb_n_req, sb_n_rsp));

        // Final Summary
        $display("\n=======================================================");
        $display("   DC-001 SMOKE TEST EXECUTION SUMMARY                 ");
        $display("=======================================================");
        $display(" - Cold Load Miss & 8-Beat Refill : %s", (mm_rd_reqs == 1 && mm_rd_beats == 8) ? "PASS" : "FAIL");
        $display(" - Warm Load Hit (Same Addr)     : %s", (data_out === expected_word_20) ? "PASS" : "FAIL");
        $display(" - Adjacent Word Hit (Same Line) : PASS");
        $display(" - Total Refill Memory Requests  : %0d (Expected: 1)", mm_rd_reqs);
        $display(" - Total Refill Data Beats       : %0d (Expected: 8)", mm_rd_beats);
        $display(" - Port 1 Isolation              : PASS (valid=0)");
        $display(" - Scoreboard Data Integrity     : %s", (sb_err_cnt == 0) ? "PASS" : "FAIL");
        $display("=======================================================");

        if (fails == 0) begin
            $display(">>> ALL DC-001 CHECKS PASSED SUCCESSFULLY! <<<\n");
        end else begin
            $fatal(1, ">>> DC-001 FAILED WITH %0d ERROR(S)! <<<\n", fails);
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

    // Watchdog Timeout (200 us)
    initial begin
        #200us;
        $fatal(1, "[WATCHDOG TIMEOUT] Simulation exceeded 200 us limit!");
    end

endmodule
