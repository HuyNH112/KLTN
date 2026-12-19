// =============================================================================
// domino_history_buffers.sv (Area-Optimized)
// Stores 26-bit cacheline addresses [31:6] for PreMiss & Pre2Miss.
// =============================================================================
import domino_pkg::*;
module domino_history_buffers (
    input  logic                  clk_i,
    input  logic                  rst_ni,
    input  logic                  update_en_i,
    input  logic [ADDR_WIDTH-1:0] curr_miss_i,

    output logic [ADDR_WIDTH-1:0] pre_miss_o,
    output logic [ADDR_WIDTH-1:0] pre2_miss_o
);
    logic [LINE_ADDR_WIDTH-1:0] pre_line_q;
    logic [LINE_ADDR_WIDTH-1:0] pre2_line_q;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            pre_line_q  <= '0;
            pre2_line_q <= '0;
        end else if (update_en_i) begin
            pre2_line_q <= pre_line_q;
            pre_line_q  <= curr_miss_i[ADDR_WIDTH-1:LINE_OFFSET_BITS];
        end
    end

    assign pre_miss_o  = {pre_line_q,  {LINE_OFFSET_BITS{1'b0}}};
    assign pre2_miss_o = {pre2_line_q, {LINE_OFFSET_BITS{1'b0}}};
endmodule
