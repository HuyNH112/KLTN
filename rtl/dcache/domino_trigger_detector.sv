import domino_pkg::*;
module domino_trigger_detector (
    input  logic                  clk_i,
    input  logic                  rst_ni,
    // Giao tiếp với HPDcache / Bridge events (Demand Read Miss hoặc Prefetched-Block Hit)
    input  logic                  evt_cache_read_miss_i,
    input  logic [ADDR_WIDTH-1:0] miss_addr_i,
    
    output logic                  miss_detected_o,
    output logic [ADDR_WIDTH-1:0] miss_addr_o
);
    // Bắt sườn lên hoặc khi địa chỉ trigger thay đổi ở chu kỳ liên tiếp
    logic                  miss_q;
    logic [ADDR_WIDTH-1:0] miss_addr_q;

    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            miss_q      <= 1'b0;
            miss_addr_q <= '0;
        end else begin
            miss_q      <= evt_cache_read_miss_i;
            if (evt_cache_read_miss_i) begin
                miss_addr_q <= miss_addr_i;
            end
        end
    end
    
    assign miss_detected_o = evt_cache_read_miss_i && (!miss_q || (miss_addr_i != miss_addr_q));
    assign miss_addr_o     = miss_addr_i;
endmodule
