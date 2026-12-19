// =============================================================================
// domino_trigger_detector.sv (Area-Optimized)
// Tracks 26-bit cacheline address [31:6] instead of 32-bit word address.
// =============================================================================
import domino_pkg::*;
module domino_trigger_detector (
    input  logic                  clk_i,
    input  logic                  rst_ni,
    input  logic                  evt_cache_read_miss_i,
    input  logic [ADDR_WIDTH-1:0] miss_addr_i,

    output logic                  miss_detected_o,
    output logic [ADDR_WIDTH-1:0] miss_addr_o
);
    logic                       miss_q;
    logic [LINE_ADDR_WIDTH-1:0] miss_line_q;
    wire  [LINE_ADDR_WIDTH-1:0] miss_line_in = miss_addr_i[ADDR_WIDTH-1:LINE_OFFSET_BITS];

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            miss_q      <= 1'b0;
            miss_line_q <= '0;
        end else begin
            miss_q <= evt_cache_read_miss_i;
            if (evt_cache_read_miss_i) begin
                miss_line_q <= miss_line_in;
            end
        end
    end

    assign miss_detected_o = evt_cache_read_miss_i && (!miss_q || (miss_line_in != miss_line_q));
    assign miss_addr_o     = {miss_line_in, {LINE_OFFSET_BITS{1'b0}}};
endmodule
