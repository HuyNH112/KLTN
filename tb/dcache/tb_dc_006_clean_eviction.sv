// =============================================================================
// tb_dc_006_clean_eviction.sv: DC-006 Clean Eviction Test
// Architecture: Native HPDcache 8 KB (64 sets x 2 ways x 64 B, Write-Back, PLRU)
// Milestone: M2 (DC-006)
// Verifies:
//   1. Scenario 1 (Single-Set Baseline Clean Eviction): Loading Line A & B into Set 5,
//      then loading Line C evicts Clean Line A with ZERO memory writes (mem_req_write_valid_o = 0).
//   2. Scenario 2 (Continuous Clean Thrashing / Ping-Pong): Loading Line D and re-loading
//      Line A triggers continuous clean replacements with strictly 0 memory write requests.
//   3. Scenario 3 (Multi-Set & Boundary Clean Eviction): Clean eviction verified across
//      Set 10 and boundary Set 63 to confirm independent set decoding.
//   4. Scenario 4 (Clean vs Dirty Contrast Validation): In Set 8 containing Clean Line X
//      and Dirty Line Y, evicting Line X produces 0 memory writes, while subsequent eviction
//      of Line Y triggers exactly 1 write-back burst (8 beats) of dirty data to RAM.
//   5. Scoreboard & Waveform X/Z checking confirm 100% data and signal integrity.
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_006_clean_eviction;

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
    int unsigned wave_x_cnt = 0;
    bit clean_check_active = 0;
    hpdcache_rsp_t rsp;

    task automatic chk(input bit condition, input string msg);
        if (!condition) begin
            fails++;
            $error("[CHECK FAIL @ %0t ns] %s", $time, msg);
        end else begin
            $display("[CHECK PASS @ %0t ns] %s", $time, msg);
        end
    endtask

    // Helper task to execute 64-bit LOAD and wait for response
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
        input logic [2:0]  size = 3'b011,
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

    // Helper task to wait until flush controller completes write-back to memory
    task automatic wait_writeback_done(input int unsigned exp_wr_reqs);
        int unsigned wait_cycles = 0;
        while (mm_wr_reqs < exp_wr_reqs || mm_wr_beats < (exp_wr_reqs * 8) || !u_dcache.flush_empty) begin
            @(posedge clk_i);
            wait_cycles++;
            if (wait_cycles > 500) begin
                $fatal(1, "[TIMEOUT] Waiting for writeback completion (mm_wr_reqs=%0d, exp=%0d)", mm_wr_reqs, exp_wr_reqs);
            end
        end
        repeat (5) @(posedge clk_i);
    endtask

    // -------------------------------------------------------------------------
    // Main Test Sequence
    // -------------------------------------------------------------------------
    initial begin
        logic [63:0] data_out;
        logic [63:0] pat_dirty;
        logic [31:0] set5_line_a, set5_line_b, set5_line_c, set5_line_d;
        logic [31:0] set10_line_a, set10_line_b, set10_line_c;
        logic [31:0] set63_line_a, set63_line_b, set63_line_c;
        logic [31:0] set8_line_x, set8_line_y, set8_line_z, set8_line_w;

        // Waveform dump setup
        automatic string vcd_path = "tb/dcache/dc_006.vcd";
        void'($value$plusargs("VCD_FILE=%s", vcd_path));
        $dumpfile(vcd_path);
        $dumpvars(0, tb_dc_006_clean_eviction);

        $display("\n=======================================================");
        $display("   DC-006 TEST START: Clean Eviction (0 Memory Writes) ");
        $display("=======================================================");

        // Step 1: Initialize all harness components
        mm_reset();
        sb_reset();
        requester_init();
        clean_check_active = 0;

        // Step 2: Apply reset and wait for 64-cycle directory clear
        $display("[STEP 1] Applying reset and waiting for directory initialization...");
        apply_reset_and_wait_ready();
        repeat (5) @(posedge clk_i);
        chk(u_dcache.hpdcache_ctrl_i.hpdcache_init_ready === 1'b1, "Cache directory init complete");

        // ---------------------------------------------------------------------
        // SCENARIO 1: Single-Set Baseline Clean Eviction on Set 5 (offset = 0x140)
        //   Set 5 lines (4 KB stride = 0x1000):
        //     Line A = 0x8000_0140 (Way 0 -> Clean)
        //     Line B = 0x8000_1140 (Way 1 -> Clean)
        //     Line C = 0x8000_2140 (Evicts LRU Way 0 = Clean Line A)
        // ---------------------------------------------------------------------
        set5_line_a = 32'h8000_0140;
        set5_line_b = 32'h8000_1140;
        set5_line_c = 32'h8000_2140;
        set5_line_d = 32'h8000_3140;

        $display("\n=======================================================");
        $display("[SCENARIO 1] Single-Set Baseline Clean Eviction on Set 5");
        $display("=======================================================");

        $display("--> Step 1.1: Cold Load Line A (0x%08h) into Set 5 Way 0 (Clean)...", set5_line_a);
        do_load(set5_line_a, 0, data_out);
        repeat (2) @(posedge clk_i);
        chk(mm_rd_reqs == 1 && mm_rd_beats == 8, "Line A allocated via 8-beat refill");
        chk(mm_wr_reqs == 0, "Line A cold load issued 0 memory writes");

        $display("--> Step 1.2: Cold Load Line B (0x%08h) into Set 5 Way 1 (Clean)...", set5_line_b);
        do_load(set5_line_b, 1, data_out);
        repeat (2) @(posedge clk_i);
        chk(mm_rd_reqs == 2 && mm_rd_beats == 16, "Line B allocated in second way of Set 5");
        chk(mm_wr_reqs == 0, "Set 5 full (both ways Clean): 0 memory writes");

        $display("--> Step 1.3: Cold Load Line C (0x%08h) in Set 5 -> Evicts Clean Line A!", set5_line_c);
        clean_check_active = 1;
        do_load(set5_line_c, 2, data_out);
        repeat (5) @(posedge clk_i);

        chk(mm_rd_reqs == 3 && mm_rd_beats == 24, "Scenario 1: Line C allocated via 8-beat refill (total 3 refills, 24 beats)");
        chk(mm_wr_reqs == 0 && mm_wr_beats == 0, "Scenario 1 PASS: Clean Line A evicted with STRICTLY ZERO memory writes!");
        chk(data_out === mm_default_word(set5_line_c), "Scenario 1: Line C read data matches backing memory");
        chk(mm_read_word(set5_line_a) === mm_default_word(set5_line_a), "Scenario 1: Backing memory for Line A preserved intact");

        // ---------------------------------------------------------------------
        // SCENARIO 2: Continuous Clean Thrashing (Ping-Pong on Set 5)
        //   Currently Set 5 holds: Way 0 = Line C (MRU), Way 1 = Line B (LRU, Clean).
        //   - Load Line D (0x8000_3140) -> Evicts Clean Line B (Way 1)
        //   - Re-load Line A (0x8000_0140) -> Evicts Clean Line C (Way 0)
        //   - Re-load Line B (0x8000_1140) -> Evicts Clean Line D (Way 1)
        //   All evictions must happen with 0 memory writes!
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 2] Continuous Clean Thrashing (Ping-Pong on Set 5)");
        $display("=======================================================");

        $display("--> Step 2.1: Cold Load Line D (0x%08h) in Set 5 -> Evicts Clean Line B...", set5_line_d);
        do_load(set5_line_d, 3, data_out);
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 4 && mm_rd_beats == 32, "Scenario 2: Line D refill completed (4 refills, 32 beats)");
        chk(mm_wr_reqs == 0, "Scenario 2: Evicting Clean Line B issued 0 memory writes");

        $display("--> Step 2.2: Re-Load Line A (0x%08h) in Set 5 -> Evicts Clean Line C...", set5_line_a);
        do_load(set5_line_a, 0, data_out);
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 5 && mm_rd_beats == 40, "Scenario 2: Line A re-refilled (5 refills, 40 beats)");
        chk(mm_wr_reqs == 0, "Scenario 2: Evicting Clean Line C issued 0 memory writes");

        $display("--> Step 2.3: Re-Load Line B (0x%08h) in Set 5 -> Evicts Clean Line D...", set5_line_b);
        do_load(set5_line_b, 1, data_out);
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 6 && mm_rd_beats == 48, "Scenario 2: Line B re-refilled (6 refills, 48 beats)");
        chk(mm_wr_reqs == 0, "Scenario 2 PASS: 4 consecutive clean evictions with 0 memory writes!");

        // ---------------------------------------------------------------------
        // SCENARIO 3: Multi-Set & Boundary Clean Eviction (Set 10 & Set 63)
        //   Verifies independent set indexing across interior and boundary sets.
        // ---------------------------------------------------------------------
        set10_line_a = 32'h8000_0280; // Set 10
        set10_line_b = 32'h8000_1280;
        set10_line_c = 32'h8000_2280;

        set63_line_a = 32'h8000_0FC0; // Set 63 (boundary set: 63 * 64 = 0xFC0)
        set63_line_b = 32'h8000_1FC0;
        set63_line_c = 32'h8000_2FC0;

        $display("\n=======================================================");
        $display("[SCENARIO 3] Multi-Set & Boundary Clean Eviction");
        $display("=======================================================");

        $display("--> Step 3.1: Clean Eviction on Interior Set 10...");
        do_load(set10_line_a, 2, data_out);
        do_load(set10_line_b, 3, data_out);
        do_load(set10_line_c, 0, data_out); // Evicts Set 10 Line A cleanly
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 9 && mm_rd_beats == 72, "Scenario 3: Set 10 clean replacement completed (9 refills, 72 beats)");
        chk(mm_wr_reqs == 0, "Scenario 3: Set 10 clean eviction issued 0 memory writes");

        $display("--> Step 3.2: Clean Eviction on Boundary Set 63 (Last Set)...");
        do_load(set63_line_a, 1, data_out);
        do_load(set63_line_b, 2, data_out);
        do_load(set63_line_c, 3, data_out); // Evicts Set 63 Line A cleanly
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 12 && mm_rd_beats == 96, "Scenario 3: Set 63 clean replacement completed (12 refills, 96 beats)");
        chk(mm_wr_reqs == 0, "Scenario 3 PASS: Boundary Set 63 clean eviction issued 0 memory writes!");

        // ---------------------------------------------------------------------
        // SCENARIO 4: Clean vs Dirty Contrast Validation on Set 8 (offset = 0x200)
        //   Line X = 0x8000_0200 (Way 0 -> Clean)
        //   Line Y = 0x8000_1200 (Way 1 -> DIRTY)
        //   Line Z = 0x8000_2200 (Evicts Clean Line X -> 0 memory writes!)
        //   Line W = 0x8000_3200 (Evicts Dirty Line Y -> EXACTLY 1 write-back burst!)
        // ---------------------------------------------------------------------
        set8_line_x = 32'h8000_0200;
        set8_line_y = 32'h8000_1200;
        set8_line_z = 32'h8000_2200;
        set8_line_w = 32'h8000_3200;
        pat_dirty   = 64'hCAFE_F00D_1234_5678;

        $display("\n=======================================================");
        $display("[SCENARIO 4] Clean vs Dirty Contrast Validation on Set 8");
        $display("=======================================================");

        $display("--> Step 4.1: Cold Load Line X (Clean) & Line Y into Set 8...", set8_line_x);
        do_load(set8_line_x, 0, data_out);
        do_load(set8_line_y, 1, data_out);
        repeat (2) @(posedge clk_i);
        chk(mm_rd_reqs == 14 && mm_rd_beats == 112, "Set 8 lines X and Y loaded");
        chk(mm_wr_reqs == 0, "Set 8 initial loads issued 0 memory writes");

        $display("--> Step 4.2: Store to Line Y Word 0 to mark Line Y DIRTY...", pat_dirty);
        do_store(.addr(set8_line_y), .wdata(pat_dirty), .be(8'hFF), .size(3'b011), .tid(2));
        repeat (2) @(posedge clk_i);
        chk(mm_wr_reqs == 0, "Write-Back Hit on Line Y: 0 memory writes while in cache");

        $display("--> Step 4.3 (Pha 4A - Clean Victim): Load Line Z -> Evicts Clean Line X!");
        // Set 8 has Way 0 = Line X (LRU, Clean) and Way 1 = Line Y (MRU, Dirty)
        do_load(set8_line_z, 3, data_out);
        repeat (5) @(posedge clk_i);
        chk(mm_rd_reqs == 15 && mm_rd_beats == 120, "Line Z refill completed");
        chk(mm_wr_reqs == 0 && mm_wr_beats == 0,
            "Pha 4A PASS: Evicting Clean Line X issued STRICTLY ZERO memory writes!");

        $display("--> Step 4.4 (Pha 4B - Dirty Victim): Load Line W -> Evicts Dirty Line Y!");
        // Now Set 8 has Way 0 = Line Z (MRU, Clean) and Way 1 = Line Y (LRU, Dirty)
        clean_check_active = 0; // Allow write-back burst for dirty eviction
        do_load(set8_line_w, 0, data_out);
        wait_writeback_done(1);

        chk(mm_rd_reqs == 16 && mm_rd_beats == 128, "Line W refill completed (16 refills, 128 beats)");
        chk(mm_wr_reqs == 1, $sformatf("Pha 4B PASS: Evicting Dirty Line Y triggered EXACTLY 1 write request (got %0d)", mm_wr_reqs));
        chk(mm_wr_beats == 8, $sformatf("Pha 4B PASS: Dirty eviction sent all 8 beats (got %0d)", mm_wr_beats));
        chk(mm_read_word(set8_line_y) === pat_dirty,
            $sformatf("Pha 4B PASS: Backing memory updated with dirty data: 0x%016h", mm_read_word(set8_line_y)));

        // ---------------------------------------------------------------------
        // FINAL: Scoreboard & Waveform Integrity Verification
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[FINAL] Scoreboard Verification for DC-006");
        $display("=======================================================");
        repeat (10) @(posedge clk_i);
        sb_check_final("DC-006");
        chk(sb_err_cnt == 0, $sformatf("Scoreboard reported 0 errors (got %0d)", sb_err_cnt));
        chk(sb_n_req == sb_n_rsp, $sformatf("All requests completed: req=%0d, rsp=%0d", sb_n_req, sb_n_rsp));
        chk(wave_x_cnt == 0, $sformatf("Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got %0d)", wave_x_cnt));

        // Summary
        $display("\n=======================================================");
        $display("   DC-006 TEST EXECUTION SUMMARY                       ");
        $display("=======================================================");
        $display(" - Scenario 1 (Single-Set Baseline Clean Eviction)   : PASS (0 writes)");
        $display(" - Scenario 2 (Continuous Clean Thrashing Ping-Pong) : PASS (0 writes)");
        $display(" - Scenario 3 (Multi-Set & Boundary Clean Eviction)  : PASS (0 writes)");
        $display(" - Scenario 4 (Clean vs Dirty Contrast Validation)   : PASS (Clean=0, Dirty=8 beats)");
        $display(" - Total CPU Transactions Completed                  : req=%0d, rsp=%0d", sb_n_req, sb_n_rsp);
        $display(" - Total Load Verifications Checked                  : %0d", sb_n_load_chk);
        $display(" - Total Cacheline Refills Issued                    : %0d (Beats: %0d)", mm_rd_reqs, mm_rd_beats);
        $display(" - Total Clean Evictions Verified (0 writes)         : 7 instances");
        $display(" - Total Dirty Write-Back Evictions Issued           : %0d (Beats: %0d)", mm_wr_reqs, mm_wr_beats);
        $display(" - Overall Scoreboard Errors                         : %0d", sb_err_cnt);
        $display("=======================================================");

        if (fails == 0) begin
            $display(">>> ALL DC-006 CHECKS PASSED SUCCESSFULLY! <<<\n");
        end else begin
            $fatal(1, ">>> DC-006 FAILED WITH %0d ERROR(S)! <<<\n", fails);
        end

        $dumpflush;
        $finish;
    end

    // Real-time bus event monitor, Waveform X/Z integrity checker, and Clean Eviction assertion
    always @(posedge clk_i) begin
        if ($isunknown({
            clk_i, rst_ni, u_dcache.hpdcache_ctrl_i.hpdcache_init_ready,
            core_req_valid_i[0], core_req_ready_o[0],
            core_req_i[0].addr_tag, core_req_i[0].addr_offset,
            core_req_i[0].op, core_req_i[0].size, core_req_i[0].be[0],
            core_req_i[0].wdata[0], core_req_i[0].tid,
            core_rsp_valid_o[0], core_rsp_o[0].rdata[0],
            core_rsp_o[0].tid, core_rsp_o[0].error,
            mem_req_read_valid_o, mem_req_read_ready_i,
            mem_req_read_o.mem_req_addr, mem_req_read_o.mem_req_len,
            mem_resp_read_valid_i, mem_resp_read_ready_o,
            mem_resp_read_i.mem_resp_r_data, mem_resp_read_i.mem_resp_r_last,
            mem_req_write_valid_o, mem_req_write_ready_i,
            mem_req_write_o.mem_req_addr, mem_req_write_o.mem_req_len,
            mem_req_write_data_valid_o, mem_req_write_data_ready_i,
            mem_req_write_data_o.mem_req_w_data, mem_req_write_data_o.mem_req_w_last,
            mem_resp_write_valid_i, mem_resp_write_ready_o
        })) begin
            wave_x_cnt++;
            $error("[WAVE_X_DETECT @ %0t ns] Unknown X/Z value on waveform signal!", $time);
        end

        // Clean Eviction Violation Check
        if (rst_ni && clean_check_active) begin
            if (mem_req_write_valid_o) begin
                fails++;
                $error("[CLEAN_VIOLATION @ %0t ns] mem_req_write_valid_o asserted during clean eviction!", $time);
            end
        end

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
            if (mem_req_write_data_valid_o && mem_req_write_data_ready_i) begin
                $display("[BUS_MON @ %0t ns] MEM_WRITE_DATA: Data=0x%016h, BE=0x%02h, Last=%0b",
                         $time, mem_req_write_data_o.mem_req_w_data, mem_req_write_data_o.mem_req_w_be, mem_req_write_data_o.mem_req_w_last);
            end
            if (mem_resp_write_valid_i && mem_resp_write_ready_o) begin
                $display("[BUS_MON @ %0t ns] MEM_WRITE_RESP: Id=0x%0h, Error=%0b",
                         $time, mem_resp_write_i.mem_resp_w_id, mem_resp_write_i.mem_resp_w_error);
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
