import domino_pkg::*;
module domino_prefetcher_top (
    input  logic                  clk_i,
    input  logic                  rst_ni,
    
    // Nối với HPDcache / Bridge (nhận cả Demand Read Miss và Prefetched-Block Hit trigger)
    input  logic                  evt_cache_read_miss_i,
    input  logic [ADDR_WIDTH-1:0] miss_addr_i,
    
    // Yêu cầu Prefetch bắn ra cho HPDcache hoặc Core Arbiter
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
    
    // 3. Multi-degree Replay FSM & Lookup Control (Degree <= 4: 1 initial + up to 3 extra on MHT-2)
    logic                  deg0_pending_q;
    logic [ADDR_WIDTH-1:0] trig_addr_q;
    logic                  chain_active_q;
    logic [1:0]            chain_cnt_q;
    logic [ADDR_WIDTH-1:0] chain_prev_q;
    logic [ADDR_WIDTH-1:0] chain_first_q;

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
                            (mht2_data != chain_prev_q) &&
                            (mht2_data != chain_first_q) &&
                            (mht2_data != trig_addr_q);

    always_comb begin
        chain_lookup_en    = 1'b0;
        chain_lookup_older = '0;
        chain_lookup_newer = '0;

        // Chỉ thực hiện tra cứu nối tiếp trên MHT-2 khi không có trigger mới từ CPU (Replay > Record)
        if (!miss_detected) begin
            if (deg0_hit && (deg0_pred_addr != '0) && (deg0_pred_addr != trig_addr_q)) begin
                chain_lookup_en    = 1'b1;
                chain_lookup_older = trig_addr_q;
                chain_lookup_newer = deg0_pred_addr;
            end else if (chain_step_hit && (chain_cnt_q < 2'(MAX_EXTRA_DEGREE))) begin
                chain_lookup_en    = 1'b1;
                chain_lookup_older = chain_prev_q;
                chain_lookup_newer = mht2_data;
            end
        end
    end

    // 4. Hash & Tag cho MHT1 và MHT2 (Tách biệt đường Đọc và Ghi)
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

    // 5. Bảng MHT1 & MHT2 (Kèm kiểm tra Tag & Ưu tiên Replay)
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
    
    // 6. Cấp quyền ưu tiên (MHT-2 > MHT-1 ở Degree 0, và chỉ dùng MHT-2 ở Degree 1..3)
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            pref_req_o.valid     <= 1'b0;
            pref_req_o.pref_addr <= '0;
            deg0_pending_q       <= 1'b0;
            trig_addr_q          <= '0;
            chain_active_q       <= 1'b0;
            chain_cnt_q          <= 2'd0;
            chain_prev_q         <= '0;
            chain_first_q        <= '0;
        end else begin
            deg0_pending_q <= miss_detected;
            if (miss_detected) begin
                trig_addr_q <= curr_miss_addr;
            end

            // Phát yêu cầu Prefetch ra ngoài (Degree 0 hoặc Multi-degree MHT-2)
            if (deg0_hit && (deg0_pred_addr != '0) && (deg0_pred_addr != trig_addr_q)) begin
                pref_req_o.valid     <= 1'b1;
                pref_req_o.pref_addr <= deg0_pred_addr;
            end else if (!deg0_pending_q && chain_step_hit) begin
                pref_req_o.valid     <= 1'b1;
                pref_req_o.pref_addr <= mht2_data;
            end else begin
                pref_req_o.valid     <= 1'b0;
            end

            // Cập nhật trạng thái chuỗi Multi-degree MHT-2 (tối đa +3 extra prefetches)
            if (miss_detected) begin
                chain_active_q <= 1'b0;
                chain_cnt_q    <= 2'd0;
            end else if (deg0_hit && (deg0_pred_addr != '0) && (deg0_pred_addr != trig_addr_q)) begin
                chain_active_q <= 1'b1;
                chain_cnt_q    <= 2'd1;
                chain_prev_q   <= deg0_pred_addr;
                chain_first_q  <= deg0_pred_addr;
            end else if (chain_active_q) begin
                if (chain_step_hit && (chain_cnt_q < 2'(MAX_EXTRA_DEGREE))) begin
                    chain_cnt_q  <= chain_cnt_q + 2'd1;
                    chain_prev_q <= mht2_data;
                end else begin
                    chain_active_q <= 1'b0;
                    chain_cnt_q    <= 2'd0;
                end
            end
        end
    end
endmodule
