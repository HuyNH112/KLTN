// Auto-generated 4-pin DE2 EP2C35 Characterization Wrapper for l2_axi_arbiter
// Preserves 100% of l2_axi_arbiter logic via registered shift-in (50b) and XOR-out (137b)
module de2_b4_adapters_top (
    input  wire CLOCK_50,
    input  wire KEY0,
    input  wire SW0,
    output reg  LEDR0
);
    reg [49:0] in_sr;
    wire [136:0] out_bus;
    always @(posedge CLOCK_50 or negedge KEY0) begin
        if (!KEY0) in_sr <= 0;
        else       in_sr <= {in_sr[48:0], SW0 ^ ^out_bus};
    end
    always @(posedge CLOCK_50 or negedge KEY0) begin
        if (!KEY0) LEDR0 <= 1'b0;
        else       LEDR0 <= ^out_bus;
    end
    l2_axi_arbiter u_dut (
        .clk_i (CLOCK_50),
        .rst_ni (KEY0),
        .ic_mem_req_i (in_sr[0]),
        .ic_mem_addr_i (in_sr[32:1]),
        .ic_mem_we_i (in_sr[33]),
        .ic_mem_rready_i (in_sr[34]),
        .dc_mem_req_read_valid_i (in_sr[35]),
        .dc_mem_resp_read_ready_i (in_sr[36]),
        .dc_mem_req_write_valid_i (in_sr[37]),
        .dc_mem_req_write_data_valid_i (in_sr[38]),
        .dc_mem_resp_write_ready_i (in_sr[39]),
        .axi_arready_i (in_sr[40]),
        .axi_rvalid_i (in_sr[41]),
        .axi_rresp_i (in_sr[43:42]),
        .axi_rlast_i (in_sr[44]),
        .axi_awready_i (in_sr[45]),
        .axi_wready_i (in_sr[46]),
        .axi_bvalid_i (in_sr[47]),
        .axi_bresp_i (in_sr[49:48]),
        .ic_mem_ack_o (out_bus[0]),
        .ic_mem_rvalid_o (out_bus[1]),
        .ic_mem_rdata_o (out_bus[65:2]),
        .ic_mem_err_o (out_bus[66]),
        .ic_mem_rlast_o (out_bus[67]),
        .dc_mem_req_read_ready_o (out_bus[68]),
        .dc_mem_resp_read_valid_o (out_bus[69]),
        .dc_mem_req_write_ready_o (out_bus[70]),
        .dc_mem_req_write_data_ready_o (out_bus[71]),
        .dc_mem_resp_write_valid_o (out_bus[72]),
        .axi_arvalid_o (out_bus[73]),
        .axi_arlen_o (out_bus[81:74]),
        .axi_arsize_o (out_bus[84:82]),
        .axi_arburst_o (out_bus[86:85]),
        .axi_arlock_o (out_bus[87]),
        .axi_arcache_o (out_bus[91:88]),
        .axi_arprot_o (out_bus[94:92]),
        .axi_arqos_o (out_bus[98:95]),
        .axi_arregion_o (out_bus[102:99]),
        .axi_rready_o (out_bus[103]),
        .axi_awvalid_o (out_bus[104]),
        .axi_awlen_o (out_bus[112:105]),
        .axi_awsize_o (out_bus[115:113]),
        .axi_awburst_o (out_bus[117:116]),
        .axi_awlock_o (out_bus[118]),
        .axi_awcache_o (out_bus[122:119]),
        .axi_awprot_o (out_bus[125:123]),
        .axi_awqos_o (out_bus[129:126]),
        .axi_awregion_o (out_bus[133:130]),
        .axi_wvalid_o (out_bus[134]),
        .axi_wlast_o (out_bus[135]),
        .axi_bready_o (out_bus[136])
    );
endmodule
