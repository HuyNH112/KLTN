// =============================================================================
// dcache_requester_bfm.svh: Requester Bus Functional Model (BFM) for HPDcache
// Task-based requester driver and response receiver for DC-R09 compliance.
// Include inside testbench module after dcache_native_dut.svh.
// =============================================================================

`ifndef DCACHE_REQUESTER_BFM_SVH_
`define DCACHE_REQUESTER_BFM_SVH_

// Response capture queue for asynchronous monitoring
hpdcache_rsp_t g_rsp_queue [Cfg.u.nRequesters][$];

// -----------------------------------------------------------------------------
// Initialize all requester ports to deterministic idle state
// -----------------------------------------------------------------------------
task automatic requester_init();
    for (int unsigned k = 0; k < Cfg.u.nRequesters; k++) begin
        core_req_valid_i[k] = 1'b0;
        core_req_abort_i[k] = 1'b0;
        core_req_tag_i[k]   = '0;
        core_req_pma_i[k]   = '0;
        core_req_i[k]       = '0;
        g_rsp_queue[k].delete();
    end
endtask

// -----------------------------------------------------------------------------
// Core Request Generation Task (DC-R09)
// Drives physical request with stable payload until core_req_ready_o handshake.
// -----------------------------------------------------------------------------
task automatic send_request(
    input int unsigned                      port,
    input logic [31:0]                      addr,
    input hpdcache_pkg::hpdcache_req_op_t   op,
    input hpdcache_pkg::hpdcache_req_size_t size,
    input hpdcache_req_data_t               wdata,
    input hpdcache_req_be_t                 be,
    input hpdcache_req_tid_t                tid = '0,
    input logic                             need_rsp = 1'b1,
    input logic                             uncacheable = 1'b0,
    input int unsigned                      max_wait_cycles = 200
);
    hpdcache_req_t req;
    int unsigned wait_cnt;

    // Build physical request structure
    req = '0;
    req.addr_offset  = addr[Cfg.reqOffsetWidth-1:0];
    req.addr_tag     = addr[31:Cfg.reqOffsetWidth];
    req.wdata        = wdata;
    req.op           = op;
    req.be           = be;
    req.size         = size;
    req.sid          = hpdcache_req_sid_t'(port);
    req.tid          = tid;
    req.need_rsp     = need_rsp;
    req.phys_indexed = 1'b1;

    // PMA configuration
    req.pma.uncacheable    = uncacheable;
    req.pma.io             = 1'b0;
    req.pma.wr_policy_hint = hpdcache_pkg::HPDCACHE_WR_POLICY_WB;

    // Drive request onto core_req_i at posedge clock using NBA
    @(posedge clk_i);
    core_req_valid_i[port] <= 1'b1;
    core_req_i[port]       <= req;
    core_req_abort_i[port] <= 1'b0;
    core_req_tag_i[port]   <= req.addr_tag;
    core_req_pma_i[port]   <= req.pma;

    // Hold payload stable until a clock edge where core_req_ready_o is asserted
    wait_cnt = 0;
    do begin
        @(posedge clk_i);
        wait_cnt++;
        if (wait_cnt >= max_wait_cycles) begin
            $fatal(1, "[DC-R09 ERROR] Requester port %0d hung waiting for core_req_ready_o after %0d cycles (addr=0x%08h)!",
                   port, max_wait_cycles, addr);
        end
    end while (core_req_ready_o[port] !== 1'b1);

    // Handshake completed at this clock edge -> deassert valid immediately
    core_req_valid_i[port] <= 1'b0;
    core_req_i[port]       <= '0;
    core_req_tag_i[port]   <= '0;
    core_req_pma_i[port]   <= '0;
endtask

// -----------------------------------------------------------------------------
// Convenience task for LOAD operation
// -----------------------------------------------------------------------------
task automatic send_load(
    input int unsigned                    port,
    input logic [31:0]                    addr,
    input hpdcache_pkg::hpdcache_req_size_t size = 3'b011, // 8 bytes (64-bit)
    input hpdcache_req_tid_t              tid = '0,
    input logic                           uncacheable = 1'b0
);
    hpdcache_req_be_t be;
    case (size)
        3'b000: be = 8'h01 << addr[2:0]; // 1 byte
        3'b001: be = 8'h03 << addr[2:0]; // 2 bytes
        3'b010: be = 8'h0F << addr[2:0]; // 4 bytes
        3'b011: be = 8'hFF;             // 8 bytes
        default: be = 8'hFF;
    endcase

    send_request(
        .port(port),
        .addr(addr),
        .op(hpdcache_pkg::HPDCACHE_REQ_LOAD),
        .size(size),
        .wdata('0),
        .be(be),
        .tid(tid),
        .need_rsp(1'b1),
        .uncacheable(uncacheable)
    );
endtask

// -----------------------------------------------------------------------------
// Convenience task for STORE operation
// -----------------------------------------------------------------------------
task automatic send_store(
    input int unsigned                    port,
    input logic [31:0]                    addr,
    input hpdcache_req_data_t             wdata,
    input hpdcache_req_be_t               be = 8'hFF,
    input hpdcache_pkg::hpdcache_req_size_t size = 3'b011, // 8 bytes
    input hpdcache_req_tid_t              tid = '0,
    input logic                           uncacheable = 1'b0
);
    send_request(
        .port(port),
        .addr(addr),
        .op(hpdcache_pkg::HPDCACHE_REQ_STORE),
        .size(size),
        .wdata(wdata),
        .be(be),
        .tid(tid),
        .need_rsp(1'b1),
        .uncacheable(uncacheable)
    );
endtask

// -----------------------------------------------------------------------------
// Background Response Monitor: capture core_rsp_o pulses into g_rsp_queue
// -----------------------------------------------------------------------------
always_ff @(posedge clk_i) begin
    if (rst_ni) begin
        for (int unsigned k = 0; k < Cfg.u.nRequesters; k++) begin
            if (core_rsp_valid_o[k]) begin
                g_rsp_queue[k].push_back(core_rsp_o[k]);
            end
        end
    end
end

// -----------------------------------------------------------------------------
// Synchronous task to wait for and retrieve response from queue
// -----------------------------------------------------------------------------
task automatic wait_response(
    input  int unsigned      port,
    output hpdcache_rsp_t    rsp,
    input  int unsigned      max_wait_cycles = 500
);
    int unsigned wait_cnt = 0;
    while (g_rsp_queue[port].size() == 0) begin
        @(posedge clk_i);
        wait_cnt++;
        if (wait_cnt >= max_wait_cycles) begin
            $fatal(1, "[DC-R09 ERROR] Timeout waiting for core_rsp on port %0d after %0d cycles!",
                   port, max_wait_cycles);
        end
    end
    rsp = g_rsp_queue[port].pop_front();
endtask

`endif // DCACHE_REQUESTER_BFM_SVH_
