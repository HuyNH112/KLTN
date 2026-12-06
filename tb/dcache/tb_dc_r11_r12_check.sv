// tb_dc_r11_r12_check.sv: DC-R11 (memory model) + DC-R12 (scoreboard) check
`timescale 1ns/1ps
import hpdcache_pkg::*;
import dcache_tb_pkg::*;

module tb_dc_r11_r12_check;
    bit clk = 0;
    always #5 clk = ~clk;

    `include "dcache_native_dut.svh"
    `include "dcache_cfg_driver.svh"
    `include "dcache_requester_bfm.svh"
    `include "dcache_memory_model.svh"
    `include "dcache_scoreboard.svh"

    assign clk_i = clk;

    int unsigned fails = 0;
    hpdcache_rsp_t rsp;

    task automatic chk(input bit c, input string m);
        if (!c) begin fails++; $error("[CHECK FAIL] %s", m); end
        else $display("[CHECK PASS] %s", m);
    endtask

    task automatic do_load(input logic [31:0] a, input int t);
        send_load(.port(0), .addr(a), .size(3'b011), .tid(hpdcache_req_tid_t'(t)));
        wait_response(0, rsp);
        chk(rsp.tid == hpdcache_req_tid_t'(t), $sformatf("rsp tid for load %08h", a));
    endtask

    task automatic do_store(input logic [31:0] a, input logic [63:0] d, input int t);
        send_store(.port(0), .addr(a), .wdata(d), .tid(hpdcache_req_tid_t'(t)));
        wait_response(0, rsp);
        chk(rsp.tid == hpdcache_req_tid_t'(t), $sformatf("rsp tid for store %08h", a));
    endtask

    initial begin
        mm_reset();
        sb_reset();
        requester_init();
        apply_reset_and_wait_ready();
        repeat (2) @(posedge clk_i);

        // 1. cold load -> miss, one refill of 8 beats
        do_load(32'h8000_1238, 0);
        repeat (5) @(posedge clk_i);
        chk(mm_rd_reqs == 1,  $sformatf("cold load: 1 refill req (got %0d)", mm_rd_reqs));
        chk(mm_rd_beats == 8, $sformatf("cold load: 8 refill beats (got %0d)", mm_rd_beats));
        chk(rsp.rdata[0] === mm_default_word(32'h8000_1238), "cold load data == memory default pattern");

        // 2. warm load same line -> hit, no new refill
        do_load(32'h8000_1238, 1);
        do_load(32'h8000_1220, 2);
        repeat (5) @(posedge clk_i);
        chk(mm_rd_reqs == 1, $sformatf("warm loads: no extra refill (got %0d)", mm_rd_reqs));

        // 3. store hit then read back (scoreboard checks data)
        do_store(32'h8000_1238, 64'hCAFE_BABE_DEAD_BEEF, 3);
        do_load (32'h8000_1238, 0);
        chk(rsp.rdata[0] === 64'hCAFE_BABE_DEAD_BEEF, "load-after-store returns stored data");

        // 4. different line -> second refill
        do_load(32'h8000_2040, 1);
        repeat (5) @(posedge clk_i);
        chk(mm_rd_reqs == 2, $sformatf("second line: 2 refills total (got %0d)", mm_rd_reqs));

        repeat (10) @(posedge clk_i);
        sb_check_final("DC-R12");
        chk(sb_err_cnt == 0, "scoreboard errors == 0");
        chk(sb_n_rsp == sb_n_req, "every request got a response");

        if (fails == 0) $display(">>> DC-R11 & DC-R12 CHECKS PASSED <<<");
        else $fatal(1, ">>> %0d CHECK(S) FAILED <<<", fails);
        $finish;
    end

    // Event trace
    always @(posedge clk_i) if (rst_ni) begin
        if (mem_req_read_valid_o)  $display("[TR %0t] mem_rd_req v ready=%b addr=%08h len=%0d id=%0h", $time, mem_req_read_ready_i, mem_req_read_o.mem_req_addr, mem_req_read_o.mem_req_len, mem_req_read_o.mem_req_id);
        if (mem_resp_read_valid_i) $display("[TR %0t] mem_rd_rsp ready=%b last=%b id=%0h", $time, mem_resp_read_ready_o, mem_resp_read_i.mem_resp_r_last, mem_resp_read_i.mem_resp_r_id);
        if (core_rsp_valid_o[0])   $display("[TR %0t] core_rsp tid=%0d rdata=%h", $time, core_rsp_o[0].tid, core_rsp_o[0].rdata[0]);
        if (mem_req_write_valid_o) $display("[TR %0t] mem_wr_req addr=%08h len=%0d", $time, mem_req_write_o.mem_req_addr, mem_req_write_o.mem_req_len);
    end

    initial begin
        #200us;
        $fatal(1, "[TIMEOUT] tb_dc_r11_r12_check");
    end
endmodule
