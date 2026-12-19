// Auto-generated 4-pin DE2 EP2C35 Characterization Wrapper for de2_hpdcache_wrap
// Preserves 100% of de2_hpdcache_wrap logic via registered shift-in (20b) and XOR-out (12b)
module de2_b3_hpdcache_top (
    input  wire CLOCK_50,
    input  wire KEY0,
    input  wire SW0,
    output reg  LEDR0
);
    reg [19:0] in_sr;
    wire [11:0] out_bus;
    always @(posedge CLOCK_50 or negedge KEY0) begin
        if (!KEY0) in_sr <= 0;
        else       in_sr <= {in_sr[18:0], SW0 ^ ^out_bus};
    end
    always @(posedge CLOCK_50 or negedge KEY0) begin
        if (!KEY0) LEDR0 <= 1'b0;
        else       LEDR0 <= ^out_bus;
    end
    de2_hpdcache_wrap u_dut (
        .clk_i (CLOCK_50),
        .rst_ni (KEY0),
        .wbuf_flush_i (in_sr[0]),
        .core_req_valid_i (in_sr[2:1]),
        .core_req_abort_i (in_sr[4:3]),
        .core_req_pma_i (in_sr[14:5]),
        .mem_req_read_ready_i (in_sr[15]),
        .mem_resp_read_valid_i (in_sr[16]),
        .mem_req_write_ready_i (in_sr[17]),
        .mem_req_write_data_ready_i (in_sr[18]),
        .mem_resp_write_valid_i (in_sr[19]),
        .core_req_ready_o (out_bus[1:0]),
        .core_rsp_valid_o (out_bus[3:2]),
        .mem_req_read_valid_o (out_bus[4]),
        .mem_resp_read_ready_o (out_bus[5]),
        .mem_req_write_valid_o (out_bus[6]),
        .mem_req_write_data_valid_o (out_bus[7]),
        .mem_resp_write_ready_o (out_bus[8]),
        .wbuf_empty_o (out_bus[9]),
        .evt_cache_read_miss_o (out_bus[10]),
        .evt_cache_write_miss_o (out_bus[11])
    );
endmodule
