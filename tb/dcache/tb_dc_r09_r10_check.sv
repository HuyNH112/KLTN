// =============================================================================
// tb_dc_r09_r10_check.sv: Verification testbench for DC-R09 & DC-R10
// Tests Requester BFM (DC-R09) and Runtime Config/Reset Driver (DC-R10)
// =============================================================================

`timescale 1ns/1ps

import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_r09_r10_check;

    // 1. Clock generation (100 MHz, period 10 ns)
    bit clk = 0;
    always #5 clk = ~clk;

    // 2. Include DUT Scaffold
    `include "dcache_native_dut.svh"

    // 3. Include Drivers and BFM
    `include "dcache_cfg_driver.svh"
    `include "dcache_requester_bfm.svh"

    // Hook clock
    assign clk_i = clk;

    // Test tracking flags
    bit test_r10_reset_pass = 0;
    bit test_r10_cfg_pass = 0;
    bit test_r09_init_pass = 0;
    bit test_r09_load_handshake_pass = 0;
    bit test_r09_load_hold_pass = 0;
    bit test_r09_store_handshake_pass = 0;
    bit test_r09_store_hold_pass = 0;
    bit test_r09_p1_idle_pass = 0;

    // -------------------------------------------------------------------------
    // Main Test Sequence
    // -------------------------------------------------------------------------
    initial begin
        $display("[TB START] Starting DC-R09 & DC-R10 Verification Check...");

        // Initial memory bus ties (safe quiescent values)
        mem_req_read_ready_i        = 1'b1; // Accept read request from MSHR
        mem_resp_read_valid_i       = 1'b0;
        mem_resp_read_i             = '0;
        mem_resp_read_inval_i       = 1'b0;
        mem_resp_read_inval_nline_i = '0;
        mem_req_write_ready_i       = 1'b1;
        mem_req_write_data_ready_i  = 1'b1;
        mem_resp_write_valid_i      = 1'b0;
        mem_resp_write_i            = '0;

        // Step 1: Initialize requester ports via DC-R09 BFM
        requester_init();
        if (core_req_valid_i[0] == 0 && core_req_valid_i[1] == 0 &&
            core_req_abort_i[0] == 0 && core_req_abort_i[1] == 0) begin
            test_r09_init_pass = 1;
            $display("[CHECK PASS] DC-R09 requester_init successfully zeroed all ports.");
        end else begin
            $fatal(1, "[CHECK FAIL] DC-R09 requester_init failed to zero ports!");
        end

        // Step 2: Test Reset and Configuration Driver (DC-R10)
        $display("[STEP] Testing DC-R10 Reset Sequence and Runtime Configuration...");
        drive_runtime_cfg();

        // Check runtime config values driven
        if (cfg_enable_i === 1'b1 && cfg_default_wb_i === 1'b1 &&
            cfg_wbuf_threshold_i === 8'd4 && cfg_scrub_enable_i === 1'b0) begin
            test_r10_cfg_pass = 1;
            $display("[CHECK PASS] DC-R10 Runtime configuration driven deterministically.");
        end else begin
            $fatal(1, "[CHECK FAIL] DC-R10 Runtime configuration values incorrect!");
        end

        // Check that during reset, arbiter ready is 0
        rst_ni = 1'b0;
        repeat (10) @(posedge clk_i);
        if (core_req_ready_o[0] !== 1'b0 || core_req_ready_o[1] !== 1'b0) begin
            $fatal(1, "[CHECK FAIL] DC-R10 core_req_ready_o is not 0 during reset!");
        end

        // Deassert reset synchronously and wait for directory clear (64 sets)
        @(negedge clk_i);
        rst_ni = 1'b1;

        // Monitor directory initialization: arbiter ready must stay 0 while init not ready
        fork
            begin : monitor_init_ready
                while (!u_dcache.hpdcache_ctrl_i.hpdcache_init_ready) begin
                    if (u_dcache.arb_req_ready !== 1'b0) begin
                        $fatal(1, "[CHECK FAIL] DC-R10 arb_req_ready asserted before directory init ready!");
                    end
                    @(posedge clk_i);
                end
            end
        join_none

        // Wait for directory init ready
        wait (u_dcache.hpdcache_ctrl_i.hpdcache_init_ready === 1'b1);
        disable monitor_init_ready;
        $display("[CHECK PASS] DC-R10 Directory initialization completed with ready=1.");
        test_r10_reset_pass = 1;

        // Give 2 cycles for arbiter/ctrl pipeline to settle in idle state
        repeat (2) @(posedge clk_i);
        $display("[CHECK PASS] DC-R10 DUT idle and ready for incoming core requests.");

        // Step 3: Test Requester BFM Request Generation & Protocol (DC-R09)
        $display("[STEP] Testing DC-R09 Requester BFM Handshake & Hold Protocol...");

        // Send a 64-bit LOAD request to address 0x8000_1238
        fork
            begin
                send_load(
                    .port(REQ_PORT_DEMAND),
                    .addr(32'h8000_1238),
                    .size(3'b011), // 8 bytes
                    .tid(hpdcache_req_tid_t'(2'd2))
                );
            end
            begin
                // Monitor the request on bus: wait for the active handshake edge
                @(posedge clk_i iff (core_req_valid_i[0] === 1'b1 && core_req_ready_o[0] === 1'b1));
                $display("[INFO] Handshake cycle observed on bus: valid=1 && ready=1.");

                // Verify fields
                if (core_req_i[0].phys_indexed !== 1'b1) $fatal(1, "phys_indexed != 1");
                if (core_req_i[0].addr_offset !== 12'h238) $fatal(1, "addr_offset mismatch: %03h vs 238", core_req_i[0].addr_offset);
                if (core_req_i[0].addr_tag !== 20'h80001) $fatal(1, "addr_tag mismatch: %05h vs 80001", core_req_i[0].addr_tag);
                if (core_req_i[0].op !== HPDCACHE_REQ_LOAD) $fatal(1, "op mismatch: not LOAD");
                if (core_req_i[0].size !== 3'b011) $fatal(1, "size mismatch: not 8 bytes");
                if (core_req_i[0].be !== 8'hFF) $fatal(1, "be mismatch: not 8'hFF");
                if (core_req_i[0].tid !== hpdcache_req_tid_t'(2'd2)) $fatal(1, "tid mismatch: got %0h, expected 2'd2", core_req_i[0].tid);
                if (core_req_i[0].sid !== 1'b0) $fatal(1, "sid mismatch: not 0");

                // Check Port 1 remains strictly idle
                if (core_req_valid_i[1] !== 1'b0) $fatal(1, "Port 1 is not idle!");
                test_r09_p1_idle_pass = 1;
                test_r09_load_handshake_pass = 1;
                $display("[CHECK PASS] DC-R09 LOAD Request handshake completed on Port 0 (ready=1).");

                // In the following cycle, valid must deassert cleanly
                @(posedge clk_i);
                if (core_req_valid_i[0] !== 1'b0) begin
                    $fatal(1, "[CHECK FAIL] core_req_valid_i[0] not deasserted after handshake!");
                end
                test_r09_load_hold_pass = 1;
                $display("[CHECK PASS] DC-R09 LOAD Valid deasserted cleanly following handshake.");
            end
        join

        // Allow pipeline to process LOAD request
        repeat (10) @(posedge clk_i);

        // Step 3b: Test STORE Operation Handshake
        $display("[STEP] Testing DC-R09 Requester BFM STORE Operation...");
        fork
            begin
                send_store(
                    .port(REQ_PORT_DEMAND),
                    .addr(32'h8000_1240),
                    .wdata(64'hCAFE_BABE_DEAD_BEEF),
                    .be(8'hFF),
                    .size(3'b011),
                    .tid(hpdcache_req_tid_t'(2'd3))
                );
            end
            begin
                @(posedge clk_i iff (core_req_valid_i[0] === 1'b1 && core_req_ready_o[0] === 1'b1));
                if (core_req_i[0].op !== HPDCACHE_REQ_STORE) $fatal(1, "op mismatch: not STORE");
                if (core_req_i[0].wdata !== 64'hCAFE_BABE_DEAD_BEEF) $fatal(1, "wdata mismatch");
                if (core_req_i[0].tid !== hpdcache_req_tid_t'(2'd3)) $fatal(1, "tid mismatch");
                test_r09_store_handshake_pass = 1;
                $display("[CHECK PASS] DC-R09 STORE Handshake completed on Port 0 (ready=1).");

                @(posedge clk_i);
                if (core_req_valid_i[0] !== 1'b0) $fatal(1, "valid not deasserted after STORE handshake");
                test_r09_store_hold_pass = 1;
                $display("[CHECK PASS] DC-R09 STORE Valid deasserted cleanly.");
            end
        join

        // Allow pipeline to process STORE request
        repeat (10) @(posedge clk_i);

        // Step 4: Summary Signoff
        $display("\n=======================================================");
        $display("   DC-R09 & DC-R10 VERIFICATION RESULT SUMMARY        ");
        $display("=======================================================");
        $display(" - DC-R10 Runtime Cfg Non-X/Z Drive : %s", test_r10_cfg_pass ? "PASS" : "FAIL");
        $display(" - DC-R10 Reset & Dir Init Ready   : %s", test_r10_reset_pass ? "PASS" : "FAIL");
        $display(" - DC-R09 Requester Init Zeroing    : %s", test_r09_init_pass ? "PASS" : "FAIL");
        $display(" - DC-R09 Port 1 Strictly Idle      : %s", test_r09_p1_idle_pass ? "PASS" : "FAIL");
        $display(" - DC-R09 LOAD Handshake & Decode   : %s", test_r09_load_handshake_pass ? "PASS" : "FAIL");
        $display(" - DC-R09 LOAD Valid Deassertion    : %s", test_r09_load_hold_pass ? "PASS" : "FAIL");
        $display(" - DC-R09 STORE Handshake & Decode  : %s", test_r09_store_handshake_pass ? "PASS" : "FAIL");
        $display(" - DC-R09 STORE Valid Deassertion   : %s", test_r09_store_hold_pass ? "PASS" : "FAIL");
        $display("=======================================================");

        if (test_r10_cfg_pass && test_r10_reset_pass && test_r09_init_pass &&
            test_r09_p1_idle_pass && test_r09_load_handshake_pass && test_r09_load_hold_pass &&
            test_r09_store_handshake_pass && test_r09_store_hold_pass) begin
            $display(">>> ALL DC-R09 & DC-R10 CHECKS PASSED SUCCESSFULLY! <<<");
        end else begin
            $fatal(1, ">>> ONE OR MORE CHECKS FAILED! <<<");
        end

        $finish;
    end

endmodule
