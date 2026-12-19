// =============================================================================
// domino_prefetcher_top.sv (Area-Optimized)
// Preserves full MHT-1 + Multi-degree MHT-2 (degree <= 4) functionality while
// storing 26-bit cacheline addresses in FSM state registers.
// =============================================================================
import domino_pkg::*;
module domino_prefetcher_top (
    input  logic                  clk_i,
    input  logic                  rst_ni,

    // Demand Read Miss or Prefetched-Block Hit trigger from bridge
    input  logic                  evt_cache_read_miss_i,
    input  logic [ADDR_WIDTH-1:0] miss_addr_i,

    // Prefetch request output to bridge
    output domino_pref_req_t      pref_req_o
);

    logic                  miss_detected;
    logic [ADDR_WIDTH-1:0] curr_miss_addr;
    logic [ADDR_WIDTH-1:0] pre_miss, pre2_miss;

    // 1. Trigger Detector
    domino_trigger_detector u_trigger (
        .clk_i                 (clk_i),
        .rst_ni                (rst_ni),
        .evt_cache_read_miss_i (evt_cache_read_miss_i),
        .miss_addr_i           (miss_addr_i),
        .miss_detected_o       (miss_detected),
        .miss_addr_o           (curr_miss_addr)
    );

    // 2. History Buffers (PreMiss & Pre2Miss)
    logic history_update_en;
    assign history_update_en = miss_detected && (curr_miss_addr != pre_miss);

    domino_history_buffers u_history (
        .clk_i       (clk_i),
        .rst_ni      (rst_ni),
        .update_en_i (history_update_en),
        .curr_miss_i (curr_miss_addr),
        .pre_miss_o  (pre_miss),
        .pre2_miss_o (pre2_miss)
    );

    // 3. Multi-degree Replay FSM & Lookup Control (26-bit cacheline state regs)
    logic                       deg0_pending_q;
    logic [LINE_ADDR_WIDTH-1:0] trig_line_q;
    logic                       chain_active_q;
    logic [1:0]                 chain_cnt_q;
    logic [LINE_ADDR_WIDTH-1:0] chain_prev_line_q;
    logic [LINE_ADDR_WIDTH-1:0] chain_first_line_q;

    wire [ADDR_WIDTH-1:0] trig_addr        = {trig_line_q,        {LINE_OFFSET_BITS{1'b0}}};
    wire [ADDR_WIDTH-1:0] chain_prev_addr  = {chain_prev_line_q,  {LINE_OFFSET_BITS{1'b0}}};
    wire [ADDR_WIDTH-1:0] chain_first_addr = {chain_first_line_q, {LINE_OFFSET_BITS{1'b0}}};

    logic                  mht1_valid, mht2_valid;
    logic [ADDR_WIDTH-1:0] mht1_data,  mht2_data;

    logic                  deg0_hit;
    logic [ADDR_WIDTH-1:0] deg0_pred_addr;
    logic                  chain_step_hit;
    logic                  chain_lookup_en;
    logic [ADDR_WIDTH-1:0] chain_lookup_older;
    logic [ADDR_WIDTH-1:0] chain_lookup_newer;

    assign deg0_hit       = deg0_pending_q && (mht2_valid || mht1_valid);
    assign deg0_pred_addr = mht2_valid ? mht2_data : mht1_data;

    assign chain_step_hit = chain_active_q && mht2_valid &&
                            (mht2_data != '0) &&
                            (mht2_data != chain_prev_addr) &&
                            (mht2_data != chain_first_addr) &&
                            (mht2_data != trig_addr);

    always_comb begin
        chain_lookup_en    = 1'b0;
        chain_lookup_older = '0;
        chain_lookup_newer = '0;

        if (!miss_detected) begin
            if (deg0_hit && (deg0_pred_addr != '0) && (deg0_pred_addr != trig_addr)) begin
                chain_lookup_en    = 1'b1;
                chain_lookup_older = trig_addr;
                chain_lookup_newer = deg0_pred_addr;
            end else if (chain_step_hit && (chain_cnt_q < 2'(MAX_EXTRA_DEGREE))) begin
                chain_lookup_en    = 1'b1;
                chain_lookup_older = chain_prev_addr;
                chain_lookup_newer = mht2_data;
            end
        end
    end

    // 4. Hash & Tag for MHT-1 and MHT-2
    logic [INDEX_WIDTH-1:0] write_hash_mht1, write_hash_mht2;
    logic [INDEX_WIDTH-1:0] read_hash_mht1,  read_hash_mht2;
    logic [ADDR_WIDTH-1:0]  mht2_read_addr_newer, mht2_read_addr_older;

    logic [TAG_WIDTH-1:0]   write_tag_mht1, read_tag_mht1;
    logic [TAG_WIDTH-1:0]   write_tag_mht2, read_tag_mht2;

    assign mht2_read_addr_newer = miss_detected ? curr_miss_addr : chain_lookup_newer;
    assign mht2_read_addr_older = miss_detected ? pre_miss       : chain_lookup_older;

    domino_xor_hash u_hash_write_mht1 (
        .addr_in1_i (pre_miss),
        .addr_in2_i ('0),
        .hash_idx_o (write_hash_mht1)
    );
    domino_xor_hash u_hash_write_mht2 (
        .addr_in1_i (pre_miss),
        .addr_in2_i (pre2_miss),
        .hash_idx_o (write_hash_mht2)
    );

    domino_xor_hash u_hash_read_mht1 (
        .addr_in1_i (curr_miss_addr),
        .addr_in2_i ('0),
        .hash_idx_o (read_hash_mht1)
    );
    domino_xor_hash u_hash_read_mht2 (
        .addr_in1_i (mht2_read_addr_newer),
        .addr_in2_i (mht2_read_addr_older),
        .hash_idx_o (read_hash_mht2)
    );

    assign write_tag_mht1 = domino_tag_mht1(pre_miss);
    assign read_tag_mht1  = domino_tag_mht1(curr_miss_addr);

    assign write_tag_mht2 = domino_tag_mht2(pre2_miss, pre_miss);
    assign read_tag_mht2  = domino_tag_mht2(mht2_read_addr_older, mht2_read_addr_newer);

    // 5. Compact MHT-1 & MHT-2 (256 x 38-bit each -> 1 M10K per table)
    logic mht1_write_en, mht2_write_en;
    logic mht1_read_en,  mht2_read_en;

    assign mht1_write_en = history_update_en && (pre_miss != '0);
    assign mht2_write_en = history_update_en && (pre_miss != '0) && (pre2_miss != '0);

    assign mht1_read_en  = miss_detected;
    assign mht2_read_en  = (miss_detected && (pre_miss != '0)) || chain_lookup_en;

    domino_mht_ram u_mht1 (
        .clk_i        (clk_i),
        .rst_ni       (rst_ni),
        .read_en_i    (mht1_read_en),
        .read_idx_i   (read_hash_mht1),
        .read_tag_i   (read_tag_mht1),
        .read_valid_o (mht1_valid),
        .read_data_o  (mht1_data),
        .write_en_i   (mht1_write_en),
        .write_idx_i  (write_hash_mht1),
        .write_tag_i  (write_tag_mht1),
        .write_data_i (curr_miss_addr)
    );

    domino_mht_ram u_mht2 (
        .clk_i        (clk_i),
        .rst_ni       (rst_ni),
        .read_en_i    (mht2_read_en),
        .read_idx_i   (read_hash_mht2),
        .read_tag_i   (read_tag_mht2),
        .read_valid_o (mht2_valid),
        .read_data_o  (mht2_data),
        .write_en_i   (mht2_write_en),
        .write_idx_i  (write_hash_mht2),
        .write_tag_i  (write_tag_mht2),
        .write_data_i (curr_miss_addr)
    );

    // 6. Priority output (MHT-2 > MHT-1 at Degree 0; MHT-2 chain at Degree 1..3)
    logic                       pref_valid_q;
    logic [LINE_ADDR_WIDTH-1:0] pref_line_q;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            pref_valid_q       <= 1'b0;
            pref_line_q        <= '0;
            deg0_pending_q     <= 1'b0;
            trig_line_q        <= '0;
            chain_active_q     <= 1'b0;
            chain_cnt_q        <= 2'd0;
            chain_prev_line_q  <= '0;
            chain_first_line_q <= '0;
        end else begin
            deg0_pending_q <= miss_detected;
            if (miss_detected) begin
                trig_line_q <= curr_miss_addr[ADDR_WIDTH-1:LINE_OFFSET_BITS];
            end

            if (deg0_hit && (deg0_pred_addr != '0) && (deg0_pred_addr != trig_addr)) begin
                pref_valid_q <= 1'b1;
                pref_line_q  <= deg0_pred_addr[ADDR_WIDTH-1:LINE_OFFSET_BITS];
            end else if (!deg0_pending_q && chain_step_hit) begin
                pref_valid_q <= 1'b1;
                pref_line_q  <= mht2_data[ADDR_WIDTH-1:LINE_OFFSET_BITS];
            end else begin
                pref_valid_q <= 1'b0;
            end

            if (miss_detected) begin
                chain_active_q <= 1'b0;
                chain_cnt_q    <= 2'd0;
            end else if (deg0_hit && (deg0_pred_addr != '0) && (deg0_pred_addr != trig_addr)) begin
                chain_active_q     <= 1'b1;
                chain_cnt_q        <= 2'd1;
                chain_prev_line_q  <= deg0_pred_addr[ADDR_WIDTH-1:LINE_OFFSET_BITS];
                chain_first_line_q <= deg0_pred_addr[ADDR_WIDTH-1:LINE_OFFSET_BITS];
            end else if (chain_active_q) begin
                if (chain_step_hit && (chain_cnt_q < 2'(MAX_EXTRA_DEGREE))) begin
                    chain_cnt_q       <= chain_cnt_q + 2'd1;
                    chain_prev_line_q <= mht2_data[ADDR_WIDTH-1:LINE_OFFSET_BITS];
                end else begin
                    chain_active_q <= 1'b0;
                    chain_cnt_q    <= 2'd0;
                end
            end
        end
    end

    assign pref_req_o.valid     = pref_valid_q;
    assign pref_req_o.pref_addr = {pref_line_q, {LINE_OFFSET_BITS{1'b0}}};

endmodule
