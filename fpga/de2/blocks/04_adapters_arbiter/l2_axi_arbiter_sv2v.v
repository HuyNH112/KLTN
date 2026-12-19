module l2_axi_arbiter (
	clk_i,
	rst_ni,
	ic_mem_req_i,
	ic_mem_addr_i,
	ic_mem_we_i,
	ic_mem_ack_o,
	ic_mem_rvalid_o,
	ic_mem_rdata_o,
	ic_mem_err_o,
	ic_mem_rlast_o,
	ic_mem_rready_i,
	dc_mem_req_read_ready_o,
	dc_mem_req_read_valid_i,
	dc_mem_req_read_i,
	dc_mem_resp_read_ready_i,
	dc_mem_resp_read_valid_o,
	dc_mem_resp_read_o,
	dc_mem_req_write_ready_o,
	dc_mem_req_write_valid_i,
	dc_mem_req_write_i,
	dc_mem_req_write_data_ready_o,
	dc_mem_req_write_data_valid_i,
	dc_mem_req_write_data_i,
	dc_mem_resp_write_ready_i,
	dc_mem_resp_write_valid_o,
	dc_mem_resp_write_o,
	axi_arvalid_o,
	axi_arready_i,
	axi_araddr_o,
	axi_arlen_o,
	axi_arsize_o,
	axi_arburst_o,
	axi_arlock_o,
	axi_arcache_o,
	axi_arprot_o,
	axi_arqos_o,
	axi_arregion_o,
	axi_arid_o,
	axi_rvalid_i,
	axi_rready_o,
	axi_rdata_i,
	axi_rresp_i,
	axi_rlast_i,
	axi_rid_i,
	axi_awvalid_o,
	axi_awready_i,
	axi_awaddr_o,
	axi_awlen_o,
	axi_awsize_o,
	axi_awburst_o,
	axi_awlock_o,
	axi_awcache_o,
	axi_awprot_o,
	axi_awqos_o,
	axi_awregion_o,
	axi_awid_o,
	axi_wvalid_o,
	axi_wready_i,
	axi_wdata_o,
	axi_wstrb_o,
	axi_wlast_o,
	axi_bvalid_i,
	axi_bready_o,
	axi_bresp_i,
	axi_bid_i
);
	reg _sv2v_0;
	parameter [31:0] AXI_ADDR_WIDTH = 32;
	parameter [31:0] AXI_DATA_WIDTH = 64;
	localparam [905:0] cv32e40p_cache_pkg_CV32E40P_HPDCACHE_USER_CFG = 906'h80000008000000100000001000000000800000020000000040000000800000006000000040000008100000001000000020000000200000002000000028000000120000001000000008000000080000000200000010000000080000000400000008000000400000000800000081c;
	function automatic [1545:0] hpdcache_pkg_hpdcacheBuildConfig;
		input [905:0] p;
		reg [1545:0] ret;
		begin
			ret[1545-:906] = p;
			ret[639-:32] = p[745-:32] * p[841-:32];
			ret[575-:32] = $clog2(ret[639-:32] / 8);
			ret[607-:32] = $clog2(p[745-:32]);
			ret[543-:32] = $clog2(p[841-:32] / 8);
			ret[511-:32] = (p[777-:32] > 1 ? $clog2(p[777-:32]) : 1);
			ret[479-:32] = $clog2(p[809-:32]);
			ret[447-:32] = p[873-:32] - ret[575-:32];
			ret[415-:32] = ret[447-:32] - ret[479-:32];
			ret[383-:32] = $clog2(p[713-:32]);
			ret[351-:32] = p[873-:32] - ret[415-:32];
			ret[319-:32] = p[713-:32] * p[841-:32];
			ret[287-:32] = ret[319-:32] / 8;
			ret[255-:32] = (p[519-:32] > 1 ? $clog2(p[519-:32]) : 1);
			ret[223-:32] = (p[487-:32] > 1 ? $clog2(p[487-:32]) : 1);
			ret[191-:32] = (p[389-:32] > 1 ? $clog2(p[389-:32]) : 1);
			ret[159-:32] = ret[319-:32] * p[260-:32];
			ret[127-:32] = $clog2(p[324-:32]);
			ret[95-:32] = $clog2(p[292-:32]);
			ret[63-:32] = p[551-:32] * p[841-:32];
			ret[31-:32] = ret[63-:32] / 8;
			hpdcache_pkg_hpdcacheBuildConfig = ret;
		end
	endfunction
	localparam [1545:0] cv32e40p_cache_pkg_Cfg = hpdcache_pkg_hpdcacheBuildConfig(cv32e40p_cache_pkg_CV32E40P_HPDCACHE_USER_CFG);
	parameter [31:0] AXI_ID_WIDTH = cv32e40p_cache_pkg_Cfg[708-:32] + 1;
	input wire clk_i;
	input wire rst_ni;
	input wire ic_mem_req_i;
	input wire [31:0] ic_mem_addr_i;
	input wire ic_mem_we_i;
	output reg ic_mem_ack_o;
	output wire ic_mem_rvalid_o;
	output wire [63:0] ic_mem_rdata_o;
	output wire ic_mem_err_o;
	output wire ic_mem_rlast_o;
	input wire ic_mem_rready_i;
	output reg dc_mem_req_read_ready_o;
	input wire dc_mem_req_read_valid_i;
	input wire [((cv32e40p_cache_pkg_Cfg[740-:32] + 11) + cv32e40p_cache_pkg_Cfg[708-:32]) + 6:0] dc_mem_req_read_i;
	input wire dc_mem_resp_read_ready_i;
	output wire dc_mem_resp_read_valid_o;
	output wire [((2 + cv32e40p_cache_pkg_Cfg[708-:32]) + cv32e40p_cache_pkg_Cfg[676-:32]) + 0:0] dc_mem_resp_read_o;
	output wire dc_mem_req_write_ready_o;
	input wire dc_mem_req_write_valid_i;
	input wire [((cv32e40p_cache_pkg_Cfg[740-:32] + 11) + cv32e40p_cache_pkg_Cfg[708-:32]) + 6:0] dc_mem_req_write_i;
	output wire dc_mem_req_write_data_ready_o;
	input wire dc_mem_req_write_data_valid_i;
	input wire [(cv32e40p_cache_pkg_Cfg[676-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] / 8)) + 0:0] dc_mem_req_write_data_i;
	input wire dc_mem_resp_write_ready_i;
	output wire dc_mem_resp_write_valid_o;
	output wire [(3 + cv32e40p_cache_pkg_Cfg[708-:32]) - 1:0] dc_mem_resp_write_o;
	output reg axi_arvalid_o;
	input wire axi_arready_i;
	output reg [AXI_ADDR_WIDTH - 1:0] axi_araddr_o;
	output reg [7:0] axi_arlen_o;
	output reg [2:0] axi_arsize_o;
	output reg [1:0] axi_arburst_o;
	output reg axi_arlock_o;
	output reg [3:0] axi_arcache_o;
	output reg [2:0] axi_arprot_o;
	output reg [3:0] axi_arqos_o;
	output reg [3:0] axi_arregion_o;
	output reg [AXI_ID_WIDTH - 1:0] axi_arid_o;
	input wire axi_rvalid_i;
	output wire axi_rready_o;
	input wire [AXI_DATA_WIDTH - 1:0] axi_rdata_i;
	input wire [1:0] axi_rresp_i;
	input wire axi_rlast_i;
	input wire [AXI_ID_WIDTH - 1:0] axi_rid_i;
	output wire axi_awvalid_o;
	input wire axi_awready_i;
	output wire [AXI_ADDR_WIDTH - 1:0] axi_awaddr_o;
	output wire [7:0] axi_awlen_o;
	output wire [2:0] axi_awsize_o;
	output wire [1:0] axi_awburst_o;
	output wire axi_awlock_o;
	output wire [3:0] axi_awcache_o;
	output wire [2:0] axi_awprot_o;
	output wire [3:0] axi_awqos_o;
	output wire [3:0] axi_awregion_o;
	output wire [AXI_ID_WIDTH - 1:0] axi_awid_o;
	output wire axi_wvalid_o;
	input wire axi_wready_i;
	output wire [AXI_DATA_WIDTH - 1:0] axi_wdata_o;
	output wire [(AXI_DATA_WIDTH / 8) - 1:0] axi_wstrb_o;
	output wire axi_wlast_o;
	input wire axi_bvalid_i;
	output wire axi_bready_o;
	input wire [1:0] axi_bresp_i;
	input wire [AXI_ID_WIDTH - 1:0] axi_bid_i;
	reg ar_locked_q;
	reg ar_sel_dc_q;
	reg rr_prio_q;
	reg ar_sel_dc;
	always @(*) begin
		if (_sv2v_0)
			;
		if (ar_locked_q)
			ar_sel_dc = ar_sel_dc_q;
		else if (dc_mem_req_read_valid_i && ic_mem_req_i)
			ar_sel_dc = ~rr_prio_q;
		else if (dc_mem_req_read_valid_i)
			ar_sel_dc = 1'b1;
		else
			ar_sel_dc = 1'b0;
	end
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin
			ar_locked_q <= 1'b0;
			ar_sel_dc_q <= 1'b0;
			rr_prio_q <= 1'b0;
		end
		else if (axi_arvalid_o && axi_arready_i) begin
			ar_locked_q <= 1'b0;
			rr_prio_q <= ~ar_sel_dc;
		end
		else if (axi_arvalid_o && !ar_locked_q) begin
			ar_locked_q <= 1'b1;
			ar_sel_dc_q <= ar_sel_dc;
		end
	always @(*) begin
		if (_sv2v_0)
			;
		if (ar_sel_dc) begin
			axi_arvalid_o = dc_mem_req_read_valid_i;
			axi_araddr_o = dc_mem_req_read_i[cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))-:((cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) >= (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) ? ((cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) - (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7))) + 1 : ((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) - (cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)))) + 1)];
			axi_arlen_o = dc_mem_req_read_i[11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)-:((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) >= (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) ? ((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) - (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7))) + 1 : ((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) - (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) + 1)];
			axi_arsize_o = dc_mem_req_read_i[3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)-:((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) >= (cv32e40p_cache_pkg_Cfg[708-:32] + 7) ? ((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) - (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) + 1 : ((cv32e40p_cache_pkg_Cfg[708-:32] + 7) - (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) + 1)];
			axi_arburst_o = 2'b01;
			axi_arlock_o = 1'b0;
			axi_arcache_o = (dc_mem_req_read_i[0] ? 4'b1111 : 4'b0000);
			axi_arprot_o = 3'b000;
			axi_arqos_o = 4'h0;
			axi_arregion_o = 4'h0;
			axi_arid_o = {1'b0, dc_mem_req_read_i[cv32e40p_cache_pkg_Cfg[708-:32] + 6-:((cv32e40p_cache_pkg_Cfg[708-:32] + 6) >= 7 ? cv32e40p_cache_pkg_Cfg[708-:32] + 0 : 8 - (cv32e40p_cache_pkg_Cfg[708-:32] + 6))]};
			dc_mem_req_read_ready_o = axi_arready_i;
			ic_mem_ack_o = 1'b0;
		end
		else begin
			axi_arvalid_o = ic_mem_req_i;
			axi_araddr_o = ic_mem_addr_i;
			axi_arlen_o = 8'd7;
			axi_arsize_o = 3'b011;
			axi_arburst_o = 2'b01;
			axi_arlock_o = 1'b0;
			axi_arcache_o = 4'b1111;
			axi_arprot_o = 3'b100;
			axi_arqos_o = 4'h0;
			axi_arregion_o = 4'h0;
			axi_arid_o = {1'b1, {cv32e40p_cache_pkg_Cfg[708-:32] {1'b0}}};
			ic_mem_ack_o = axi_arready_i;
			dc_mem_req_read_ready_o = 1'b0;
		end
	end
	wire r_is_ic = axi_rid_i[AXI_ID_WIDTH - 1];
	assign ic_mem_rvalid_o = axi_rvalid_i && r_is_ic;
	assign ic_mem_rdata_o = axi_rdata_i;
	assign ic_mem_err_o = axi_rresp_i[1];
	assign ic_mem_rlast_o = axi_rlast_i;
	assign dc_mem_resp_read_valid_o = axi_rvalid_i && !r_is_ic;
	assign dc_mem_resp_read_o[cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 0)-:((cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 0)) >= (cv32e40p_cache_pkg_Cfg[676-:32] + 1) ? ((cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 0)) - (cv32e40p_cache_pkg_Cfg[676-:32] + 1)) + 1 : ((cv32e40p_cache_pkg_Cfg[676-:32] + 1) - (cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 0))) + 1)] = axi_rid_i[cv32e40p_cache_pkg_Cfg[708-:32] - 1:0];
	assign dc_mem_resp_read_o[cv32e40p_cache_pkg_Cfg[676-:32] + 0-:((cv32e40p_cache_pkg_Cfg[676-:32] + 0) >= 1 ? cv32e40p_cache_pkg_Cfg[676-:32] + 0 : 2 - (cv32e40p_cache_pkg_Cfg[676-:32] + 0))] = axi_rdata_i;
	assign dc_mem_resp_read_o[0] = axi_rlast_i;
	assign dc_mem_resp_read_o[2 + (cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 0))-:((2 + (cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 0))) >= (cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 1)) ? ((2 + (cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 0))) - (cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 1))) + 1 : ((cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 1)) - (2 + (cv32e40p_cache_pkg_Cfg[708-:32] + (cv32e40p_cache_pkg_Cfg[676-:32] + 0)))) + 1)] = (axi_rresp_i[1] ? 2'b01 : 2'b00);
	assign axi_rready_o = (axi_rvalid_i ? (r_is_ic ? ic_mem_rready_i : dc_mem_resp_read_ready_i) : 1'b1);
	assign axi_awvalid_o = dc_mem_req_write_valid_i;
	assign dc_mem_req_write_ready_o = axi_awready_i;
	assign axi_awid_o = {1'b0, dc_mem_req_write_i[cv32e40p_cache_pkg_Cfg[708-:32] + 6-:((cv32e40p_cache_pkg_Cfg[708-:32] + 6) >= 7 ? cv32e40p_cache_pkg_Cfg[708-:32] + 0 : 8 - (cv32e40p_cache_pkg_Cfg[708-:32] + 6))]};
	assign axi_awaddr_o = dc_mem_req_write_i[cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))-:((cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) >= (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) ? ((cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) - (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7))) + 1 : ((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) - (cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)))) + 1)];
	assign axi_awlen_o = dc_mem_req_write_i[11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)-:((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) >= (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) ? ((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) - (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7))) + 1 : ((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) - (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) + 1)];
	assign axi_awsize_o = dc_mem_req_write_i[3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)-:((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) >= (cv32e40p_cache_pkg_Cfg[708-:32] + 7) ? ((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) - (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) + 1 : ((cv32e40p_cache_pkg_Cfg[708-:32] + 7) - (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) + 1)];
	assign axi_awburst_o = 2'b01;
	assign axi_awlock_o = 1'b0;
	assign axi_awcache_o = (dc_mem_req_write_i[0] ? 4'b1111 : 4'b0000);
	assign axi_awprot_o = 3'b000;
	assign axi_awqos_o = 4'h0;
	assign axi_awregion_o = 4'h0;
	assign axi_wvalid_o = dc_mem_req_write_data_valid_i;
	assign dc_mem_req_write_data_ready_o = axi_wready_i;
	assign axi_wdata_o = dc_mem_req_write_data_i[cv32e40p_cache_pkg_Cfg[676-:32] + ((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 0)-:((cv32e40p_cache_pkg_Cfg[676-:32] + ((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 0)) >= ((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 1) ? ((cv32e40p_cache_pkg_Cfg[676-:32] + ((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 0)) - ((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 1)) + 1 : (((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 1) - (cv32e40p_cache_pkg_Cfg[676-:32] + ((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 0))) + 1)];
	assign axi_wstrb_o = dc_mem_req_write_data_i[(cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 0-:(((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 0) >= 1 ? (cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 0 : 2 - ((cv32e40p_cache_pkg_Cfg[676-:32] / 8) + 0))];
	assign axi_wlast_o = dc_mem_req_write_data_i[0];
	assign dc_mem_resp_write_valid_o = axi_bvalid_i;
	assign axi_bready_o = dc_mem_resp_write_ready_i;
	assign dc_mem_resp_write_o[cv32e40p_cache_pkg_Cfg[708-:32] - 1-:cv32e40p_cache_pkg_Cfg[708-:32]] = axi_bid_i[cv32e40p_cache_pkg_Cfg[708-:32] - 1:0];
	assign dc_mem_resp_write_o[cv32e40p_cache_pkg_Cfg[708-:32] + 1-:((cv32e40p_cache_pkg_Cfg[708-:32] + 1) >= (cv32e40p_cache_pkg_Cfg[708-:32] + 0) ? ((cv32e40p_cache_pkg_Cfg[708-:32] + 1) - (cv32e40p_cache_pkg_Cfg[708-:32] + 0)) + 1 : ((cv32e40p_cache_pkg_Cfg[708-:32] + 0) - (cv32e40p_cache_pkg_Cfg[708-:32] + 1)) + 1)] = (axi_bresp_i[1] ? 2'b01 : 2'b00);
	assign dc_mem_resp_write_o[cv32e40p_cache_pkg_Cfg[708-:32] + 2] = axi_bresp_i == 2'b01;
	initial _sv2v_0 = 0;
endmodule
