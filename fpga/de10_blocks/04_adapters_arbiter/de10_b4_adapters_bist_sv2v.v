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
module de2_b4_adapters_bist_top (
	CLOCK_50,
	KEY,
	SW,
	LEDR,
	HEX0,
	HEX1,
	HEX2,
	HEX3,
	HEX4,
	HEX5
);
	reg _sv2v_0;
	input wire CLOCK_50;
	input wire [3:0] KEY;
	input wire [9:0] SW;
	output wire [9:0] LEDR;
	output wire [6:0] HEX0;
	output wire [6:0] HEX1;
	output wire [6:0] HEX2;
	output wire [6:0] HEX3;
	output wire [6:0] HEX4;
	output wire [6:0] HEX5;
	reg [1:0] rst_sync;
	always @(posedge CLOCK_50 or negedge KEY[0])
		if (!KEY[0])
			rst_sync <= 2'b00;
		else
			rst_sync <= {rst_sync[0], 1'b1};
	wire rst_n = rst_sync[1];
	reg [24:0] hb_cnt;
	reg [1:0] start_sync;
	reg ic_req_q;
	wire ic_ack;
	wire ic_rvalid;
	wire ic_err;
	wire ic_rlast;
	wire [63:0] ic_rdata;
	reg dc_req_q;
	wire dc_req_ready;
	wire dc_rsp_valid;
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
	reg [((cv32e40p_cache_pkg_Cfg[740-:32] + 11) + cv32e40p_cache_pkg_Cfg[708-:32]) + 6:0] dc_req;
	wire [((2 + cv32e40p_cache_pkg_Cfg[708-:32]) + cv32e40p_cache_pkg_Cfg[676-:32]) + 0:0] dc_rsp;
	wire axi_arvalid;
	wire axi_arready;
	wire axi_rvalid;
	wire axi_rready;
	wire axi_rlast;
	wire [31:0] axi_araddr;
	wire [7:0] axi_arlen;
	wire [2:0] axi_arsize;
	wire [1:0] axi_arburst;
	wire [1:0] axi_rresp;
	wire [4:0] axi_arid;
	wire [4:0] axi_rid;
	wire [63:0] axi_rdata;
	always @(*) begin
		if (_sv2v_0)
			;
		dc_req = 1'sb0;
		dc_req[cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))-:((cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) >= (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) ? ((cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) - (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7))) + 1 : ((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) - (cv32e40p_cache_pkg_Cfg[740-:32] + (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)))) + 1)] = 32'h00000400;
		dc_req[11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)-:((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) >= (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) ? ((11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) - (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7))) + 1 : ((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) - (11 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) + 1)] = 8'd0;
		dc_req[3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)-:((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) >= (cv32e40p_cache_pkg_Cfg[708-:32] + 7) ? ((3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6)) - (cv32e40p_cache_pkg_Cfg[708-:32] + 7)) + 1 : ((cv32e40p_cache_pkg_Cfg[708-:32] + 7) - (3 + (cv32e40p_cache_pkg_Cfg[708-:32] + 6))) + 1)] = 3'd3;
		dc_req[cv32e40p_cache_pkg_Cfg[708-:32] + 6-:((cv32e40p_cache_pkg_Cfg[708-:32] + 6) >= 7 ? cv32e40p_cache_pkg_Cfg[708-:32] + 0 : 8 - (cv32e40p_cache_pkg_Cfg[708-:32] + 6))] = 4'd3;
	end
	localparam [905:0] sv2v_uu_u_arb_cv32e40p_cache_pkg_CV32E40P_HPDCACHE_USER_CFG = 906'h80000008000000100000001000000000800000020000000040000000800000006000000040000008100000001000000020000000200000002000000028000000120000001000000008000000080000000200000010000000080000000400000008000000400000000800000081c;
	function automatic [1545:0] sv2v_uu_u_arb_hpdcache_pkg_hpdcacheBuildConfig;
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
			sv2v_uu_u_arb_hpdcache_pkg_hpdcacheBuildConfig = ret;
		end
	endfunction
	localparam [1545:0] sv2v_uu_u_arb_cv32e40p_cache_pkg_Cfg = sv2v_uu_u_arb_hpdcache_pkg_hpdcacheBuildConfig(sv2v_uu_u_arb_cv32e40p_cache_pkg_CV32E40P_HPDCACHE_USER_CFG);
	localparam [((sv2v_uu_u_arb_cv32e40p_cache_pkg_Cfg[740-:32] + 11) + sv2v_uu_u_arb_cv32e40p_cache_pkg_Cfg[708-:32]) + 6:0] sv2v_uu_u_arb_ext_dc_mem_req_write_i_0 = 1'sb0;
	localparam [(sv2v_uu_u_arb_cv32e40p_cache_pkg_Cfg[676-:32] + (sv2v_uu_u_arb_cv32e40p_cache_pkg_Cfg[676-:32] / 8)) + 0:0] sv2v_uu_u_arb_ext_dc_mem_req_write_data_i_0 = 1'sb0;
	l2_axi_arbiter u_arb(
		.clk_i(CLOCK_50),
		.rst_ni(rst_n),
		.ic_mem_req_i(ic_req_q),
		.ic_mem_addr_i(32'h00000100),
		.ic_mem_we_i(1'b0),
		.ic_mem_ack_o(ic_ack),
		.ic_mem_rvalid_o(ic_rvalid),
		.ic_mem_rdata_o(ic_rdata),
		.ic_mem_err_o(ic_err),
		.ic_mem_rlast_o(ic_rlast),
		.ic_mem_rready_i(1'b1),
		.dc_mem_req_read_ready_o(dc_req_ready),
		.dc_mem_req_read_valid_i(dc_req_q),
		.dc_mem_req_read_i(dc_req),
		.dc_mem_resp_read_ready_i(1'b1),
		.dc_mem_resp_read_valid_o(dc_rsp_valid),
		.dc_mem_resp_read_o(dc_rsp),
		.dc_mem_req_write_ready_o(),
		.dc_mem_req_write_valid_i(1'b0),
		.dc_mem_req_write_i(sv2v_uu_u_arb_ext_dc_mem_req_write_i_0),
		.dc_mem_req_write_data_ready_o(),
		.dc_mem_req_write_data_valid_i(1'b0),
		.dc_mem_req_write_data_i(sv2v_uu_u_arb_ext_dc_mem_req_write_data_i_0),
		.dc_mem_resp_write_ready_i(1'b1),
		.dc_mem_resp_write_valid_o(),
		.dc_mem_resp_write_o(),
		.axi_arvalid_o(axi_arvalid),
		.axi_arready_i(axi_arready),
		.axi_araddr_o(axi_araddr),
		.axi_arlen_o(axi_arlen),
		.axi_arsize_o(axi_arsize),
		.axi_arburst_o(axi_arburst),
		.axi_arid_o(axi_arid),
		.axi_rvalid_i(axi_rvalid),
		.axi_rready_o(axi_rready),
		.axi_rdata_i(axi_rdata),
		.axi_rresp_i(axi_rresp),
		.axi_rlast_i(axi_rlast),
		.axi_rid_i(axi_rid),
		.axi_awvalid_o(),
		.axi_awready_i(1'b1),
		.axi_awaddr_o(),
		.axi_awlen_o(),
		.axi_awsize_o(),
		.axi_awburst_o(),
		.axi_awid_o(),
		.axi_wvalid_o(),
		.axi_wready_i(1'b1),
		.axi_wdata_o(),
		.axi_wstrb_o(),
		.axi_wlast_o(),
		.axi_bvalid_i(1'b0),
		.axi_bready_o(),
		.axi_bresp_i(2'b00),
		.axi_bid_i(5'd0)
	);
	reg slv_busy_q;
	reg [7:0] slv_rem_q;
	reg [4:0] slv_id_q;
	reg [31:0] slv_addr_q;
	assign axi_arready = !slv_busy_q;
	assign axi_rvalid = slv_busy_q;
	assign axi_rresp = 2'b00;
	assign axi_rlast = slv_rem_q == 8'd0;
	assign axi_rid = slv_id_q;
	assign axi_rdata = (slv_addr_q[11:8] == 4'h4 ? 64'hdeadbeef00abcdef : 64'h1122334400123456);
	reg running_q;
	reg done_q;
	reg dc_ok_q;
	reg ic_ok_q;
	reg [23:0] dc_hex_q;
	reg [23:0] ic_hex_q;
	always @(posedge CLOCK_50 or negedge rst_n)
		if (!rst_n) begin
			hb_cnt <= 25'd0;
			start_sync <= 2'b11;
			slv_busy_q <= 1'b0;
			slv_rem_q <= 8'd0;
			slv_id_q <= 5'd0;
			slv_addr_q <= 32'h00000000;
			ic_req_q <= 1'b0;
			dc_req_q <= 1'b0;
			running_q <= 1'b0;
			done_q <= 1'b0;
			dc_ok_q <= 1'b0;
			ic_ok_q <= 1'b0;
			dc_hex_q <= 24'h000000;
			ic_hex_q <= 24'h000000;
		end
		else begin
			hb_cnt <= hb_cnt + 25'd1;
			start_sync <= {start_sync[0], KEY[1]};
			if (axi_arvalid && axi_arready) begin
				slv_busy_q <= 1'b1;
				slv_rem_q <= axi_arlen;
				slv_id_q <= axi_arid;
				slv_addr_q <= axi_araddr;
			end
			else if (slv_busy_q && axi_rready) begin
				if (slv_rem_q == 8'd0)
					slv_busy_q <= 1'b0;
				else
					slv_rem_q <= slv_rem_q - 8'd1;
			end
			if ((!running_q && !done_q) && !start_sync[1]) begin
				running_q <= 1'b1;
				ic_req_q <= 1'b1;
				dc_req_q <= 1'b1;
			end
			else if (running_q) begin
				if (ic_req_q && ic_ack)
					ic_req_q <= 1'b0;
				if (dc_req_q && dc_req_ready)
					dc_req_q <= 1'b0;
				if (dc_rsp_valid) begin
					dc_hex_q <= dc_rsp[(cv32e40p_cache_pkg_Cfg[676-:32] + 0) - (cv32e40p_cache_pkg_Cfg[676-:32] - 24):(cv32e40p_cache_pkg_Cfg[676-:32] + 0) - (cv32e40p_cache_pkg_Cfg[676-:32] - 1)];
					dc_ok_q <= dc_rsp[(cv32e40p_cache_pkg_Cfg[676-:32] + 0) - (cv32e40p_cache_pkg_Cfg[676-:32] - 24):(cv32e40p_cache_pkg_Cfg[676-:32] + 0) - (cv32e40p_cache_pkg_Cfg[676-:32] - 1)] == 24'habcdef;
				end
				if (ic_rvalid && ic_rlast) begin
					ic_hex_q <= ic_rdata[23:0];
					ic_ok_q <= (ic_rdata[23:0] == 24'h123456) && !ic_err;
				end
				if (dc_ok_q && ic_ok_q) begin
					running_q <= 1'b0;
					done_q <= 1'b1;
				end
			end
		end
	wire pass_flag = (done_q && dc_ok_q) && ic_ok_q;
	wire fail_flag = done_q && !pass_flag;
	assign LEDR[0] = done_q;
	assign LEDR[1] = pass_flag;
	assign LEDR[2] = fail_flag;
	assign LEDR[3] = dc_ok_q;
	assign LEDR[4] = ic_ok_q;
	assign LEDR[5] = running_q;
	assign LEDR[6] = SW[0];
	assign LEDR[7] = 1'b0;
	assign LEDR[8] = (|KEY[3:2] & |SW[9:1]) & (|axi_arsize | (|axi_arburst));
	assign LEDR[9] = hb_cnt[24];
	wire [23:0] hex_val = (SW[0] ? ic_hex_q : dc_hex_q);
	function automatic [6:0] h7;
		input [3:0] n;
		case (n)
			4'h0: h7 = 7'b1000000;
			4'h1: h7 = 7'b1111001;
			4'h2: h7 = 7'b0100100;
			4'h3: h7 = 7'b0110000;
			4'h4: h7 = 7'b0011001;
			4'h5: h7 = 7'b0010010;
			4'h6: h7 = 7'b0000010;
			4'h7: h7 = 7'b1111000;
			4'h8: h7 = 7'b0000000;
			4'h9: h7 = 7'b0010000;
			4'ha: h7 = 7'b0001000;
			4'hb: h7 = 7'b0000011;
			4'hc: h7 = 7'b1000110;
			4'hd: h7 = 7'b0100001;
			4'he: h7 = 7'b0000110;
			4'hf: h7 = 7'b0001110;
		endcase
	endfunction
	assign HEX0 = h7(hex_val[3:0]);
	assign HEX1 = h7(hex_val[7:4]);
	assign HEX2 = h7(hex_val[11:8]);
	assign HEX3 = h7(hex_val[15:12]);
	assign HEX4 = h7(hex_val[19:16]);
	assign HEX5 = h7(hex_val[23:20]);
	initial _sv2v_0 = 0;
endmodule
