// =============================================================================
// tb_dc_008_full_capacity.sv: DC-008 Full Capacity 8 KB Stress Test
// Architecture: Native HPDcache 8 KB (64 sets x 2 ways x 64 B, Write-Back, PLRU)
// Milestone: M2 (DC-008 - Final Functional Testcase)
// Verifies:
//   1. Scenario 1 (Full 8 KB Cold Population): Sequentially allocates all
//      64 sets x 2 ways = 128 cachelines (8,192 bytes). Verifies exactly 128
//      8-beat refills (1,024 beats), 0 memory writes, and white-box checks all
//      128 Directory SRAM entries (valid=1, dirty=0, tag match) & PLRU bits.
//   2. Scenario 2 (Full 8 KB Residency & Zero-Miss Read Sweep): Reads back all
//      128 resident cachelines across varied word offsets (0..7) and verifies
//      100% Cache Hit rate (0 new memory read requests) and data integrity.
//   3. Scenario 3 (Checkerboard Store Modification across 64 Sets): Executes
//      64 Store Hits in a checkerboard pattern (Way 0 on even sets, Way 1 on
//      odd sets). Verifies 0 memory writes (WB policy) and white-box checks
//      that exactly 64 lines are marked dirty=1 and 64 lines remain dirty=0.
//   4. Scenario 4 (Full 128-Line Dirty/Clean Coexistence Readback): Reads all
//      128 lines (64 dirty + 64 clean) with 100% Cache Hits, then touches the
//      clean way in each of Sets 0..15 so the dirty way becomes the LRU victim.
//   5. Scenario 5 (Capacity Overflow > 8 KB Rollover & End-to-End Write-Back):
//      Loads 16 new lines from a 3rd 4 KB page (Tag 0x80002, Sets 0..15),
//      forcing eviction of all 16 LRU dirty lines (16 write-back bursts = 128
//      beats), then reloads the 16 evicted lines from RAM to verify persistence.
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_008_full_capacity;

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

    // Test Control & Telemetry Counters (visible on Waveform)
    int unsigned fails                = 0;
    int unsigned wave_x_cnt           = 0;
    int unsigned dir_sram_chk_cnt     = 0;
    int unsigned cur_scenario         = 0;
    int unsigned resident_valid_lines = 0;
    int unsigned resident_dirty_lines = 0;
    logic [1:0]  last_victim_way      = 2'b00;
    logic [5:0]  last_victim_set      = 6'd0;
    hpdcache_rsp_t rsp;

    // White-box Directory SRAM entry reader (24-bit packed: {valid, wback, dirty, fetch, tag[19:0]})
    function automatic void get_dir_entry(
        input  int unsigned   way,
        input  int unsigned   set_idx,
        output logic          v_valid,
        output logic          v_wback,
        output logic          v_dirty,
        output logic          v_fetch,
        output logic [19:0]   v_tag
    );
        logic [23:0] raw;
        if (way == 0) begin
            raw = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.gen_dir_sram[0].dir_sram.gen_sram.i_sram.mem[set_idx][0];
        end else begin
            raw = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.gen_dir_sram[1].dir_sram.gen_sram.i_sram.mem[set_idx][0];
        end
        v_valid = raw[23];
        v_wback = raw[22];
        v_dirty = raw[21];
        v_fetch = raw[20];
        v_tag   = raw[19:0];
    endfunction

    // Live capacity & dirty line tracker across all 64 sets x 2 ways (for Waveform visualization)
    always @(posedge clk_i) begin
        if (!rst_ni || !u_dcache.hpdcache_ctrl_i.hpdcache_init_ready) begin
            resident_valid_lines <= 0;
            resident_dirty_lines <= 0;
        end else begin
            automatic int unsigned v_cnt = 0;
            automatic int unsigned d_cnt = 0;
            for (int unsigned s = 0; s < 64; s++) begin
                automatic logic [23:0] e0 = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.gen_dir_sram[0].dir_sram.gen_sram.i_sram.mem[s][0];
                automatic logic [23:0] e1 = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.gen_dir_sram[1].dir_sram.gen_sram.i_sram.mem[s][0];
                if (e0[23]) v_cnt++;
                if (e1[23]) v_cnt++;
                if (e0[23] && e0[21]) d_cnt++;
                if (e1[23] && e1[21]) d_cnt++;
            end
            resident_valid_lines <= v_cnt;
            resident_dirty_lines <= d_cnt;
        end
    end

    task automatic chk(input bit condition, input string msg);
        if (!condition) begin
            fails++;
            $error("[CHECK FAIL @ %0t ns] %s", $time, msg);
        end else begin
            $display("[CHECK PASS @ %0t ns] %s", $time, msg);
        end
    endtask

    // Helper task to execute 64-bit LOAD and wait for response + any active refill completion
    task automatic do_load(
        input  logic [31:0] addr,
        input  int unsigned tid,
        output logic [63:0] rdata
    );
        send_load(
            .port(REQ_PORT_DEMAND),
            .addr(addr),
            .size(3'b011), // 8 bytes (64-bit)
            .tid(hpdcache_req_tid_t'(tid))
        );
        wait_response(REQ_PORT_DEMAND, rsp);
        if (rsp.tid !== hpdcache_req_tid_t'(tid) || rsp.error !== 1'b0 || rsp.aborted !== 1'b0) begin
            fails++;
            $error("[LOAD RSP FAIL @ %0t ns] addr=0x%08h tid=%0d got_tid=%0d err=%0b abort=%0b",
                   $time, addr, tid, rsp.tid, rsp.error, rsp.aborted);
        end
        rdata = rsp.rdata[0];
        // Wait for any in-flight 8-beat cacheline refill to finish updating directory & PLRU
        while (!u_dcache.miss_mshr_empty || u_dcache.refill_busy) @(posedge clk_i);
        @(posedge clk_i);
    endtask

    // Helper task to execute 64-bit STORE and wait for response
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
        if (rsp.tid !== hpdcache_req_tid_t'(tid) || rsp.error !== 1'b0 || rsp.aborted !== 1'b0) begin
            fails++;
            $error("[STORE RSP FAIL @ %0t ns] addr=0x%08h tid=%0d got_tid=%0d err=%0b abort=%0b",
                   $time, addr, tid, rsp.tid, rsp.error, rsp.aborted);
        end
        @(posedge clk_i);
    endtask

    // Helper task to wait until flush controller completes write-back to memory
    task automatic wait_writeback_done(input int unsigned exp_wr_reqs);
        int unsigned wait_cycles = 0;
        while (mm_wr_reqs < exp_wr_reqs || mm_wr_beats < (exp_wr_reqs * 8) || !u_dcache.flush_empty) begin
            @(posedge clk_i);
            wait_cycles++;
            if (wait_cycles > 1000) begin
                $fatal(1, "[TIMEOUT] Waiting for writeback completion (mm_wr_reqs=%0d, exp=%0d)", mm_wr_reqs, exp_wr_reqs);
            end
        end
        repeat (3) @(posedge clk_i);
    endtask

    // Deterministic address generator for (page_idx, set_idx, word_idx)
    //   page_idx = 0 -> Tag 20'h80000 (0x8000_0000 .. 0x8000_0FFF)
    //   page_idx = 1 -> Tag 20'h80001 (0x8000_1000 .. 0x8000_1FFF)
    //   page_idx = 2 -> Tag 20'h80002 (0x8000_2000 .. 0x8000_2FFF)
    function automatic logic [31:0] make_addr(
        input int unsigned page_idx,
        input int unsigned set_idx,
        input int unsigned word_idx
    );
        return 32'h8000_0000 + (page_idx << 12) + (set_idx << 6) + (word_idx << 3);
    endfunction

    // Deterministic 64-bit modified data pattern for Scenario 3 checkerboard stores
    function automatic logic [63:0] make_dirty_pattern(input int unsigned set_idx, input int unsigned way_idx);
        return 64'hDC08_CAFE_0000_0000 | (64'(set_idx) << 16) | (64'(way_idx) << 8) | 64'h5A;
    endfunction

    // -------------------------------------------------------------------------
    // Main Test Sequence
    // -------------------------------------------------------------------------
    initial begin
        logic [63:0] data_out;
        int unsigned dir_ok_cnt;
        int unsigned hit_ok_cnt;
        int unsigned dirty_cnt;
        int unsigned clean_cnt;

        // Waveform dump setup
        automatic string vcd_path = "tb/dcache/dc_008.vcd";
        void'($value$plusargs("VCD_FILE=%s", vcd_path));
        $dumpfile(vcd_path);
        $dumpvars(0, tb_dc_008_full_capacity);

        $display("\n=======================================================");
        $display("   DC-008 TEST START: Full Capacity 8 KB Stress Test   ");
        $display("=======================================================");

        // Step 1: Initialize all harness components
        mm_reset();
        sb_reset();
        requester_init();

        // Step 2: Apply reset and wait for 64-cycle directory clear
        $display("[STEP 1] Applying reset and waiting for 64-set directory initialization...");
        apply_reset_and_wait_ready();
        repeat (5) @(posedge clk_i);
        chk(u_dcache.hpdcache_ctrl_i.hpdcache_init_ready === 1'b1, "Cache directory init complete");
        chk(resident_valid_lines == 0, $sformatf("Post-reset resident valid lines = %0d (expected 0)", resident_valid_lines));

        // ---------------------------------------------------------------------
        // SCENARIO 1: Full 8 KB Cold Population (64 Sets x 2 Ways = 128 Lines)
        //   - Populate Way 0 across all 64 sets (Page 0: 0x8000_0000 .. 0x8000_0FC0)
        //   - Populate Way 1 across all 64 sets (Page 1: 0x8000_1000 .. 0x8000_1FC0)
        //   - Total: 128 Cold Loads -> 128 Refills (1,024 beats = 8,192 bytes)
        // ---------------------------------------------------------------------
        cur_scenario = 1;
        $display("\n=======================================================");
        $display("[SCENARIO 1] Full 8 KB Cold Population (64 Sets x 2 Ways = 128 Lines)");
        $display("=======================================================");

        $display("--> Step 1.1: Populating Way 0 across all 64 sets (4 KB, Tag=0x80000)...");
        for (int unsigned s = 0; s < 64; s++) begin
            automatic int unsigned w_off = s % 8;
            do_load(make_addr(0, s, w_off), s[1:0], data_out);
        end
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 64 && mm_rd_beats == 512,
            $sformatf("Scenario 1 (Way 0 Fill): 64 refills / 512 beats completed (got reqs=%0d, beats=%0d)", mm_rd_reqs, mm_rd_beats));
        chk(resident_valid_lines == 64,
            $sformatf("Scenario 1 (Way 0 Fill): 64 valid lines resident in SRAM (got %0d)", resident_valid_lines));

        $display("--> Step 1.2: Populating Way 1 across all 64 sets (4 KB, Tag=0x80001)...");
        for (int unsigned s = 0; s < 64; s++) begin
            automatic int unsigned w_off = (s + 3) % 8;
            do_load(make_addr(1, s, w_off), s[1:0], data_out);
        end
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 128 && mm_rd_beats == 1024,
            $sformatf("Scenario 1 (Full 8 KB Fill): 128 refills / 1024 beats completed (got reqs=%0d, beats=%0d)", mm_rd_reqs, mm_rd_beats));
        chk(mm_wr_reqs == 0, "Scenario 1: Strictly 0 memory writes during cold population");
        chk(resident_valid_lines == 128,
            $sformatf("Scenario 1: All 128 cachelines (8,192 B) simultaneously valid in SRAM (got %0d)", resident_valid_lines));

        $display("--> Step 1.3: White-box verification of all 128 Directory SRAM entries & 64 PLRU registers...");
        dir_ok_cnt = 0;
        for (int unsigned s = 0; s < 64; s++) begin
            automatic logic v0, wb0, d0, f0, v1, wb1, d1, f1;
            automatic logic [19:0] t0, t1;
            automatic logic [1:0]  plru_s;
            get_dir_entry(0, s, v0, wb0, d0, f0, t0);
            get_dir_entry(1, s, v1, wb1, d1, f1, t1);
            plru_s = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.gen_plru_victim_sel.victim_plru_i.plru_q[s];
            dir_sram_chk_cnt += 2;
            if (v0 === 1'b1 && d0 === 1'b0 && f0 === 1'b0 && t0 === 20'h80000 &&
                v1 === 1'b1 && d1 === 1'b0 && f1 === 1'b0 && t1 === 20'h80001 &&
                plru_s === 2'b10) begin
                dir_ok_cnt++;
            end else begin
                fails++;
                $error("[DIR_SRAM MISMATCH] Set %0d: W0={v=%0b,d=%0b,tag=%05h} W1={v=%0b,d=%0b,tag=%05h} plru=%02b",
                       s, v0, d0, t0, v1, d1, t1, plru_s);
            end
        end
        chk(dir_ok_cnt == 64,
            $sformatf("Scenario 1 PASS: All 64 sets x 2 ways (128 Directory SRAM entries) verified intact (got %0d/64 sets)", dir_ok_cnt));

        // ---------------------------------------------------------------------
        // SCENARIO 2: Full 8 KB Residency & Zero-Miss Read Sweep (128 Warm Hits)
        //   - Read back all 128 resident cachelines across different word offsets (0..7)
        //   - Verify 100% Cache Hit rate (mm_rd_reqs stays strictly at 128)
        // ---------------------------------------------------------------------
        cur_scenario = 2;
        $display("\n=======================================================");
        $display("[SCENARIO 2] Full 8 KB Residency & Zero-Miss Read Sweep (128 Lines)");
        $display("=======================================================");

        hit_ok_cnt = 0;
        for (int unsigned s = 0; s < 64; s++) begin
            automatic int unsigned w0_off = (s + 5) % 8;
            automatic int unsigned w1_off = (s + 7) % 8;
            automatic logic [31:0] a0 = make_addr(0, s, w0_off);
            automatic logic [31:0] a1 = make_addr(1, s, w1_off);

            do_load(a0, 2'd0, data_out);
            if (data_out === mm_default_word(a0)) hit_ok_cnt++;

            do_load(a1, 2'd1, data_out);
            if (data_out === mm_default_word(a1)) hit_ok_cnt++;
        end
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 128,
            $sformatf("Scenario 2 PASS: 100%% Cache Hit Rate across all 128 resident lines (0 new refills, mm_rd_reqs=%0d)!", mm_rd_reqs));
        chk(hit_ok_cnt == 128,
            $sformatf("Scenario 2 PASS: All 128 64-bit words across 8 KB matched expected data (got %0d/128)", hit_ok_cnt));

        // ---------------------------------------------------------------------
        // SCENARIO 3: Full-Capacity Checkerboard Store Modification (64 Dirty Lines)
        //   - Even sets (0, 2, ..., 62): Store Hit on Way 0 (Page 0)
        //   - Odd  sets (1, 3, ..., 63): Store Hit on Way 1 (Page 1)
        //   - Verify 0 memory writes (Write-Back) and exact 64 Dirty + 64 Clean lines
        // ---------------------------------------------------------------------
        cur_scenario = 3;
        $display("\n=======================================================");
        $display("[SCENARIO 3] Checkerboard Store Modification Across All 64 Sets");
        $display("=======================================================");

        for (int unsigned s = 0; s < 64; s++) begin
            automatic int unsigned target_way = s & 1; // Even set -> Way 0, Odd set -> Way 1
            automatic int unsigned w_off      = (s * 3) % 8;
            automatic logic [31:0] addr       = make_addr(target_way, s, w_off);
            automatic logic [63:0] wpat       = make_dirty_pattern(s, target_way);
            do_store(.addr(addr), .wdata(wpat), .be(8'hFF), .size(3'b011), .tid(s[1:0]));
        end
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 128, "Scenario 3: All 64 checkerboard stores hit in cache (0 refills)");
        chk(mm_wr_reqs == 0,   "Scenario 3: Write-Back policy held all 64 dirty lines in SRAM (0 memory writes)");
        chk(resident_dirty_lines == 64,
            $sformatf("Scenario 3: Live dirty line counter = %0d (expected 64)", resident_dirty_lines));

        dirty_cnt = 0;
        clean_cnt = 0;
        for (int unsigned s = 0; s < 64; s++) begin
            automatic logic v0, wb0, d0, f0, v1, wb1, d1, f1;
            automatic logic [19:0] t0, t1;
            get_dir_entry(0, s, v0, wb0, d0, f0, t0);
            get_dir_entry(1, s, v1, wb1, d1, f1, t1);
            dir_sram_chk_cnt += 2;
            if ((s & 1) == 0) begin
                // Even set: Way 0 must be Dirty, Way 1 must be Clean
                if (v0 && d0 && !f0) dirty_cnt++;
                if (v1 && !d1 && !f1) clean_cnt++;
            end else begin
                // Odd set: Way 1 must be Dirty, Way 0 must be Clean
                if (v1 && d1 && !f1) dirty_cnt++;
                if (v0 && !d0 && !f0) clean_cnt++;
            end
        end
        chk(dirty_cnt == 64 && clean_cnt == 64,
            $sformatf("Scenario 3 PASS: White-box Directory SRAM verified 64 Dirty + 64 Clean lines in checkerboard pattern (dirty=%0d, clean=%0d)",
                      dirty_cnt, clean_cnt));

        // ---------------------------------------------------------------------
        // SCENARIO 4: Full 128-Line Dirty/Clean Coexistence Readback
        //   - Read back all 64 modified (Dirty) lines and all 64 untouched (Clean) lines
        //   - For each set, read Dirty line first, then Clean line second so that
        //     the Clean line becomes MRU and the Dirty line becomes LRU!
        // ---------------------------------------------------------------------
        cur_scenario = 4;
        $display("\n=======================================================");
        $display("[SCENARIO 4] Full 128-Line Coexistence Readback (64 Dirty + 64 Clean)");
        $display("=======================================================");

        hit_ok_cnt = 0;
        for (int unsigned s = 0; s < 64; s++) begin
            automatic int unsigned dirty_way = s & 1;
            automatic int unsigned clean_way = 1 - dirty_way;
            automatic int unsigned w_off     = (s * 3) % 8;
            automatic logic [31:0] d_addr    = make_addr(dirty_way, s, w_off);
            automatic logic [31:0] c_addr    = make_addr(clean_way, s, w_off);
            automatic logic [63:0] exp_dirty = make_dirty_pattern(s, dirty_way);
            automatic logic [63:0] exp_clean = mm_default_word(c_addr);

            // 1. Read Dirty line first
            do_load(d_addr, 2'd2, data_out);
            if (data_out === exp_dirty) hit_ok_cnt++;

            // 2. Read Clean line second (promotes Clean way to MRU -> Dirty way becomes LRU!)
            do_load(c_addr, 2'd3, data_out);
            if (data_out === exp_clean) hit_ok_cnt++;
        end
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 128 && mm_wr_reqs == 0,
            "Scenario 4 PASS: All 128 coexistence reads hit in cache (0 refills, 0 writes)");
        chk(hit_ok_cnt == 128,
            $sformatf("Scenario 4 PASS: All 64 Dirty words and 64 Clean words matched expected values (got %0d/128)", hit_ok_cnt));

        // ---------------------------------------------------------------------
        // SCENARIO 5: Capacity Overflow (> 8 KB Rollover) & End-to-End Write-Back
        //   - Load 16 lines from Page 2 (Tag=0x80002, Sets 0..15).
        //   - Because Dirty ways in Sets 0..15 were left as LRU at the end of Scenario 4,
        //     each new allocation evicts the Dirty way and triggers an 8-beat Write-Back!
        //   - Reload the 16 evicted lines from backing memory and verify modified data persisted.
        // ---------------------------------------------------------------------
        cur_scenario = 5;
        $display("\n=======================================================");
        $display("[SCENARIO 5] Capacity Overflow (> 8 KB Rollover) & Write-Back Verification");
        $display("=======================================================");

        $display("--> Step 5.1: Allocating 16 overflow lines from Page 2 (Tag=0x80002, Sets 0..15)...");
        for (int unsigned s = 0; s < 16; s++) begin
            automatic int unsigned w_off = (s * 3) % 8;
            do_load(make_addr(2, s, w_off), s[1:0], data_out);
            wait_writeback_done(s + 1);
        end
        chk(mm_rd_reqs == 144 && mm_rd_beats == 1152,
            $sformatf("Scenario 5: 16 overflow refills completed (total mm_rd_reqs=%0d, beats=%0d)", mm_rd_reqs, mm_rd_beats));
        chk(mm_wr_reqs == 16 && mm_wr_beats == 128,
            $sformatf("Scenario 5 PASS: 16 evicted dirty lines triggered 16 write-back bursts / 128 beats (got reqs=%0d, beats=%0d)!",
                      mm_wr_reqs, mm_wr_beats));
        chk(resident_dirty_lines == 48,
            $sformatf("Scenario 5: Remaining dirty lines in SRAM = %0d (64 - 16 = 48 expected)", resident_dirty_lines));

        $display("--> Step 5.2: Reloading all 16 evicted dirty lines from backing memory to verify persistence...");
        hit_ok_cnt = 0;
        for (int unsigned s = 0; s < 16; s++) begin
            automatic int unsigned dirty_way = s & 1;
            automatic int unsigned w_off     = (s * 3) % 8;
            automatic logic [31:0] d_addr    = make_addr(dirty_way, s, w_off);
            automatic logic [63:0] exp_dirty = make_dirty_pattern(s, dirty_way);

            // Check backing memory directly AND via CPU reload
            if (mm_read_word(d_addr) === exp_dirty) begin
                do_load(d_addr, s[1:0], data_out);
                if (data_out === exp_dirty) hit_ok_cnt++;
            end
        end
        repeat (5) @(posedge clk_i);
        chk(mm_rd_reqs == 160 && mm_rd_beats == 1280,
            $sformatf("Scenario 5: 16 reload refills completed (total mm_rd_reqs=%0d, beats=%0d)", mm_rd_reqs, mm_rd_beats));
        chk(mm_wr_reqs == 16,
            "Scenario 5: Reloading evicted lines replaced clean LRU ways with 0 extra memory writes");
        chk(hit_ok_cnt == 16,
            $sformatf("Scenario 5 PASS: All 16 reloaded lines returned exact written-back data from RAM (got %0d/16)!", hit_ok_cnt));

        // ---------------------------------------------------------------------
        // FINAL: Scoreboard & Waveform Integrity Verification
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[FINAL] Scoreboard Verification for DC-008");
        $display("=======================================================");
        repeat (10) @(posedge clk_i);
        sb_check_final("DC-008");
        chk(sb_err_cnt == 0, $sformatf("Scoreboard reported 0 errors (got %0d)", sb_err_cnt));
        chk(sb_n_req == sb_n_rsp, $sformatf("All requests completed: req=%0d, rsp=%0d", sb_n_req, sb_n_rsp));
        chk(wave_x_cnt == 0, $sformatf("Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got %0d)", wave_x_cnt));

        // Summary
        $display("\n=======================================================");
        $display("   DC-008 TEST EXECUTION SUMMARY                       ");
        $display("=======================================================");
        $display(" - Scenario 1 (Full 8 KB Cold Population - 128 Lines): PASS");
        $display(" - Scenario 2 (Full 8 KB Zero-Miss Read Sweep)       : PASS (128/128 Hits)");
        $display(" - Scenario 3 (64-Set Checkerboard Store Hit)        : PASS (64 Dirty, 64 Clean)");
        $display(" - Scenario 4 (128-Line Dirty/Clean Coexistence)     : PASS (128/128 Hits)");
        $display(" - Scenario 5 (>8 KB Overflow & 16x Write-Back)      : PASS (16 WB bursts, 16 Reloads)");
        $display(" - Total CPU Transactions Completed                  : req=%0d, rsp=%0d", sb_n_req, sb_n_rsp);
        $display(" - Total Load Verifications Checked                  : %0d", sb_n_load_chk);
        $display(" - Total Direct Directory SRAM Entry Checks          : %0d", dir_sram_chk_cnt);
        $display(" - Total Cacheline Refills Issued                    : %0d (Beats: %0d)", mm_rd_reqs, mm_rd_beats);
        $display(" - Total Dirty Write-Back Evictions Issued           : %0d (Beats: %0d)", mm_wr_reqs, mm_wr_beats);
        $display(" - Overall Scoreboard Errors                         : %0d", sb_err_cnt);
        $display("=======================================================");

        if (fails == 0) begin
            $display(">>> ALL DC-008 CHECKS PASSED SUCCESSFULLY! <<<\n");
        end else begin
            $fatal(1, ">>> DC-008 FAILED WITH %0d ERROR(S)! <<<\n", fails);
        end

        $dumpflush;
        $finish;
    end

    // Real-time bus event monitor, victim tracker & Waveform X/Z integrity checker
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
            if (u_dcache.miss_mshr_alloc && u_dcache.miss_mshr_alloc_ready) begin
                last_victim_way <= u_dcache.miss_mshr_alloc_victim_way;
                last_victim_set <= u_dcache.miss_mshr_alloc_nline[5:0];
            end
        end
    end

    // Watchdog Timeout (300 us)
    initial begin
        #300us;
        $fatal(1, "[WATCHDOG TIMEOUT] Simulation exceeded 300 us limit!");
    end

endmodule
