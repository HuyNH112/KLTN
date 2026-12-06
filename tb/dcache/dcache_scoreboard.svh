// =============================================================================
// dcache_scoreboard.svh (DC-R12): Port-0 reference-model scoreboard
// Requires dcache_memory_model.svh included first (uses mm_read_word).
// - Shadow memory (byte-accurate via 64-bit words) = memory backing + stores
// - Captures req at valid&&ready, checks rsp matched by TID (out-of-order safe)
// - Checks: unknown TID, TID reuse while in flight, error flag, load data
// - sb_check_final(): no pending, error count == 0
// Supported: 64-bit aligned LOAD/STORE, size<=8 within a word (baseline).
// =============================================================================
`ifndef DCACHE_SCOREBOARD_SVH_
`define DCACHE_SCOREBOARD_SVH_

typedef struct {
    logic [31:0]  addr;
    logic         is_load;
    logic [7:0]   be;
    logic [63:0]  exp_data;   // loads: expected full word snapshot at issue
} sb_pend_t;

logic [63:0] sb_shadow [logic [28:0]];
sb_pend_t    sb_pend   [hpdcache_req_tid_t];
int unsigned sb_n_req, sb_n_rsp, sb_n_load_chk, sb_err_cnt;

function automatic logic [63:0] sb_read_word(input logic [31:0] addr);
    logic [28:0] k = addr[31:3];
    return sb_shadow.exists(k) ? sb_shadow[k] : mm_read_word(addr);
endfunction

task automatic sb_reset();
    sb_shadow.delete(); sb_pend.delete();
    sb_n_req = 0; sb_n_rsp = 0; sb_n_load_chk = 0; sb_err_cnt = 0;
endtask

// Preload backing memory and shadow consistently (call before traffic)
task automatic sb_preload(input logic [31:0] addr, input logic [63:0] data);
    mm_store[addr[31:3]]   = data;
endtask

task automatic sb_fail(input string msg);
    sb_err_cnt++;
    $error("[SB] %s", msg);
endtask

always @(posedge clk_i) begin
    if (rst_ni) begin
        // request capture (port 0 only; port 1 must stay idle)
        if (core_req_valid_i[1]) sb_fail("port 1 (prefetch) valid asserted in baseline");
        if (core_req_valid_i[0] && core_req_ready_o[0]) begin
            automatic hpdcache_req_t r = core_req_i[0];
            sb_pend_t p;
            automatic logic [31:0] a = {r.addr_tag, r.addr_offset};
            logic [63:0] w;
            p.addr = a; p.be = r.be[0]; p.is_load = (r.op == hpdcache_pkg::HPDCACHE_REQ_LOAD);
            if (!(r.op inside {hpdcache_pkg::HPDCACHE_REQ_LOAD, hpdcache_pkg::HPDCACHE_REQ_STORE}))
                sb_fail($sformatf("unsupported op %0d", r.op));
            if (sb_pend.exists(r.tid)) sb_fail($sformatf("TID %0d reused while in flight", r.tid));
            w = sb_read_word(a);
            if (p.is_load) p.exp_data = w;
            else begin
                for (int b = 0; b < 8; b++) if (r.be[0][b]) w[8*b +: 8] = r.wdata[0][8*b +: 8];
                sb_shadow[a[31:3]] = w;
                p.exp_data = '0;
            end
            sb_pend[r.tid] = p;
            sb_n_req++;
        end
        // response check
        if (core_rsp_valid_o[0]) begin
            automatic hpdcache_rsp_t s = core_rsp_o[0];
            sb_n_rsp++;
            if (!sb_pend.exists(s.tid)) sb_fail($sformatf("rsp with unknown TID %0d", s.tid));
            else begin
                automatic sb_pend_t p = sb_pend[s.tid];
                if (s.error)   sb_fail($sformatf("rsp error flag, TID %0d addr %08h", s.tid, p.addr));
                if (s.aborted) sb_fail($sformatf("rsp aborted flag, TID %0d", s.tid));
                if (p.is_load) begin
                    for (int b = 0; b < 8; b++)
                        if (p.be[b] && s.rdata[0][8*b +: 8] !== p.exp_data[8*b +: 8])
                            sb_fail($sformatf("LOAD data mismatch addr %08h byte %0d got %02h exp %02h",
                                    p.addr, b, s.rdata[0][8*b +: 8], p.exp_data[8*b +: 8]));
                    sb_n_load_chk++;
                end
                sb_pend.delete(s.tid);
            end
        end
    end
end

task automatic sb_check_final(input string tag = "SB");
    if (sb_pend.num() != 0) sb_fail($sformatf("%s: %0d requests without response", tag, sb_pend.num()));
    if (mm_err_cnt != 0)    sb_fail($sformatf("%s: memory model errors=%0d", tag, mm_err_cnt));
    $display("[%s] req=%0d rsp=%0d load_checked=%0d errors=%0d", tag, sb_n_req, sb_n_rsp, sb_n_load_chk, sb_err_cnt);
endtask

`endif // DCACHE_SCOREBOARD_SVH_
