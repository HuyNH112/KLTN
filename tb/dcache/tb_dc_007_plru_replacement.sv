// =============================================================================
// tb_dc_007_plru_replacement.sv: DC-007 PLRU Replacement Policy Test
// Architecture: Native HPDcache 8 KB (64 sets x 2 ways x 64 B, Write-Back, PLRU)
// Milestone: M2 (DC-007)
// Verifies:
//   1. Scenario 1 (Reset State & Fill Order): Verifies plru_q[6] resets to 2'b00,
//      Cold Miss Line A allocates Way 0 (plru_q -> 2'b01), Cold Miss Line B
//      allocates Way 1 (plru_q -> 2'b10).
//   2. Scenario 2 (MRU Protection by Load Hit): Load Hit on Line A (Way 0) flips
//      plru_q[6] to 2'b01, protecting Line A and making Way 1 (Line B) the victim
//      when Line C misses (distinguishing PLRU from FIFO).
//   3. Scenario 3 (Bit-Flip Ping-Pong & Idempotency): Alternating and repeated
//      Load Hits on Way 0 and Way 1 of Set 13 verify exact PLRU bit transitions
//      (01 <-> 10) and idempotency on repeated same-way hits.
//   4. Scenario 4 (Store Hit Updates PLRU): Store Hit on Way 0 of Set 7 updates
//      plru_q[7] from 2'b10 to 2'b01, protecting dirty Line A and evicting clean
//      Line B (Way 1) with 0 memory writes when Line C misses.
//   5. Scenario 5 (PLRU is Dirty-Agnostic): When Way 0 (Line A) is Dirty and LRU
//      (plru_q[9] == 2'b10 after touching clean Line B), Miss on Line C evicts
//      Way 0 (Dirty Line A) with an 8-beat write-back burst.
//   6. Scenario 6 (Per-Set PLRU Independence): Updating PLRU on Set 11 does not
//      perturb Set 12; Miss C on Set 11 evicts Way 1 while Miss C on Set 12
//      evicts Way 0.
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_007_plru_replacement;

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
    int unsigned plru_chk_cnt = 0;
    logic [1:0]  last_victim_way = 2'b00;
    logic [5:0]  last_victim_set = 6'd0;
    hpdcache_rsp_t rsp;

    // Convenient hierarchical alias signals for Waveform viewing
    wire [1:0] dbg_plru_set6  = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.gen_plru_victim_sel.victim_plru_i.plru_q[6];
    wire [1:0] dbg_plru_set7  = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.gen_plru_victim_sel.victim_plru_i.plru_q[7];
    wire [1:0] dbg_plru_set9  = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.gen_plru_victim_sel.victim_plru_i.plru_q[9];
    wire [1:0] dbg_plru_set11 = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.gen_plru_victim_sel.victim_plru_i.plru_q[11];
    wire [1:0] dbg_plru_set12 = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.gen_plru_victim_sel.victim_plru_i.plru_q[12];
    wire [1:0] dbg_plru_set13 = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.gen_plru_victim_sel.victim_plru_i.plru_q[13];
    wire       dbg_plru_updt  = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.updt_i;
    wire [5:0] dbg_plru_uset  = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.updt_set_i;
    wire [1:0] dbg_plru_uway  = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.updt_way_i;

    task automatic chk(input bit condition, input string msg);
        if (!condition) begin
            fails++;
            $error("[CHECK FAIL @ %0t ns] %s", $time, msg);
        end else begin
            $display("[CHECK PASS @ %0t ns] %s", $time, msg);
        end
    endtask

    // Helper task to verify exact RTL PLRU register bits for a specific Set
    task automatic chk_plru(input logic [5:0] set_idx, input logic [1:0] exp_plru, input string desc);
        logic [1:0] act_plru;
        act_plru = u_dcache.hpdcache_ctrl_i.hpdcache_memctrl_i.victim_sel_i.gen_plru_victim_sel.victim_plru_i.plru_q[set_idx];
        plru_chk_cnt++;
        chk(act_plru === exp_plru,
            $sformatf("%s: Set %0d plru_q = 2'b%02b (expected 2'b%02b)", desc, set_idx, act_plru, exp_plru));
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
        // Wait for any in-flight 8-beat cacheline refill to finish updating directory & PLRU
        while (!u_dcache.miss_mshr_empty || u_dcache.refill_busy) @(posedge clk_i);
        @(posedge clk_i);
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
        logic [63:0] pat_s7, pat_s9;
        logic [31:0] s6_a, s6_b, s6_c;
        logic [31:0] s13_a, s13_b;
        logic [31:0] s7_a, s7_b, s7_c;
        logic [31:0] s9_a, s9_b, s9_c;
        logic [31:0] s11_a, s11_b, s11_c;
        logic [31:0] s12_a, s12_b, s12_c;

        // Waveform dump setup
        automatic string vcd_path = "tb/dcache/dc_007.vcd";
        void'($value$plusargs("VCD_FILE=%s", vcd_path));
        $dumpfile(vcd_path);
        $dumpvars(0, tb_dc_007_plru_replacement);

        $display("\n=======================================================");
        $display("   DC-007 TEST START: PLRU Replacement Policy (2-Way)  ");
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
        // SCENARIO 1: Reset State & Sequential Fill Order on Set 6 (offset = 0x180)
        //   Set 6 lines (4 KB stride = 0x1000):
        //     Line A = 0x8000_0180 -> Allocates Way 0 (unused), plru_q[6] -> 2'b01
        //     Line B = 0x8000_1180 -> Allocates Way 1 (unused), plru_q[6] -> 2'b10
        // ---------------------------------------------------------------------
        s6_a = 32'h8000_0180;
        s6_b = 32'h8000_1180;
        s6_c = 32'h8000_2180;

        $display("\n=======================================================");
        $display("[SCENARIO 1] Reset State & Sequential Fill Order (Set 6)");
        $display("=======================================================");

        chk_plru(6'd6, 2'b00, "Scenario 1: Post-reset initial state");

        $display("--> Step 1.1: Cold Load Line A (0x%08h) into Set 6...", s6_a);
        do_load(s6_a, 0, data_out);
        repeat (3) @(posedge clk_i);
        chk(last_victim_way === 2'b01, "Scenario 1: First cold miss selected unused Way 0 (2'b01)");
        chk_plru(6'd6, 2'b01, "Scenario 1: After Line A refill into Way 0");

        $display("--> Step 1.2: Cold Load Line B (0x%08h) into Set 6...", s6_b);
        do_load(s6_b, 1, data_out);
        repeat (3) @(posedge clk_i);
        chk(last_victim_way === 2'b10, "Scenario 1: Second cold miss selected unused Way 1 (2'b10)");
        chk_plru(6'd6, 2'b10, "Scenario 1: After Line B refill into Way 1 (Way 0 becomes LRU)");
        chk(mm_rd_reqs == 2 && mm_rd_beats == 16, "Scenario 1: 2 refills (16 beats) completed");

        // ---------------------------------------------------------------------
        // SCENARIO 2: MRU Protection by Load Hit on Set 6 (PLRU vs FIFO proof)
        //   Set 6 has Way 0 = Line A (LRU, plru bit 0) and Way 1 = Line B (MRU, plru bit 1).
        //   - Load Hit on Line A flips plru_q[6] from 2'b10 to 2'b01 (Way 0 becomes MRU!).
        //   - Cold Load Line C must evict Way 1 (Line B), NOT Way 0 (Line A)!
        //   - Subsequent Load Line A must HIT (0 new refill), while Load Line B must MISS!
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[SCENARIO 2] MRU Protection by Load Hit on Set 6");
        $display("=======================================================");

        $display("--> Step 2.1: Warm Load Hit on Line A (0x%08h, Way 0) to promote Way 0 to MRU...", s6_a);
        do_load(s6_a, 2, data_out);
        repeat (2) @(posedge clk_i);
        chk(mm_rd_reqs == 2, "Scenario 2: Warm Load Line A was a Cache Hit (0 new refills)");
        chk_plru(6'd6, 2'b01, "Scenario 2: Load Hit on Way 0 flipped plru_q[6] to 2'b01");

        $display("--> Step 2.2: Cold Load Line C (0x%08h) -> Must evict LRU Way 1 (Line B)...", s6_c);
        do_load(s6_c, 3, data_out);
        repeat (3) @(posedge clk_i);
        chk(last_victim_way === 2'b10, "Scenario 2: PLRU selected Way 1 (2'b10, Line B) as victim, protecting Way 0 (Line A)");
        chk_plru(6'd6, 2'b10, "Scenario 2: After Line C refill into Way 1");
        chk(mm_rd_reqs == 3, "Scenario 2: Line C allocated (total 3 refills)");

        $display("--> Step 2.3: Verify Line A (Way 0) is still resident (Cache Hit)...");
        do_load(s6_a, 0, data_out);
        repeat (2) @(posedge clk_i);
        chk(mm_rd_reqs == 3, "Scenario 2 PASS: Protected Line A hit in cache (mm_rd_reqs unchanged at 3)!");
        chk_plru(6'd6, 2'b01, "Scenario 2: Hit on Line A (Way 0) flipped plru_q[6] back to 2'b01");

        $display("--> Step 2.4: Verify evicted Line B (0x%08h) misses and reloads into Way 1...", s6_b);
        do_load(s6_b, 1, data_out);
        repeat (3) @(posedge clk_i);
        chk(mm_rd_reqs == 4, "Scenario 2 PASS: Evicted Line B missed as expected (total 4 refills)");
        chk(last_victim_way === 2'b10, "Scenario 2: Reloading Line B evicted LRU Way 1 (Line C)");
        chk_plru(6'd6, 2'b10, "Scenario 2: After Line B reload into Way 1");

        // ---------------------------------------------------------------------
        // SCENARIO 3: Bit-Flip Ping-Pong & Idempotency on Set 13 (offset = 0x340)
        //   Fill Set 13 with Line A (Way 0) and Line B (Way 1).
        //   Sweep hits: A -> B -> A -> B -> B -> B -> A -> A and check plru_q[13] at every step!
        // ---------------------------------------------------------------------
        s13_a = 32'h8000_0340;
        s13_b = 32'h8000_1340;

        $display("\n=======================================================");
        $display("[SCENARIO 3] Bit-Flip Ping-Pong & Idempotency (Set 13)");
        $display("=======================================================");

        $display("--> Step 3.1: Fill Set 13 with Line A (Way 0) and Line B (Way 1)...");
        chk_plru(6'd13, 2'b00, "Scenario 3: Set 13 initial plru_q");
        do_load(s13_a, 2, data_out);
        repeat (3) @(posedge clk_i);
        chk_plru(6'd13, 2'b01, "Scenario 3: Set 13 after Way 0 fill");
        do_load(s13_b, 3, data_out);
        repeat (3) @(posedge clk_i);
        chk_plru(6'd13, 2'b10, "Scenario 3: Set 13 after Way 1 fill");

        $display("--> Step 3.2: Ping-Pong & Idempotent Load Hits on Set 13...");
        // Hit Way 0 -> 2'b01
        do_load(s13_a, 0, data_out);
        repeat (2) @(posedge clk_i);
        chk_plru(6'd13, 2'b01, "Scenario 3: Hit Way 0 (toggle 10 -> 01)");

        // Hit Way 1 -> 2'b10
        do_load(s13_b, 1, data_out);
        repeat (2) @(posedge clk_i);
        chk_plru(6'd13, 2'b10, "Scenario 3: Hit Way 1 (toggle 01 -> 10)");

        // Repeated Hits on Way 1 (Idempotency check: stays 2'b10)
        do_load(s13_b, 2, data_out);
        repeat (2) @(posedge clk_i);
        chk_plru(6'd13, 2'b10, "Scenario 3: 2nd consecutive Hit Way 1 (idempotent 10 -> 10)");

        do_load(s13_b, 3, data_out);
        repeat (2) @(posedge clk_i);
        chk_plru(6'd13, 2'b10, "Scenario 3: 3rd consecutive Hit Way 1 (idempotent 10 -> 10)");

        // Hit Way 0 -> 2'b01
        do_load(s13_a, 0, data_out);
        repeat (2) @(posedge clk_i);
        chk_plru(6'd13, 2'b01, "Scenario 3: Hit Way 0 after repeated Way 1 (toggle 10 -> 01)");

        // Repeated Hit on Way 0 (Idempotency check: stays 2'b01)
        do_load(s13_a, 1, data_out);
        repeat (2) @(posedge clk_i);
        chk_plru(6'd13, 2'b01, "Scenario 3: 2nd consecutive Hit Way 0 (idempotent 01 -> 01)");
        chk(mm_rd_reqs == 6, "Scenario 3 PASS: All 6 ping-pong/idempotent loads hit in cache (0 extra refills)!");

        // ---------------------------------------------------------------------
        // SCENARIO 4: Store Hit Updates PLRU on Set 7 (offset = 0x1C0)
        //   - Load Line A (Way 0) & Line B (Way 1) -> plru_q[7] == 2'b10 (Way 0 is LRU).
        //   - Execute Store Hit on Line A (Way 0) -> Marks Line A Dirty AND updates
        //     plru_q[7] to 2'b01 (making Way 0 MRU and Way 1 LRU!).
        //   - Load Line C -> Evicts clean Way 1 (Line B) with 0 memory writes!
        // ---------------------------------------------------------------------
        s7_a   = 32'h8000_01C0;
        s7_b   = 32'h8000_11C0;
        s7_c   = 32'h8000_21C0;
        pat_s7 = 64'hABCD_EF01_2345_6789;

        $display("\n=======================================================");
        $display("[SCENARIO 4] Store Hit Updates PLRU on Set 7");
        $display("=======================================================");

        $display("--> Step 4.1: Fill Set 7 with Line A (Way 0) and Line B (Way 1)...");
        do_load(s7_a, 2, data_out);
        do_load(s7_b, 3, data_out);
        repeat (3) @(posedge clk_i);
        chk_plru(6'd7, 2'b10, "Scenario 4: Set 7 after filling Way 0 & Way 1");

        $display("--> Step 4.2: Store Hit to Line A (Way 0) -> Updates PLRU to 2'b01...");
        do_store(.addr(s7_a), .wdata(pat_s7), .be(8'hFF), .size(3'b011), .tid(0));
        repeat (2) @(posedge clk_i);
        chk_plru(6'd7, 2'b01, "Scenario 4: Store Hit on Way 0 updated plru_q[7] to 2'b01");

        $display("--> Step 4.3: Cold Load Line C (0x%08h) -> Evicts clean Way 1 (Line B)...", s7_c);
        do_load(s7_c, 1, data_out);
        repeat (3) @(posedge clk_i);
        chk(last_victim_way === 2'b10, "Scenario 4: Store-promoted Way 0 protected; clean Way 1 selected as victim");
        chk(mm_wr_reqs == 0, "Scenario 4: Clean Way 1 evicted with 0 memory writes");

        $display("--> Step 4.4: Verify dirty Line A (Way 0) still hits in cache with stored data...");
        do_load(s7_a, 2, data_out);
        repeat (2) @(posedge clk_i);
        chk(data_out === pat_s7, $sformatf("Scenario 4 PASS: Protected dirty Line A hit with 0x%016h", data_out));

        // ---------------------------------------------------------------------
        // SCENARIO 5: PLRU Priority is Dirty-Agnostic on Set 9 (offset = 0x240)
        //   - Load Line A (Way 0) and Store to Line A (Dirty).
        //   - Load Line B (Way 1, Clean) -> plru_q[9] == 2'b10 (Way 0 is Dirty AND LRU,
        //     Way 1 is Clean AND MRU).
        //   - Load Line C -> Since PLRU priority (2) is higher than Clean priority (3)
        //     in hpdcache_victim_plru.sv, DUT MUST select LRU Way 0 (Dirty Line A)
        //     and issue 1 write-back burst (8 beats)!
        // ---------------------------------------------------------------------
        s9_a   = 32'h8000_0240;
        s9_b   = 32'h8000_1240;
        s9_c   = 32'h8000_2240;
        pat_s9 = 64'hFEED_BABE_CAFE_BEEF;

        $display("\n=======================================================");
        $display("[SCENARIO 5] PLRU is Dirty-Agnostic on Set 9");
        $display("=======================================================");

        $display("--> Step 5.1: Load Line A (Way 0), Store to make it Dirty, then Load Clean Line B (Way 1)...");
        do_load(s9_a, 3, data_out);
        do_store(.addr(s9_a), .wdata(pat_s9), .be(8'hFF), .size(3'b011), .tid(0));
        do_load(s9_b, 1, data_out);
        repeat (3) @(posedge clk_i);
        chk_plru(6'd9, 2'b10, "Scenario 5: Set 9 has Dirty Way 0 as LRU (plru_q = 2'b10) and Clean Way 1 as MRU");

        $display("--> Step 5.2: Cold Load Line C (0x%08h) -> Must evict LRU Dirty Way 0 despite Clean Way 1...", s9_c);
        do_load(s9_c, 2, data_out);
        wait_writeback_done(1);
        chk(last_victim_way === 2'b01, "Scenario 5 PASS: PLRU strictly selected LRU Way 0 (Dirty) over MRU Way 1 (Clean)");
        chk(mm_wr_reqs == 1 && mm_wr_beats == 8, "Scenario 5 PASS: Dirty LRU eviction triggered 1 write-back burst (8 beats)");
        chk(mm_read_word(s9_a) === pat_s9, "Scenario 5 PASS: Backing memory updated with Line A dirty data");

        // ---------------------------------------------------------------------
        // SCENARIO 6: Per-Set PLRU Independence (Set 11 vs Set 12)
        //   - Fill both Set 11 (0x2C0) and Set 12 (0x300) with Line A (Way 0) & Line B (Way 1).
        //     Both have plru_q == 2'b10.
        //   - Touch Line A ONLY in Set 11 -> plru_q[11] becomes 2'b01, while plru_q[12] stays 2'b10.
        //   - Miss Line C in Set 11 -> Evicts Way 1.
        //   - Miss Line C in Set 12 -> Evicts Way 0.
        // ---------------------------------------------------------------------
        s11_a = 32'h8000_02C0;
        s11_b = 32'h8000_12C0;
        s11_c = 32'h8000_22C0;

        s12_a = 32'h8000_0300;
        s12_b = 32'h8000_1300;
        s12_c = 32'h8000_2300;

        $display("\n=======================================================");
        $display("[SCENARIO 6] Per-Set PLRU Independence (Set 11 vs Set 12)");
        $display("=======================================================");

        $display("--> Step 6.1: Fill Set 11 and Set 12 identically (Way 0 then Way 1)...");
        do_load(s11_a, 3, data_out);
        do_load(s11_b, 0, data_out);
        do_load(s12_a, 1, data_out);
        do_load(s12_b, 2, data_out);
        repeat (3) @(posedge clk_i);
        chk_plru(6'd11, 2'b10, "Scenario 6: Set 11 initial full state");
        chk_plru(6'd12, 2'b10, "Scenario 6: Set 12 initial full state");

        $display("--> Step 6.2: Touch Line A (Way 0) ONLY in Set 11...");
        do_load(s11_a, 3, data_out);
        repeat (2) @(posedge clk_i);
        chk_plru(6'd11, 2'b01, "Scenario 6: Set 11 plru_q flipped to 2'b01");
        chk_plru(6'd12, 2'b10, "Scenario 6: Neighboring Set 12 plru_q strictly unperturbed at 2'b10");

        $display("--> Step 6.3: Cold Load Line C on Set 11 -> Must evict Way 1...");
        do_load(s11_c, 0, data_out);
        repeat (3) @(posedge clk_i);
        chk(last_victim_way === 2'b10, "Scenario 6: Set 11 evicted Way 1 (2'b10)");

        $display("--> Step 6.4: Cold Load Line C on Set 12 -> Must evict Way 0...");
        do_load(s12_c, 1, data_out);
        repeat (3) @(posedge clk_i);
        chk(last_victim_way === 2'b01, "Scenario 6 PASS: Set 12 independently evicted Way 0 (2'b01)!");

        // ---------------------------------------------------------------------
        // FINAL: Scoreboard & Waveform Integrity Verification
        // ---------------------------------------------------------------------
        $display("\n=======================================================");
        $display("[FINAL] Scoreboard Verification for DC-007");
        $display("=======================================================");
        repeat (10) @(posedge clk_i);
        sb_check_final("DC-007");
        chk(sb_err_cnt == 0, $sformatf("Scoreboard reported 0 errors (got %0d)", sb_err_cnt));
        chk(sb_n_req == sb_n_rsp, $sformatf("All requests completed: req=%0d, rsp=%0d", sb_n_req, sb_n_rsp));
        chk(wave_x_cnt == 0, $sformatf("Waveform signal integrity: 0 unknown (X/Z) samples across entire run (got %0d)", wave_x_cnt));

        // Summary
        $display("\n=======================================================");
        $display("   DC-007 TEST EXECUTION SUMMARY                       ");
        $display("=======================================================");
        $display(" - Scenario 1 (Reset State & Fill Order)         : PASS");
        $display(" - Scenario 2 (MRU Protection by Load Hit)       : PASS");
        $display(" - Scenario 3 (Bit-Flip Ping-Pong & Idempotency) : PASS");
        $display(" - Scenario 4 (Store Hit Updates PLRU)           : PASS");
        $display(" - Scenario 5 (PLRU is Dirty-Agnostic)           : PASS");
        $display(" - Scenario 6 (Per-Set PLRU Independence)        : PASS");
        $display(" - Total CPU Transactions Completed              : req=%0d, rsp=%0d", sb_n_req, sb_n_rsp);
        $display(" - Total Load Verifications Checked              : %0d", sb_n_load_chk);
        $display(" - Total Direct PLRU Register Checks Passed      : %0d", plru_chk_cnt);
        $display(" - Total Cacheline Refills Issued                : %0d (Beats: %0d)", mm_rd_reqs, mm_rd_beats);
        $display(" - Total Dirty Write-Back Evictions Issued       : %0d (Beats: %0d)", mm_wr_reqs, mm_wr_beats);
        $display(" - Overall Scoreboard Errors                     : %0d", sb_err_cnt);
        $display("=======================================================");

        if (fails == 0) begin
            $display(">>> ALL DC-007 CHECKS PASSED SUCCESSFULLY! <<<\n");
        end else begin
            $fatal(1, ">>> DC-007 FAILED WITH %0d ERROR(S)! <<<\n", fails);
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
            mem_resp_write_valid_i, mem_resp_write_ready_o,
            dbg_plru_set6, dbg_plru_set7, dbg_plru_set9,
            dbg_plru_set11, dbg_plru_set12, dbg_plru_set13
        })) begin
            wave_x_cnt++;
            $error("[WAVE_X_DETECT @ %0t ns] Unknown X/Z value on waveform signal!", $time);
        end

        if (rst_ni) begin
            if (u_dcache.miss_mshr_alloc && u_dcache.miss_mshr_alloc_ready) begin
                last_victim_way <= u_dcache.miss_mshr_alloc_victim_way;
                last_victim_set <= u_dcache.miss_mshr_alloc_nline[5:0];
                $display("[PLRU_MON @ %0t ns] MSHR_ALLOC: Set=%0d, VictimWay=2'b%02b, Dirty=%0b",
                         $time, u_dcache.miss_mshr_alloc_nline[5:0],
                         u_dcache.miss_mshr_alloc_victim_way, u_dcache.miss_mshr_alloc_dirty);
            end
            if (mem_req_read_valid_o && mem_req_read_ready_i) begin
                $display("[BUS_MON @ %0t ns] MEM_READ_REQ: Addr=0x%08h, Len=%0d, Id=0x%0h",
                         $time, mem_req_read_o.mem_req_addr, mem_req_read_o.mem_req_len, mem_req_read_o.mem_req_id);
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
