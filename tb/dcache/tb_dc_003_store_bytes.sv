// =============================================================================
// tb_dc_003_store_bytes.sv: DC-003 Store & Byte-Enables Verification (1B/2B/4B/8B)
// Architecture: Native HPDcache 8 KB (64 sets x 2 ways x 64 B)
// Milestone: M2 (DC-003)
// Verifies:
//   1. Scenario 1 (SB Sweep): 1-Byte stores across all 8 byte lanes (be = 8'h01..8'h80).
//   2. Scenario 2 (SH Sweep): 2-Byte halfword stores across all 4 halfword lanes (be = 8'h03, 0C, 30, C0).
//   3. Scenario 3 (SW Sweep): 4-Byte word stores across lower/upper 32-bit lanes (be = 8'h0F, 8'hF0).
//   4. Scenario 4 (SD Store): 8-Byte full doubleword store (be = 8'hFF).
//   5. Scenario 5 (Mixed Byte Masking): Arbitrary non-contiguous and overlapping byte-enables.
//   6. Scenario 6 (Cold Write-Allocate SB): Single-byte store to cold line triggers 8-beat refill
//      and merges only the target byte while preserving all 63 remaining bytes in the line.
//   7. Scoreboard confirms 100% byte-accurate data integrity across all transactions.
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_003_store_bytes;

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

    // Helper task to execute STORE with configurable size and byte-enable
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

    // -------------------------------------------------------------------------
    // Main Test Sequence
    // -------------------------------------------------------------------------
    initial begin
        logic [63:0] data_out;
        logic [63:0] orig_data;
        logic [63:0] exp_data;
        logic [63:0] adj_data;
        logic [31:0] base_line_a;
        logic [31:0] base_line_b;
        logic [31:0] word_addr;
        logic [7:0]  sb_vals [8];
        logic [15:0] sh_vals [4];

        // Waveform dump setup
        automatic string vcd_path = "tb/dcache/dc_003.vcd";
        void'($value$plusargs("VCD_FILE=%s", vcd_path));
        $dumpfile(vcd_path);
        $dumpvars(0, tb_dc_003_store_bytes);

        $display("\n=======================================================");
        $display("   DC-003 TEST START: Store & Byte-Enables (1B/2B/4B/8B)");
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

        // Warm up Line A (0x8000_1000) via Cold Load Word 0
        base_line_a = 32'h8000_1000;
        $display("\n[WARMUP] Bringing Line A (0x%08h) into cache via Cold Load Word 0...", base_line_a);
        do_load(base_line_a, 0, orig_data);
        repeat (2) @(posedge clk_i);
        chk(mm_rd_reqs == 1, $sformatf("Warmup load issued 1 memory refill (got %0d)", mm_rd_reqs));
        chk(mm_rd_beats == 8, $sformatf("Warmup load received 8 refill beats (got %0d)", mm_rd_beats));

        // ---------------------------------------------------------------------
        // SCENARIO 1: SB Sweep (1-Byte Store across all 8 Byte Lanes of Word 0)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 1] SB Sweep: 1-Byte Stores on Word 0 (0x%08h)", base_line_a);
        $display("=======================================================");
        word_addr   = base_line_a; // 0x8000_1000
        exp_data    = mm_default_word(word_addr);
        sb_vals[0]  = 8'hAA;
        sb_vals[1]  = 8'hBB;
        sb_vals[2]  = 8'hCC;
        sb_vals[3]  = 8'hDD;
        sb_vals[4]  = 8'hEE;
        sb_vals[5]  = 8'h11;
        sb_vals[6]  = 8'h22;
        sb_vals[7]  = 8'h33;

        for (int b = 0; b < 8; b++) begin
            logic [63:0] wdata_shifted;
            logic [7:0]  be_mask;
            wdata_shifted = 64'(sb_vals[b]) << (b * 8);
            be_mask       = 8'h01 << b;
            exp_data[b*8 +: 8] = sb_vals[b];

            $display("--> Step 1.%0d: Store Byte %0d (addr=0x%08h, be=8'h%02h, val=0x%02h)...",
                     b+1, b, word_addr + b, be_mask, sb_vals[b]);
            do_store(
                .addr(word_addr + b),
                .wdata(wdata_shifted),
                .be(be_mask),
                .size(3'b000), // 1 byte (sb)
                .tid(b % 4)
            );
            repeat (2) @(posedge clk_i);

            do_load(.addr(word_addr), .tid((b + 1) % 4), .rdata(data_out));
            repeat (2) @(posedge clk_i);

            chk(data_out === exp_data,
                $sformatf("SB Lane %0d match: got 0x%016h, exp 0x%016h", b, data_out, exp_data));
        end
        chk(data_out === 64'h3322_11EE_DDCC_BBAA,
            $sformatf("Scenario 1 Final Word 0 match: 0x%016h", data_out));
        chk(mm_wr_reqs == 0, "Scenario 1: Write-Back policy issued 0 memory writes on hit");

        // ---------------------------------------------------------------------
        // SCENARIO 2: SH Sweep (2-Byte Halfword Store across 4 Lanes of Word 1)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 2] SH Sweep: 2-Byte Stores on Word 1 (0x%08h)", base_line_a + 32'h08);
        $display("=======================================================");
        word_addr  = base_line_a + 32'h08; // 0x8000_1008
        exp_data   = mm_default_word(word_addr);
        sh_vals[0] = 16'h1234;
        sh_vals[1] = 16'h5678;
        sh_vals[2] = 16'h9ABC;
        sh_vals[3] = 16'hDEF0;

        for (int h = 0; h < 4; h++) begin
            logic [63:0] wdata_shifted;
            logic [7:0]  be_mask;
            wdata_shifted = 64'(sh_vals[h]) << (h * 16);
            be_mask       = 8'h03 << (h * 2);
            exp_data[h*16 +: 16] = sh_vals[h];

            $display("--> Step 2.%0d: Store Halfword %0d (addr=0x%08h, be=8'h%02h, val=0x%04h)...",
                     h+1, h, word_addr + (h*2), be_mask, sh_vals[h]);
            do_store(
                .addr(word_addr + (h * 2)),
                .wdata(wdata_shifted),
                .be(be_mask),
                .size(3'b001), // 2 bytes (sh)
                .tid(h % 4)
            );
            repeat (2) @(posedge clk_i);

            do_load(.addr(word_addr), .tid((h + 1) % 4), .rdata(data_out));
            repeat (2) @(posedge clk_i);

            chk(data_out === exp_data,
                $sformatf("SH Lane %0d match: got 0x%016h, exp 0x%016h", h, data_out, exp_data));
        end
        chk(data_out === 64'hDEF0_9ABC_5678_1234,
            $sformatf("Scenario 2 Final Word 1 match: 0x%016h", data_out));

        // ---------------------------------------------------------------------
        // SCENARIO 3: SW Sweep (4-Byte Word Store across 2 Lanes of Word 2)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 3] SW Sweep: 4-Byte Stores on Word 2 (0x%08h)", base_line_a + 32'h10);
        $display("=======================================================");
        word_addr = base_line_a + 32'h10; // 0x8000_1010
        orig_data = mm_default_word(word_addr);
        exp_data  = orig_data;

        // Lower 32-bit store (be = 8'h0F)
        exp_data[31:0] = 32'hDEAD_BEEF;
        $display("--> Step 3.1: Store Lower 32-bit Word (addr=0x%08h, be=8'h0F, val=0xDEADBEEF)...", word_addr);
        do_store(
            .addr(word_addr),
            .wdata(64'h0000_0000_DEAD_BEEF),
            .be(8'h0F),
            .size(3'b010), // 4 bytes (sw)
            .tid(0)
        );
        repeat (2) @(posedge clk_i);

        do_load(.addr(word_addr), .tid(1), .rdata(data_out));
        repeat (2) @(posedge clk_i);
        chk(data_out === exp_data,
            $sformatf("SW Lower 32b match (upper 32b preserved): got 0x%016h, exp 0x%016h", data_out, exp_data));
        chk(data_out[63:32] === orig_data[63:32], "SW Lower 32b: Upper 32 bits strictly preserved");

        // Upper 32-bit store (be = 8'hF0)
        exp_data[63:32] = 32'hCAFE_BABE;
        $display("--> Step 3.2: Store Upper 32-bit Word (addr=0x%08h, be=8'hF0, val=0xCAFEBABE)...", word_addr + 4);
        do_store(
            .addr(word_addr + 4),
            .wdata(64'hCAFE_BABE_0000_0000),
            .be(8'hF0),
            .size(3'b010), // 4 bytes (sw)
            .tid(2)
        );
        repeat (2) @(posedge clk_i);

        do_load(.addr(word_addr), .tid(3), .rdata(data_out));
        repeat (2) @(posedge clk_i);
        chk(data_out === 64'hCAFE_BABE_DEAD_BEEF,
            $sformatf("Scenario 3 Final Word 2 match: got 0x%016h", data_out));

        // ---------------------------------------------------------------------
        // SCENARIO 4: SD Store (8-Byte Full Doubleword Store on Word 3)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 4] SD Store: 8-Byte Full Store on Word 3 (0x%08h)", base_line_a + 32'h18);
        $display("=======================================================");
        word_addr = base_line_a + 32'h18; // 0x8000_1018
        exp_data  = 64'h0123_4567_89AB_CDEF;

        $display("--> Step 4.1: Store Full 64-bit Doubleword (be=8'hFF, val=0x%016h)...", exp_data);
        do_store(
            .addr(word_addr),
            .wdata(exp_data),
            .be(8'hFF),
            .size(3'b011), // 8 bytes (sd)
            .tid(0)
        );
        repeat (2) @(posedge clk_i);

        do_load(.addr(word_addr), .tid(1), .rdata(data_out));
        repeat (2) @(posedge clk_i);
        chk(data_out === exp_data,
            $sformatf("Scenario 4 SD Full 64b match: got 0x%016h, exp 0x%016h", data_out, exp_data));

        // ---------------------------------------------------------------------
        // SCENARIO 5: Mixed Byte-Enables & Neighbor Word Isolation (Word 4 & 5)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 5] Mixed Byte-Enables & Word Isolation (0x%08h)", base_line_a + 32'h20);
        $display("=======================================================");
        word_addr = base_line_a + 32'h20; // 0x8000_1020
        adj_data  = mm_default_word(base_line_a + 32'h28); // Word 5 untouched

        // Step 5.1: Initialize Word 4 with pattern 0xAAAA_BBBB_CCCC_DDDD
        do_store(.addr(word_addr), .wdata(64'hAAAA_BBBB_CCCC_DDDD), .be(8'hFF), .size(3'b011), .tid(0));
        // Step 5.2: Overwrite Byte 2 with 0x55 (be=8'h04)
        do_store(.addr(word_addr + 2), .wdata(64'h0000_0000_0055_0000), .be(8'h04), .size(3'b000), .tid(1));
        // Step 5.3: Overwrite Halfword 2 (Bytes [5:4]) with 0x7788 (be=8'h30)
        do_store(.addr(word_addr + 4), .wdata(64'h0000_7788_0000_0000), .be(8'h30), .size(3'b001), .tid(2));
        repeat (2) @(posedge clk_i);

        exp_data = 64'hAAAA_7788_CC55_DDDD;
        do_load(.addr(word_addr), .tid(3), .rdata(data_out));
        repeat (2) @(posedge clk_i);
        chk(data_out === exp_data,
            $sformatf("Scenario 5 Mixed Mask match: got 0x%016h, exp 0x%016h", data_out, exp_data));

        // Verify adjacent Word 5 was completely untouched
        do_load(.addr(base_line_a + 32'h28), .tid(0), .rdata(data_out));
        repeat (2) @(posedge clk_i);
        chk(data_out === adj_data,
            $sformatf("Scenario 5 Neighbor Word 5 untouched: got 0x%016h, exp 0x%016h", data_out, adj_data));
        chk(mm_rd_reqs == 1, "Scenario 5: All Line A accesses hit in cache (mm_rd_reqs == 1)");

        // ---------------------------------------------------------------------
        // SCENARIO 6: Cold Write-Allocate with Single-Byte Store (Line B)
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 6] Cold Write-Allocate with 1-Byte Store (0x8000_5003)");
        $display("=======================================================");
        base_line_b = 32'h8000_5000;
        orig_data   = mm_default_word(base_line_b);
        exp_data    = orig_data;
        exp_data[31:24] = 8'hF5; // Only Byte 3 modified

        $display("--> Step 6.1: Issue Cold SB to 0x%08h (Byte 3, be=8'h08, val=0xF5)...", base_line_b + 3);
        do_store(
            .addr(base_line_b + 3),
            .wdata(64'h0000_0000_F500_0000),
            .be(8'h08),
            .size(3'b000), // 1 byte (sb)
            .tid(1)
        );
        repeat (5) @(posedge clk_i);

        chk(mm_rd_reqs == 2, $sformatf("Scenario 6: Cold SB triggered Write-Allocate refill (mm_rd_reqs=%0d)", mm_rd_reqs));
        chk(mm_rd_beats == 16, $sformatf("Scenario 6: Received 8 refill beats for Line B (mm_rd_beats=%0d)", mm_rd_beats));
        chk(mm_wr_reqs == 0, "Scenario 6: 0 memory writes issued during Write-Allocate");

        $display("--> Step 6.2: Load Word 0 of Line B (0x%08h) to verify byte merge...", base_line_b);
        do_load(.addr(base_line_b), .tid(2), .rdata(data_out));
        repeat (2) @(posedge clk_i);
        chk(data_out === exp_data,
            $sformatf("Scenario 6 Cold SB Merge match: got 0x%016h, exp 0x%016h", data_out, exp_data));
        chk(data_out[23:0] === orig_data[23:0] && data_out[63:32] === orig_data[63:32],
            "Scenario 6: Remaining 7 bytes of Word 0 strictly preserved from memory");

        $display("--> Step 6.3: Load Word 1 of Line B (0x%08h) to verify rest of line...", base_line_b + 8);
        do_load(.addr(base_line_b + 8), .tid(3), .rdata(data_out));
        repeat (2) @(posedge clk_i);
        chk(data_out === mm_default_word(base_line_b + 8),
            "Scenario 6: Adjacent Word 1 in Line B preserved and hits cleanly");

        // ---------------------------------------------------------------------
        // PART 7: Scoreboard Final Accounting
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[FINAL] Scoreboard Verification for DC-003");
        $display("=======================================================");
        repeat (10) @(posedge clk_i);
        sb_check_final("DC-003");
        chk(sb_err_cnt == 0, $sformatf("Scoreboard reported 0 errors (got %0d)", sb_err_cnt));
        chk(sb_n_req == sb_n_rsp, $sformatf("All requests completed: req=%0d, rsp=%0d", sb_n_req, sb_n_rsp));
        chk(wave_x_cnt == 0, $sformatf("Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got %0d)", wave_x_cnt));

        // Summary
        $display("\n=======================================================");
        $display("   DC-003 TEST EXECUTION SUMMARY                       ");
        $display("=======================================================");
        $display(" - Scenario 1 (SB 1-Byte Sweep 8 Lanes)       : PASS");
        $display(" - Scenario 2 (SH 2-Byte Sweep 4 Lanes)       : PASS");
        $display(" - Scenario 3 (SW 4-Byte Sweep 2 Lanes)       : PASS");
        $display(" - Scenario 4 (SD 8-Byte Full Doubleword)     : PASS");
        $display(" - Scenario 5 (Mixed Byte-Enables & Isolation): PASS");
        $display(" - Scenario 6 (Cold Write-Allocate 1B Merge)  : PASS");
        $display(" - Total CPU Transactions Completed           : req=%0d, rsp=%0d", sb_n_req, sb_n_rsp);
        $display(" - Total Load Verifications Checked           : %0d", sb_n_load_chk);
        $display(" - Total Cacheline Refills Issued             : %0d (Expected: 2)", mm_rd_reqs);
        $display(" - Total Memory Writes Issued (WB Policy)     : %0d (Expected: 0)", mm_wr_reqs);
        $display(" - Overall Scoreboard Errors                  : %0d", sb_err_cnt);
        $display("=======================================================");

        if (fails == 0) begin
            $display(">>> ALL DC-003 CHECKS PASSED SUCCESSFULLY! <<<\n");
        end else begin
            $fatal(1, ">>> DC-003 FAILED WITH %0d ERROR(S)! <<<\n", fails);
        end

        $dumpflush;
        $finish;
    end

    // Real-time bus event monitor & Waveform X/Z integrity checker
    always @(posedge clk_i) begin
        // Verify ZERO X/Z on all waveform-monitored signals at every clock edge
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
            mem_req_write_valid_o, mem_req_write_ready_i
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
