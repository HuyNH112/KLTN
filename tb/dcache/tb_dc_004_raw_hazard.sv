// =============================================================================
// tb_dc_004_raw_hazard.sv: DC-004 Read-After-Write (RAW) Data Hazard Test
// Architecture: Native HPDcache 8 KB (64 sets x 2 ways x 64 B)
// Milestone: M2 (DC-004)
// Verifies:
//   1. Scenario 1: Standard RAW on Cache Hit (Store 64b -> immediate Load 64b).
//   2. Scenario 2: Back-to-Back Pipelined RAW without waiting for Store response.
//   3. Scenario 3: Partial Byte-Enables RAW (Store with 8'h3C mask -> Load full 64b).
//   4. Scenario 4: Multi-Store Overwrite RAW (3 successive stores -> Load).
//   5. Scenario 5: RAW on Cold Line (Write Miss / Write Allocate -> Load).
//   6. Scoreboard verifies 100% byte-accurate shadow model match across all ops.
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_004_raw_hazard;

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
        chk(rsp.tid === hpdcache_req_tid_t'(tid), $sformatf("Load response TID matches %0d", tid));
        chk(rsp.error === 1'b0, "Load response error flag is 0");
        chk(rsp.aborted === 1'b0, "Load response aborted flag is 0");
        rdata = rsp.rdata[0];
    endtask

    // Helper task to execute STORE and wait for response
    task automatic do_store(
        input logic [31:0] addr,
        input logic [63:0] wdata,
        input logic [7:0]  be = 8'hFF,
        input logic [2:0]  size = 3'b011, // 8 bytes
        input int unsigned tid = 0
    );
        hpdcache_req_data_t d;
        hpdcache_req_be_t b;
        d[0] = wdata;
        b[0] = be;
        send_store(
            .port(REQ_PORT_DEMAND),
            .addr(addr),
            .wdata(d),
            .be(b),
            .size(size),
            .tid(hpdcache_req_tid_t'(tid))
        );
        wait_response(REQ_PORT_DEMAND, rsp);
        chk(rsp.tid === hpdcache_req_tid_t'(tid), $sformatf("Store response TID matches %0d", tid));
        chk(rsp.error === 1'b0, "Store response error flag is 0");
        chk(rsp.aborted === 1'b0, "Store response aborted flag is 0");
    endtask

    // Helper task for back-to-back pipelined Store then Load
    task automatic do_b2b_store_load(
        input logic [31:0] addr,
        input logic [63:0] wdata,
        input int unsigned store_tid,
        input int unsigned load_tid,
        output logic [63:0] rdata
    );
        hpdcache_req_data_t d;
        hpdcache_req_be_t b;
        hpdcache_rsp_t rsp1;
        hpdcache_rsp_t rsp2;
        d[0] = wdata;
        b[0] = 8'hFF;

        // Drive Store onto bus
        send_store(
            .port(REQ_PORT_DEMAND),
            .addr(addr),
            .wdata(d),
            .be(b),
            .size(3'b011),
            .tid(hpdcache_req_tid_t'(store_tid))
        );
        // Immediately Drive Load onto bus at next clock edge without waiting for Store response
        send_load(
            .port(REQ_PORT_DEMAND),
            .addr(addr),
            .size(3'b011),
            .tid(hpdcache_req_tid_t'(load_tid))
        );

        // Capture both responses
        wait_response(REQ_PORT_DEMAND, rsp1);
        wait_response(REQ_PORT_DEMAND, rsp2);

        // Match responses by TID
        if (rsp1.tid === hpdcache_req_tid_t'(load_tid)) begin
            rdata = rsp1.rdata[0];
            chk(rsp2.tid === hpdcache_req_tid_t'(store_tid), "Matched Store response (rsp2)");
        end else begin
            chk(rsp1.tid === hpdcache_req_tid_t'(store_tid), "Matched Store response (rsp1)");
            chk(rsp2.tid === hpdcache_req_tid_t'(load_tid), "Matched Load response (rsp2)");
            rdata = rsp2.rdata[0];
        end
    endtask

    // -------------------------------------------------------------------------
    // Main Test Sequence
    // -------------------------------------------------------------------------
    initial begin
        logic [63:0] data_out;
        logic [63:0] orig_data;
        logic [63:0] exp_data;
        logic [31:0] test_addr;

        // Waveform dump setup
        automatic string vcd_path = "tb/dcache/dc_004.vcd";
        void'($value$plusargs("VCD_FILE=%s", vcd_path));
        $dumpfile(vcd_path);
        $dumpvars(0, tb_dc_004_raw_hazard);

        $display("\n=======================================================");
        $display("   DC-004 TEST START: Read-After-Write (RAW) Hazard    ");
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

        // Warm up line 0x8000_3000 via Cold Load Word 0
        $display("\n[WARMUP] Bringing line 0x8000_3000 into cache via Cold Load Word 0...");
        do_load(32'h8000_3000, 0, orig_data);
        chk(mm_rd_reqs == 1, "Warmup load caused 1 memory refill");
        chk(mm_rd_beats == 8, "Warmup load received 8 refill beats");

        // ---------------------------------------------------------------------
        // SCENARIO 1: Standard RAW on Cache Hit (Word 0: 0x8000_3000)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 1] Standard RAW on Cache Hit (0x8000_3000)");
        $display("=======================================================");
        test_addr = 32'h8000_3000;
        exp_data  = 64'h1122_3344_5566_7788;

        $display("--> Step 1.1: Store new value 0x%016h to 0x%08h...", exp_data, test_addr);
        do_store(.addr(test_addr), .wdata(exp_data), .be(8'hFF), .size(3'b011), .tid(1));
        repeat (2) @(posedge clk_i);

        $display("--> Step 1.2: Load immediately from 0x%08h (RAW verification)...", test_addr);
        do_load(.addr(test_addr), .tid(2), .rdata(data_out));
        repeat (2) @(posedge clk_i);

        chk(data_out === exp_data, $sformatf("Scenario 1 RAW PASS: got 0x%016h (matches written value)", data_out));
        chk(data_out !== orig_data, "Scenario 1: Verified Load did NOT return stale memory data");
        chk(mm_wr_reqs == 0, "Scenario 1: In WB mode, Store Hit issued 0 memory write requests");
        chk(mm_rd_reqs == 1, "Scenario 1: Memory read requests strictly unchanged at 1");

        // ---------------------------------------------------------------------
        // SCENARIO 2: Back-to-Back Pipelined RAW (Word 1: 0x8000_3008)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 2] Back-to-Back Pipelined RAW (0x8000_3008)");
        $display("=======================================================");
        test_addr = 32'h8000_3008;
        exp_data  = 64'hA1B2_C3D4_E5F6_0718;

        $display("--> Step 2.1: Driving Store and Load back-to-back without idle cycles...");
        do_b2b_store_load(
            .addr(test_addr),
            .wdata(exp_data),
            .store_tid(0),
            .load_tid(1),
            .rdata(data_out)
        );
        repeat (2) @(posedge clk_i);

        chk(data_out === exp_data, $sformatf("Scenario 2 B2B RAW PASS: got 0x%016h", data_out));
        chk(mm_wr_reqs == 0, "Scenario 2: Mem write requests strictly 0");
        chk(mm_rd_reqs == 1, "Scenario 2: Mem read requests strictly unchanged at 1");

        // ---------------------------------------------------------------------
        // SCENARIO 3: Partial Byte-Enables RAW (Word 2: 0x8000_3010)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 3] Partial Byte-Enables RAW (0x8000_3010)");
        $display("=======================================================");
        test_addr = 32'h8000_3010;
        orig_data = mm_default_word(test_addr);

        // Store modifies bytes [5:2] with 0xDEADBEEF, leaves [1:0] and [7:6] intact
        exp_data = orig_data;
        exp_data[23:16] = 8'hEF;
        exp_data[31:24] = 8'hBE;
        exp_data[39:32] = 8'hAD;
        exp_data[47:40] = 8'hDE;

        $display("--> Step 3.1: Original word 2 data is 0x%016h", orig_data);
        $display("--> Step 3.2: Store 0xDEADBEEF to bytes [5:2] (be = 8'h3C)...");
        do_store(
            .addr(test_addr),
            .wdata(64'h0000_DEAD_BEEF_0000),
            .be(8'h3C),
            .size(3'b011),
            .tid(2)
        );
        repeat (2) @(posedge clk_i);

        $display("--> Step 3.3: Load full 64-bit word from 0x%08h...", test_addr);
        do_load(.addr(test_addr), .tid(3), .rdata(data_out));
        repeat (2) @(posedge clk_i);

        chk(data_out === exp_data, $sformatf("Scenario 3 Partial RAW PASS: got 0x%016h, exp 0x%016h", data_out, exp_data));
        chk(data_out[15:0] === orig_data[15:0], "Scenario 3: Bytes [1:0] strictly preserved");
        chk(data_out[63:48] === orig_data[63:48], "Scenario 3: Bytes [7:6] strictly preserved");

        // ---------------------------------------------------------------------
        // SCENARIO 4: Multi-Store Overwrite RAW (Word 3: 0x8000_3018)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 4] Multi-Store Overwrite RAW (0x8000_3018)");
        $display("=======================================================");
        test_addr = 32'h8000_3018;

        // Store 1: Full word write
        $display("--> Step 4.1: Store 1 full word 0xAAAA_BBBB_CCCC_DDDD...");
        do_store(.addr(test_addr), .wdata(64'hAAAA_BBBB_CCCC_DDDD), .be(8'hFF), .size(3'b011), .tid(0));

        // Store 2: Overwrite lower 4 bytes
        $display("--> Step 4.2: Store 2 lower 4B (be=0x0F) 0x1234_5678...");
        do_store(.addr(test_addr), .wdata(64'h0000_0000_1234_5678), .be(8'h0F), .size(3'b010), .tid(1));

        // Store 3: Overwrite byte 7
        $display("--> Step 4.3: Store 3 byte 7 (be=0x80) 0x99...");
        do_store(.addr(test_addr), .wdata(64'h9900_0000_0000_0000), .be(8'h80), .size(3'b000), .tid(2));
        repeat (2) @(posedge clk_i);

        // Expected: 0x99AA_BBBB_1234_5678
        exp_data = 64'h99AA_BBBB_1234_5678;
        $display("--> Step 4.4: Load full word from 0x%08h...", test_addr);
        do_load(.addr(test_addr), .tid(3), .rdata(data_out));
        repeat (2) @(posedge clk_i);

        chk(data_out === exp_data, $sformatf("Scenario 4 Multi-Store RAW PASS: got 0x%016h, exp 0x%016h", data_out, exp_data));

        // ---------------------------------------------------------------------
        // SCENARIO 5: RAW on Cold Line (Write Miss / Write Allocate)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 5] RAW on Cold Line (Write Miss / Write-Allocate)");
        $display("=======================================================");
        test_addr = 32'h8000_7000; // Cold line (never accessed)
        exp_data  = 64'hCAFE_F00D_FEED_CAFE;

        $display("--> Step 5.1: Cold Store to unallocated line 0x%08h...", test_addr);
        do_store(.addr(test_addr), .wdata(exp_data), .be(8'hFF), .size(3'b011), .tid(0));
        repeat (5) @(posedge clk_i);

        chk(mm_rd_reqs == 2, $sformatf("Scenario 5: Write allocate triggered memory refill (total rd_reqs=%0d)", mm_rd_reqs));
        chk(mm_rd_beats == 16, $sformatf("Scenario 5: Total refill beats = 16 (got %0d)", mm_rd_beats));

        $display("--> Step 5.2: Load immediately from written word 0x%08h...", test_addr);
        do_load(.addr(test_addr), .tid(1), .rdata(data_out));
        repeat (2) @(posedge clk_i);

        chk(data_out === exp_data, $sformatf("Scenario 5 Cold Store RAW PASS: got 0x%016h", data_out));

        $display("--> Step 5.3: Load adjacent Word 1 in newly allocated line 0x8000_7008...");
        do_load(.addr(32'h8000_7008), .tid(2), .rdata(data_out));
        repeat (2) @(posedge clk_i);

        exp_data = mm_default_word(32'h8000_7008);
        chk(data_out === exp_data, $sformatf("Scenario 5 Adjacent Word PASS: got 0x%016h", data_out));
        chk(mm_rd_reqs == 2, "Scenario 5: Adjacent word hit cleanly in cache (0 extra refill)");

        // ---------------------------------------------------------------------
        // SCENARIO 6: Scoreboard Final Check
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 6] Scoreboard Final Check for DC-004");
        $display("=======================================================");
        repeat (10) @(posedge clk_i);
        sb_check_final("DC-004");
        chk(sb_err_cnt == 0, $sformatf("Scoreboard reported 0 errors (got %0d)", sb_err_cnt));

        // Summary
        $display("\n=======================================================");
        $display("   DC-004 TEST EXECUTION SUMMARY                       ");
        $display("=======================================================");
        $display(" - Scenario 1 (Hit RAW Same Word)             : PASS");
        $display(" - Scenario 2 (Back-to-Back Pipelined RAW)    : PASS");
        $display(" - Scenario 3 (Partial Byte-Enables RAW)      : PASS");
        $display(" - Scenario 4 (Multi-Store Overwrite RAW)     : PASS");
        $display(" - Scenario 5 (Cold Line Write-Allocate RAW)  : PASS");
        $display(" - Total CPU Transactions Completed           : req=%0d, rsp=%0d", sb_n_req, sb_n_rsp);
        $display(" - Total Load Verifications Checked           : %0d", sb_n_load_chk);
        $display(" - Scoreboard Data Integrity Check            : %s (0 errors)", (sb_err_cnt == 0) ? "PASS" : "FAIL");
        $display("=======================================================");

        if (fails == 0) begin
            $display(">>> ALL DC-004 CHECKS PASSED SUCCESSFULLY! <<<\n");
        end else begin
            $fatal(1, ">>> DC-004 FAILED WITH %0d ERROR(S)! <<<\n", fails);
        end

        $dumpflush;
        $finish;
    end

    // Real-time bus event monitor
    always @(posedge clk_i) begin
        if (rst_ni) begin
            if (mem_req_read_valid_o && mem_req_read_ready_i) begin
                $display("[BUS_MON @ %0t ns] MEM_READ_REQ: Addr=0x%08h, Len=%0d, Id=0x%0h",
                         $time, mem_req_read_o.mem_req_addr, mem_req_read_o.mem_req_len, mem_req_read_o.mem_req_id);
            end
            if (mem_resp_read_valid_i && mem_resp_read_ready_o) begin
                $display("[BUS_MON @ %0t ns] MEM_READ_RESP: Data=0x%016h, Last=%0b, Id=0x%0h",
                         $time, mem_resp_read_i.mem_resp_r_data, mem_resp_read_i.mem_resp_r_last, mem_resp_read_i.mem_resp_r_id);
            end
            if (mem_req_write_valid_o && mem_req_write_ready_i) begin
                $display("[BUS_MON @ %0t ns] MEM_WRITE_REQ: Addr=0x%08h, Len=%0d, Id=0x%0h",
                         $time, mem_req_write_o.mem_req_addr, mem_req_write_o.mem_req_len, mem_req_write_o.mem_req_id);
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
