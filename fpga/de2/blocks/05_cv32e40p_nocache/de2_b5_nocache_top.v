// Auto-generated 4-pin DE2 EP2C35 Characterization Wrapper for cv32e40p_nocache
// Preserves 100% of cv32e40p_nocache logic via registered shift-in (206b) and XOR-out (76b)
module de2_b5_nocache_top (
    input  wire CLOCK_50,
    input  wire KEY0,
    input  wire SW0,
    output reg  LEDR0
);
    reg [205:0] in_sr;
    wire [75:0] out_bus;
    always @(posedge CLOCK_50 or negedge KEY0) begin
        if (!KEY0) in_sr <= 0;
        else       in_sr <= {in_sr[204:0], SW0 ^ ^out_bus};
    end
    always @(posedge CLOCK_50 or negedge KEY0) begin
        if (!KEY0) LEDR0 <= 1'b0;
        else       LEDR0 <= ^out_bus;
    end
    cv32e40p_nocache u_dut (
        .clk_i (CLOCK_50),
        .rst_ni (KEY0),
        .boot_addr_i (in_sr[31:0]),
        .fetch_enable_i (in_sr[32]),
        .debug_req_i (in_sr[33]),
        .axi_arready_i (in_sr[34]),
        .axi_rvalid_i (in_sr[35]),
        .axi_rresp_i (in_sr[37:36]),
        .axi_rlast_i (in_sr[38]),
        .axi_awready_i (in_sr[39]),
        .axi_wready_i (in_sr[40]),
        .axi_bvalid_i (in_sr[41]),
        .axi_bresp_i (in_sr[43:42]),
        .pulp_clock_en_i (in_sr[44]),
        .scan_cg_en_i (in_sr[45]),
        .mtvec_addr_i (in_sr[77:46]),
        .dm_halt_addr_i (in_sr[109:78]),
        .dm_exception_addr_i (in_sr[141:110]),
        .hart_id_i (in_sr[173:142]),
        .irq_i (in_sr[205:174]),
        .core_sleep_o (out_bus[0]),
        .debug_havereset_o (out_bus[1]),
        .debug_running_o (out_bus[2]),
        .debug_halted_o (out_bus[3]),
        .axi_arvalid_o (out_bus[4]),
        .axi_arlen_o (out_bus[12:5]),
        .axi_arsize_o (out_bus[15:13]),
        .axi_arburst_o (out_bus[17:16]),
        .axi_rready_o (out_bus[18]),
        .axi_awvalid_o (out_bus[19]),
        .axi_awlen_o (out_bus[27:20]),
        .axi_awsize_o (out_bus[30:28]),
        .axi_awburst_o (out_bus[32:31]),
        .axi_wvalid_o (out_bus[33]),
        .axi_wlast_o (out_bus[34]),
        .axi_bready_o (out_bus[35]),
        .axi_arlock_o (out_bus[36]),
        .axi_arcache_o (out_bus[40:37]),
        .axi_arprot_o (out_bus[43:41]),
        .axi_arqos_o (out_bus[47:44]),
        .axi_arregion_o (out_bus[51:48]),
        .axi_awlock_o (out_bus[52]),
        .axi_awcache_o (out_bus[56:53]),
        .axi_awprot_o (out_bus[59:57]),
        .axi_awqos_o (out_bus[63:60]),
        .axi_awregion_o (out_bus[67:64]),
        .irq_ack_o (out_bus[68]),
        .irq_id_o (out_bus[73:69]),
        .instr_err_o (out_bus[74]),
        .data_err_o (out_bus[75])
    );
endmodule
