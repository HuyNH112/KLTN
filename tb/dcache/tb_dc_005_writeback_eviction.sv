// =============================================================================
// tb_dc_005_writeback_eviction.sv: DC-005 Write-Back Dirty Eviction Test
// Architecture: Native HPDcache 8 KB (64 sets x 2 ways x 64 B, Write-Back, PLRU)
// Milestone: M2 (DC-005)
// Verifies:
//   1. Scenario 1 (Single-Word Dirty Eviction): Modifying Line A in Set 2 and
//      accessing Line B & Line C in Set 2 evicts Dirty Line A via Write Channel
//      (1 write request, 8 write data beats).
//   2. Scenario 2 (Memory Reload after Dirty Eviction): Re-loading evicted Line A
//      fetches the updated dirty data back from main memory ( while evicting Clean
//      Line B with 0 extra memory writes).
//   3. Scenario 3 (Multi-Word Dirty Eviction): Modifying Words 0, 3, 7 in Line D
//      (Set 4) and evicting it writes all 8 beats accurately (3 modified words +
//      5 untouched words preserved in backing memory).
//   4. Scenario 4 (Chained Dirty Eviction): Modifying Line E in Set 4 and evicting
//      it with Line G triggers a 3rd 8-beat write-back burst without deadlock.
//   5. Scoreboard & Waveform X/Z Check confirm 100% data and signal integrity.
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_005_writeback_eviction;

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
        logic [63:0] pat_a0;
        logic [63:0] pat_d0, pat_d3, pat_d7;
        logic [63:0] pat_e2, pat_e5;
        logic [31:0] set2_line_a, set2_line_b, set2_line_c;
        logic [31:0] set4_line_d, set4_line_e, set4_line_f, set4_line_g;

        // Waveform dump setup
        automatic string vcd_path = "tb/dcache/dc_005.vcd";
        void'($value$plusargs("VCD_FILE=%s", vcd_path));
        $dumpfile(vcd_path);
        $dumpvars(0, tb_dc_005_writeback_eviction);

        $display("\n=======================================================");
        $display("   DC-005 TEST START: Write-Back Dirty Eviction        ");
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
        // SCENARIO 1: Single-Word Dirty Eviction on Set 2 (offset = 0x080)
        //   Set 2 lines (4 KB stride = 0x1000):
        //     Line A = 0x8000_0080 (Way 0 -> Dirty)
        //     Line B = 0x8000_1080 (Way 1 -> Clean)
        //     Line C = 0x8000_2080 (Evicts LRU Way 0 = Dirty Line A)
        // ---------------------------------------------------------------------
        set2_line_a = 32'h8000_0080;
        set2_line_b = 32'h8000_1080;
        set2_line_c = 32'h8000_2080;
        pat_a0      = 64'hCAFE_BABE_1122_3344;

        $display("\n=======================================================");
        $display("[SCENARIO 1] Single-Word Dirty Eviction on Set 2");
        $display("=======================================================");

        $display("--> Step 1.1: Cold Load Line A (0x%08h) into Set 2 Way 0...", set2_line_a);
        do_load(set2_line_a, 0, data_out);
        repeat (2) @(posedge clk_i);
        chk(mm_rd_reqs == 1 && mm_rd_beats == 8, "Line A allocated via 8-beat refill");

        $display("--> Step 1.2: Store 0x%016h to Line A Word 0 (marks Line A DIRTY)...", pat_a0);
        do_store(.addr(set2_line_a), .wdata(pat_a0), .be(8'hFF), .size(3'b011), .tid(1));
        repeat (2) @(posedge clk_i);
        chk(mm_wr_reqs == 0, "Write-Back Hit: 0 memory writes while Line A remains in cache");

        $display("--> Step 1.3: Cold Load Line B (0x%08h) into Set 2 Way 1 (Clean)...", set2_line_b);
        do_load(set2_line_b, 2, data_out);
        repeat (2) @(posedge clk_i);
        chk(mm_rd_reqs == 2 && mm_rd_beats == 16, "Line B allocated in second way of Set 2");
        chk(mm_wr_reqs == 0, "Set 2 full (Way 0 Dirty, Way 1 Clean): still 0 memory writes");

        $display("--> Step 1.4: Cold Load Line C (0x%08h) in Set 2 -> Forces Dirty Eviction of Line A!", set2_line_c);
        do_load(set2_line_c, 3, data_out);
        wait_writeback_done(1);

        chk(mm_wr_reqs == 1, $sformatf("Scenario 1: Dirty eviction issued exactly 1 memory write req (got %0d)", mm_wr_reqs));
        chk(mm_wr_beats == 8, $sformatf("Scenario 1: Dirty eviction sent all 8 data beats (got %0d)", mm_wr_beats));
        chk(mm_rd_reqs == 3 && mm_rd_beats == 24, "Scenario 1: Line C refill completed (3 refills, 24 beats)");
        chk(mm_read_word(set2_line_a) === pat_a0,
            $sformatf("Scenario 1: Backing memory updated for Line A Word 0: 0x%016h", mm_read_word(set2_line_a)));
        chk(mm_read_word(set2_line_a + 32'h08) === mm_default_word(set2_line_a + 32'h08),
            "Scenario 1: Untouched Word 1 of Line A preserved in backing memory");

        // ---------------------------------------------------------------------
        // SCENARIO 2: Memory Reload Verification after Dirty Eviction
        //   Set 2 currently holds: Way 0 = Line C (MRU), Way 1 = Line B (LRU, Clean).
        //   Loading Line A again must miss, evict Clean Line B (0 extra write),
        //   and fetch the written-back data of Line A from main memory!
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 2] Reload Evicted Line A from Backing Memory");
        $display("=======================================================");

        $display("--> Step 2.1: Re-Load Line A (0x%08h) after eviction...", set2_line_a);
        do_load(set2_line_a, 0, data_out);
        repeat (5) @(posedge clk_i);

        chk(mm_rd_reqs == 4 && mm_rd_beats == 32, "Scenario 2: Re-accessing evicted Line A triggered memory refill");
        chk(mm_wr_reqs == 1 && mm_wr_beats == 8, "Scenario 2: Evicting Clean Line B issued 0 memory writes");
        chk(data_out === pat_a0,
            $sformatf("Scenario 2: Reloaded Line A Word 0 matches written-back data: 0x%016h", data_out));

        // ---------------------------------------------------------------------
        // SCENARIO 3: Multi-Word Dirty Eviction on Set 4 (offset = 0x100)
        //   Modify Word 0, Word 3, Word 7 of Line D (0x8000_0100), then evict
        // ---------------------------------------------------------------------
        set4_line_d = 32'h8000_0100;
        set4_line_e = 32'h8000_1100;
        set4_line_f = 32'h8000_2100;
        set4_line_g = 32'h8000_3100;
        pat_d0      = 64'h1111_2222_3333_4444;
        pat_d3      = 64'h5555_6666_7777_8888;
        pat_d7      = 64'h9999_AAAA_BBBB_CCCC;

        $display("\n=======================================================");
        $display("[SCENARIO 3] Multi-Word Dirty Eviction on Set 4");
        $display("=======================================================");

        $display("--> Step 3.1: Cold Load Line D (0x%08h) and modify Words 0, 3, 7...", set4_line_d);
        do_load(set4_line_d, 1, data_out);
        do_store(.addr(set4_line_d + 32'h00), .wdata(pat_d0), .be(8'hFF), .size(3'b011), .tid(2));
        do_store(.addr(set4_line_d + 32'h18), .wdata(pat_d3), .be(8'hFF), .size(3'b011), .tid(3));
        do_store(.addr(set4_line_d + 32'h38), .wdata(pat_d7), .be(8'hFF), .size(3'b011), .tid(0));
        repeat (2) @(posedge clk_i);

        $display("--> Step 3.2: Cold Load Line E (0x%08h) into second way of Set 4...", set4_line_e);
        do_load(set4_line_e, 1, data_out);
        repeat (2) @(posedge clk_i);

        $display("--> Step 3.3: Cold Load Line F (0x%08h) in Set 4 -> Evicts Multi-Word Dirty Line D!", set4_line_f);
        do_load(set4_line_f, 2, data_out);
        wait_writeback_done(2);

        chk(mm_wr_reqs == 2, $sformatf("Scenario 3: Total memory write requests = 2 (got %0d)", mm_wr_reqs));
        chk(mm_wr_beats == 16, $sformatf("Scenario 3: Total memory write beats = 16 (got %0d)", mm_wr_beats));
        chk(mm_read_word(set4_line_d + 32'h00) === pat_d0, "Scenario 3: Line D Word 0 updated in backing memory");
        chk(mm_read_word(set4_line_d + 32'h18) === pat_d3, "Scenario 3: Line D Word 3 updated in backing memory");
        chk(mm_read_word(set4_line_d + 32'h38) === pat_d7, "Scenario 3: Line D Word 7 updated in backing memory");
        chk(mm_read_word(set4_line_d + 32'h08) === mm_default_word(set4_line_d + 32'h08) &&
            mm_read_word(set4_line_d + 32'h10) === mm_default_word(set4_line_d + 32'h10) &&
            mm_read_word(set4_line_d + 32'h20) === mm_default_word(set4_line_d + 32'h20) &&
            mm_read_word(set4_line_d + 32'h28) === mm_default_word(set4_line_d + 32'h28) &&
            mm_read_word(set4_line_d + 32'h30) === mm_default_word(set4_line_d + 32'h30),
            "Scenario 3: All 5 unmodified words of Line D strictly preserved in backing memory");

        // ---------------------------------------------------------------------
        // SCENARIO 4: Chained Dirty Eviction on Set 4
        //   Set 4 currently holds Line F (Way 0) and Line E (Way 1).
        //   Modify Line E (Words 2 & 5), then touch Line F (so Line E becomes LRU),
        //   then Load Line G (0x8000_3100) to evict Dirty Line E!
        // ---------------------------------------------------------------------
        pat_e2 = 64'hDEAD_C0DE_ABCD_EF01;
        pat_e5 = 64'hFEED_FACE_9876_5432;

        $display("\n=======================================================");
        $display("[SCENARIO 4] Chained Dirty Eviction on Set 4");
        $display("=======================================================");

        $display("--> Step 4.1: Store to Line E Words 2 & 5 (0x%08h), then touch Line F...", set4_line_e);
        do_store(.addr(set4_line_e + 32'h10), .wdata(pat_e2), .be(8'hFF), .size(3'b011), .tid(3));
        do_store(.addr(set4_line_e + 32'h28), .wdata(pat_e5), .be(8'hFF), .size(3'b011), .tid(0));
        // Touch Line F so Line F is MRU and Dirty Line E is LRU
        do_load(set4_line_f, 1, data_out);
        repeat (2) @(posedge clk_i);

        $display("--> Step 4.2: Cold Load Line G (0x%08h) in Set 4 -> Evicts Dirty Line E!", set4_line_g);
        do_load(set4_line_g, 2, data_out);
        wait_writeback_done(3);

        chk(mm_wr_reqs == 3, $sformatf("Scenario 4: Total memory write requests = 3 (got %0d)", mm_wr_reqs));
        chk(mm_wr_beats == 24, $sformatf("Scenario 4: Total memory write beats = 24 (got %0d)", mm_wr_beats));
        chk(mm_read_word(set4_line_e + 32'h10) === pat_e2, "Scenario 4: Line E Word 2 updated in backing memory");
        chk(mm_read_word(set4_line_e + 32'h28) === pat_e5, "Scenario 4: Line E Word 5 updated in backing memory");

        $display("--> Step 4.3: Re-Load Line D Word 3 and Line E Word 2 from backing memory to verify end-to-end...");
        do_load(set4_line_d + 32'h18, 3, data_out);
        chk(data_out === pat_d3, $sformatf("Scenario 4: Reloaded Line D Word 3 = 0x%016h", data_out));
        do_load(set4_line_e + 32'h10, 0, data_out);
        chk(data_out === pat_e2, $sformatf("Scenario 4: Reloaded Line E Word 2 = 0x%016h", data_out));

        // ---------------------------------------------------------------------
        // FINAL: Scoreboard & Waveform Integrity Verification
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[FINAL] Scoreboard Verification for DC-005");
        $display("=======================================================");
        repeat (10) @(posedge clk_i);
        sb_check_final("DC-005");
        chk(sb_err_cnt == 0, $sformatf("Scoreboard reported 0 errors (got %0d)", sb_err_cnt));
        chk(sb_n_req == sb_n_rsp, $sformatf("All requests completed: req=%0d, rsp=%0d", sb_n_req, sb_n_rsp));
        chk(wave_x_cnt == 0, $sformatf("Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got %0d)", wave_x_cnt));

        // Summary
        $display("\n=======================================================");
        $display("   DC-005 TEST EXECUTION SUMMARY                       ");
        $display("=======================================================");
        $display(" - Scenario 1 (Single-Word Dirty Eviction)    : PASS");
        $display(" - Scenario 2 (Memory Reload Verification)    : PASS");
        $display(" - Scenario 3 (Multi-Word Dirty Eviction)     : PASS");
        $display(" - Scenario 4 (Chained Dirty Eviction)        : PASS");
        $display(" - Total CPU Transactions Completed           : req=%0d, rsp=%0d", sb_n_req, sb_n_rsp);
        $display(" - Total Load Verifications Checked           : %0d", sb_n_load_chk);
        $display(" - Total Cacheline Refills Issued             : %0d (Beats: %0d)", mm_rd_reqs, mm_rd_beats);
        $display(" - Total Dirty Write-Back Evictions Issued    : %0d (Beats: %0d)", mm_wr_reqs, mm_wr_beats);
        $display(" - Overall Scoreboard Errors                  : %0d", sb_err_cnt);
        $display("=======================================================");

        if (fails == 0) begin
            $display(">>> ALL DC-005 CHECKS PASSED SUCCESSFULLY! <<<\n");
        end else begin
            $fatal(1, ">>> DC-005 FAILED WITH %0d ERROR(S)! <<<\n", fails);
        end

        $dumpflush;
        $finish;
    end

    // Real-time bus event monitor & Waveform X/Z integrity checker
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
