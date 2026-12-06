// =============================================================================
// dcache_memory_model.svh (DC-R11): Native memory slave for HPDcache
// Include inside TB module after dcache_native_dut.svh.
// - Sparse 64-bit word store, deterministic default pattern for untouched words
// - Read channel : accept req, MEM_RD_LAT idle cycles, then (len+1) INCR beats
// - Write channel: req and data channels independent, response after all beats
// - Counters for scoreboard/test: mm_rd_reqs, mm_rd_beats, mm_wr_reqs, mm_wr_beats
// Assumption (Need RTL confirmation in DC-001): refill is INCR from line base.
// =============================================================================
`ifndef DCACHE_MEMORY_MODEL_SVH_
`define DCACHE_MEMORY_MODEL_SVH_

localparam int unsigned MEM_RD_LAT = 3;   // cycles between req accept and first beat
localparam int unsigned MEM_WR_LAT = 2;   // cycles between last data beat and resp

logic [63:0] mm_store [logic [28:0]];     // key = addr[31:3]

int unsigned mm_rd_reqs, mm_rd_beats, mm_wr_reqs, mm_wr_beats, mm_err_cnt;

typedef struct { logic [31:0] addr; int unsigned len; hpdcache_mem_id_t id; } mm_req_t;
typedef struct { logic [63:0] data; logic [7:0] be; } mm_wbeat_t;

mm_req_t    mm_rd_q [$];
mm_req_t    mm_wr_q [$];
mm_wbeat_t  mm_wd_q [$];
hpdcache_mem_id_t mm_wresp_q [$];

int unsigned mm_rd_beat_idx, mm_rd_lat_cnt, mm_wr_lat_cnt;

// Deterministic default content: unique per 8-byte word
function automatic logic [63:0] mm_default_word(input logic [31:0] addr);
    logic [31:0] a;
    a = {addr[31:3], 3'b000};
    return {a ^ 32'hA5A5_0000, a ^ 32'h0000_5A5A};
endfunction

function automatic logic [63:0] mm_read_word(input logic [31:0] addr);
    logic [28:0] k;
    k = addr[31:3];
    return mm_store.exists(k) ? mm_store[k] : mm_default_word(addr);
endfunction

task automatic mm_write_word(input logic [31:0] addr, input logic [63:0] data, input logic [7:0] be);
    logic [63:0] w;
    w = mm_read_word(addr);
    for (int b = 0; b < 8; b++) if (be[b]) w[8*b +: 8] = data[8*b +: 8];
    mm_store[addr[31:3]] = w;
endtask

task automatic mm_reset();
    mm_store.delete();
    mm_rd_q.delete(); mm_wr_q.delete(); mm_wd_q.delete(); mm_wresp_q.delete();
    mm_rd_reqs = 0; mm_rd_beats = 0; mm_wr_reqs = 0; mm_wr_beats = 0; mm_err_cnt = 0;
    mm_rd_beat_idx = 0; mm_rd_lat_cnt = 0; mm_wr_lat_cnt = 0;
    mem_req_read_ready_i        = 1'b1;
    mem_resp_read_valid_i       = 1'b0;
    mem_resp_read_i             = '0;
    mem_resp_read_inval_i       = 1'b0;
    mem_resp_read_inval_nline_i = '0;
    mem_req_write_ready_i       = 1'b1;
    mem_req_write_data_ready_i  = 1'b1;
    mem_resp_write_valid_i      = 1'b0;
    mem_resp_write_i            = '0;
endtask

task automatic mm_drive_rd_beat();
    hpdcache_mem_resp_r_t r;
    r = '0;
    r.mem_resp_r_error = hpdcache_pkg::HPDCACHE_MEM_RESP_OK;
    r.mem_resp_r_id    = mm_rd_q[0].id;
    r.mem_resp_r_data  = mm_read_word((mm_rd_q[0].addr & ~32'h7) + 8 * mm_rd_beat_idx);
    r.mem_resp_r_last  = (mm_rd_beat_idx == mm_rd_q[0].len);
    mem_resp_read_i       <= r;
    mem_resp_read_valid_i <= 1'b1;
endtask

// ---------------- Read channel ----------------
always @(posedge clk_i) begin
    if (rst_ni) begin
        if (mem_req_read_valid_o && mem_req_read_ready_i) begin
            mm_req_t q;
            q.addr = mem_req_read_o.mem_req_addr;
            q.len  = mem_req_read_o.mem_req_len;
            q.id   = mem_req_read_o.mem_req_id;
            if (mem_req_read_o.mem_req_command != hpdcache_pkg::HPDCACHE_MEM_READ) begin
                mm_err_cnt++;
                $error("[MM] non-READ command on read channel");
            end
            mm_rd_q.push_back(q);
            mm_rd_reqs++;
        end
        if (mem_resp_read_valid_i && mem_resp_read_ready_o) begin
            mm_rd_beats++;
            if (mem_resp_read_i.mem_resp_r_last) begin
                void'(mm_rd_q.pop_front());
                mem_resp_read_valid_i <= 1'b0;
                mm_rd_beat_idx = 0;
                mm_rd_lat_cnt  = 0;
            end else begin
                mm_rd_beat_idx++;
                mm_drive_rd_beat();
            end
        end else if (!mem_resp_read_valid_i && mm_rd_q.size() > 0) begin
            if (mm_rd_lat_cnt >= MEM_RD_LAT) begin
                mm_rd_beat_idx = 0;
                mm_drive_rd_beat();
                mm_rd_lat_cnt = 0;
            end else mm_rd_lat_cnt++;
        end
    end
end

// ---------------- Write channels ----------------
always @(posedge clk_i) begin
    if (rst_ni) begin
        if (mem_req_write_valid_o && mem_req_write_ready_i) begin
            mm_req_t q;
            q.addr = mem_req_write_o.mem_req_addr;
            q.len  = mem_req_write_o.mem_req_len;
            q.id   = mem_req_write_o.mem_req_id;
            if (mem_req_write_o.mem_req_command != hpdcache_pkg::HPDCACHE_MEM_WRITE) begin
                mm_err_cnt++;
                $error("[MM] non-WRITE command on write channel (atomic unsupported in baseline)");
            end
            mm_wr_q.push_back(q);
            mm_wr_reqs++;
        end
        if (mem_req_write_data_valid_o && mem_req_write_data_ready_i) begin
            mm_wbeat_t d;
            d.data = mem_req_write_data_o.mem_req_w_data;
            d.be   = mem_req_write_data_o.mem_req_w_be;
            mm_wd_q.push_back(d);
            mm_wr_beats++;
        end
        // commit when request and all its data beats are available
        while (mm_wr_q.size() > 0 && mm_wd_q.size() >= mm_wr_q[0].len + 1) begin
            automatic mm_req_t q = mm_wr_q.pop_front();
            for (int unsigned i = 0; i <= q.len; i++) begin
                automatic mm_wbeat_t d = mm_wd_q.pop_front();
                mm_write_word((q.addr & ~32'h7) + 8*i, d.data, d.be);
            end
            mm_wresp_q.push_back(q.id);
        end
        // write response
        if (mem_resp_write_valid_i && mem_resp_write_ready_o) begin
            mem_resp_write_valid_i <= 1'b0;
            mm_wr_lat_cnt = 0;
        end else if (!mem_resp_write_valid_i && mm_wresp_q.size() > 0) begin
            if (mm_wr_lat_cnt >= MEM_WR_LAT) begin
                hpdcache_mem_resp_w_t w;
                w = '0;
                w.mem_resp_w_error = hpdcache_pkg::HPDCACHE_MEM_RESP_OK;
                w.mem_resp_w_id    = mm_wresp_q.pop_front();
                mem_resp_write_i       <= w;
                mem_resp_write_valid_i <= 1'b1;
                mm_wr_lat_cnt = 0;
            end else mm_wr_lat_cnt++;
        end
    end
end

`endif // DCACHE_MEMORY_MODEL_SVH_
