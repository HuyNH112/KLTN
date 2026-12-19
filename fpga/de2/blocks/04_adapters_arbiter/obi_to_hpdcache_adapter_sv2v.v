module obi_to_hpdcache_adapter (
	clk_i,
	rst_ni,
	uncacheable_i,
	evt_read_miss_i,
	obi_req_i,
	obi_gnt_o,
	obi_addr_i,
	obi_we_i,
	obi_be_i,
	obi_wdata_i,
	obi_rvalid_o,
	obi_rdata_o,
	obi_err_o,
	latched_addr_o,
	latched_uncacheable_o,
	hit_read_valid_o,
	hit_read_addr_o,
	hpd_req_valid_o,
	hpd_req_ready_i,
	hpd_req_o,
	hpd_req_abort_o,
	hpd_req_tag_o,
	hpd_req_pma_o,
	hpd_rsp_valid_i,
	hpd_rsp_i
);
	reg _sv2v_0;
	localparam [31:0] cv32e40p_cache_pkg_DCACHE_PORT_DEMAND = 0;
	parameter [31:0] REQ_SID = cv32e40p_cache_pkg_DCACHE_PORT_DEMAND;
	input wire clk_i;
	input wire rst_ni;
	input wire uncacheable_i;
	input evt_read_miss_i;
	input wire obi_req_i;
	output wire obi_gnt_o;
	input wire [31:0] obi_addr_i;
	input wire obi_we_i;
	input wire [3:0] obi_be_i;
	input wire [31:0] obi_wdata_i;
	output wire obi_rvalid_o;
	output wire [31:0] obi_rdata_o;
	output wire obi_err_o;
	output wire [31:0] latched_addr_o;
	output wire latched_uncacheable_o;
	output wire hit_read_valid_o;
	output wire [31:0] hit_read_addr_o;
	output wire hpd_req_valid_o;
	input wire hpd_req_ready_i;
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
	output reg [((((((((cv32e40p_cache_pkg_Cfg[351-:32] + (cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32])) + 5) + (cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8))) + 3) + cv32e40p_cache_pkg_Cfg[1289-:32]) + cv32e40p_cache_pkg_Cfg[1321-:32]) + 2) + cv32e40p_cache_pkg_Cfg[415-:32]) + 4:0] hpd_req_o;
	output wire hpd_req_abort_o;
	output wire [cv32e40p_cache_pkg_Cfg[415-:32] - 1:0] hpd_req_tag_o;
	output wire [4:0] hpd_req_pma_o;
	input wire hpd_rsp_valid_i;
	input wire [(((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + cv32e40p_cache_pkg_Cfg[1289-:32]) + cv32e40p_cache_pkg_Cfg[1321-:32]) + 1:0] hpd_rsp_i;
	reg [1:0] slot_valid_q;
	reg [1:0] slot_sent_q;
	reg [1:0] slot_done_q;
	reg [1:0] slot_miss_seen_q;
	reg [31:0] slot_addr_q [0:1];
	reg slot_we_q [0:1];
	reg [3:0] slot_be_q [0:1];
	reg [31:0] slot_wdata_q [0:1];
	reg slot_uncacheable_q [0:1];
	reg [31:0] slot_rdata_q [0:1];
	reg slot_err_q [0:1];
	reg head_q;
	reg tail_q;
	reg send_q;
	wire req_accept;
	wire use_queued_send;
	wire use_bypass_send;
	wire [31:0] tx_addr;
	wire tx_we;
	wire [3:0] tx_be;
	wire [31:0] tx_wdata;
	wire tx_uncacheable;
	wire tx_tid_lsb;
	wire rsp_slot;
	wire rsp_matches_head;
	wire [31:0] rsp_word32;
	wire miss_slot;
	assign obi_gnt_o = rst_ni && !(&slot_valid_q);
	assign req_accept = (rst_ni && obi_req_i) && obi_gnt_o;
	assign use_queued_send = (rst_ni && slot_valid_q[send_q]) && !slot_sent_q[send_q];
	assign use_bypass_send = (rst_ni && !use_queued_send) && req_accept;
	assign tx_addr = (use_queued_send ? slot_addr_q[send_q] : obi_addr_i);
	assign tx_we = (use_queued_send ? slot_we_q[send_q] : obi_we_i);
	assign tx_be = (use_queued_send ? slot_be_q[send_q] : obi_be_i);
	assign tx_wdata = (use_queued_send ? slot_wdata_q[send_q] : obi_wdata_i);
	assign tx_uncacheable = (use_queued_send ? slot_uncacheable_q[send_q] : uncacheable_i);
	assign tx_tid_lsb = (use_queued_send ? send_q : tail_q);
	assign rsp_slot = hpd_rsp_i[(cv32e40p_cache_pkg_Cfg[1321-:32] + 1) - (cv32e40p_cache_pkg_Cfg[1321-:32] - 1)];
	assign rsp_matches_head = ((rst_ni && hpd_rsp_valid_i) && slot_valid_q[head_q]) && (rsp_slot == head_q);
	assign rsp_word32 = (slot_addr_q[rsp_slot][2] ? hpd_rsp_i[((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + 1))) - ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) - 64)-:32] : hpd_rsp_i[((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + 1))) - ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) - 32)-:32]);
	assign obi_rvalid_o = (rst_ni && slot_valid_q[head_q]) && (slot_done_q[head_q] || rsp_matches_head);
	assign obi_rdata_o = (slot_done_q[head_q] ? slot_rdata_q[head_q] : (slot_addr_q[head_q][2] ? hpd_rsp_i[((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + 1))) - ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) - 64)-:32] : hpd_rsp_i[((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + 1))) - ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) - 32)-:32]));
	assign obi_err_o = (slot_done_q[head_q] ? slot_err_q[head_q] : rsp_matches_head && hpd_rsp_i[1]);
	assign miss_slot = ((slot_valid_q[head_q] && !slot_we_q[head_q]) && !slot_miss_seen_q[head_q] ? head_q : (slot_valid_q[~head_q] && !slot_we_q[~head_q] ? ~head_q : head_q));
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin
			slot_valid_q <= 2'b00;
			slot_sent_q <= 2'b00;
			slot_done_q <= 2'b00;
			slot_miss_seen_q <= 2'b00;
			head_q <= 1'b0;
			tail_q <= 1'b0;
			send_q <= 1'b0;
			begin : sv2v_autoblock_1
				reg signed [31:0] i;
				for (i = 0; i < 2; i = i + 1)
					begin
						slot_addr_q[i] <= 32'h00000000;
						slot_we_q[i] <= 1'b0;
						slot_be_q[i] <= 4'h0;
						slot_wdata_q[i] <= 32'h00000000;
						slot_uncacheable_q[i] <= 1'b0;
						slot_rdata_q[i] <= 32'h00000000;
						slot_err_q[i] <= 1'b0;
					end
			end
		end
		else begin
			if ((evt_read_miss_i && slot_valid_q[miss_slot]) && !slot_we_q[miss_slot])
				slot_miss_seen_q[miss_slot] <= 1'b1;
			if ((hpd_rsp_valid_i && !rsp_matches_head) && slot_valid_q[rsp_slot]) begin
				slot_done_q[rsp_slot] <= 1'b1;
				slot_rdata_q[rsp_slot] <= rsp_word32;
				slot_err_q[rsp_slot] <= hpd_rsp_i[1];
			end
			if (obi_rvalid_o) begin
				slot_valid_q[head_q] <= 1'b0;
				slot_sent_q[head_q] <= 1'b0;
				slot_done_q[head_q] <= 1'b0;
				slot_miss_seen_q[head_q] <= 1'b0;
				head_q <= ~head_q;
			end
			if (use_queued_send && hpd_req_ready_i) begin
				slot_sent_q[send_q] <= 1'b1;
				send_q <= ~send_q;
			end
			if (req_accept) begin
				slot_valid_q[tail_q] <= 1'b1;
				slot_sent_q[tail_q] <= use_bypass_send && hpd_req_ready_i;
				slot_done_q[tail_q] <= 1'b0;
				slot_miss_seen_q[tail_q] <= 1'b0;
				slot_addr_q[tail_q] <= obi_addr_i;
				slot_we_q[tail_q] <= obi_we_i;
				slot_be_q[tail_q] <= obi_be_i;
				slot_wdata_q[tail_q] <= obi_wdata_i;
				slot_uncacheable_q[tail_q] <= uncacheable_i;
				tail_q <= ~tail_q;
				if (use_bypass_send && hpd_req_ready_i)
					send_q <= ~tail_q;
			end
		end
	function automatic [2:0] decode_req_size;
		input [3:0] be;
		(* full_case, parallel_case *)
		case (be)
			4'b0001, 4'b0010, 4'b0100, 4'b1000: decode_req_size = 3'd0;
			4'b0011, 4'b0110, 4'b1100: decode_req_size = 3'd1;
			default: decode_req_size = 3'd2;
		endcase
	endfunction
	reg [4:0] pma_req;
	function automatic [cv32e40p_cache_pkg_Cfg[1289-:32] - 1:0] sv2v_cast_950C1;
		input [cv32e40p_cache_pkg_Cfg[1289-:32] - 1:0] inp;
		sv2v_cast_950C1 = inp;
	endfunction
	function automatic [cv32e40p_cache_pkg_Cfg[1321-:32] - 1:0] sv2v_cast_68ED7;
		input [cv32e40p_cache_pkg_Cfg[1321-:32] - 1:0] inp;
		sv2v_cast_68ED7 = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		pma_req = 1'sb0;
		pma_req[4] = tx_uncacheable;
		pma_req[3] = tx_uncacheable;
		pma_req[2-:3] = 3'b001;
		hpd_req_o = 1'sb0;
		hpd_req_o[cv32e40p_cache_pkg_Cfg[351-:32] + ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))))))-:((cv32e40p_cache_pkg_Cfg[351-:32] + ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))))))) >= ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)))))))) ? ((cv32e40p_cache_pkg_Cfg[351-:32] + ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))))))) - ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5))))))))) + 1 : (((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)))))))) - (cv32e40p_cache_pkg_Cfg[351-:32] + ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))))))))) + 1)] = tx_addr[0+:cv32e40p_cache_pkg_Cfg[351-:32]];
		hpd_req_o[cv32e40p_cache_pkg_Cfg[415-:32] + 4-:((cv32e40p_cache_pkg_Cfg[415-:32] + 4) >= 5 ? cv32e40p_cache_pkg_Cfg[415-:32] + 0 : 6 - (cv32e40p_cache_pkg_Cfg[415-:32] + 4))] = tx_addr[cv32e40p_cache_pkg_Cfg[351-:32]+:cv32e40p_cache_pkg_Cfg[415-:32]];
		hpd_req_o[((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) + (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))))))) - ((cv32e40p_cache_pkg_Cfg[1353-:32] * cv32e40p_cache_pkg_Cfg[1481-:32]) - 1)+:cv32e40p_cache_pkg_Cfg[1481-:32]] = (tx_addr[2] ? {tx_wdata, 32'h00000000} : {32'h00000000, tx_wdata});
		hpd_req_o[((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))))) - ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) - 1)+:cv32e40p_cache_pkg_Cfg[1481-:32] / 8] = (tx_addr[2] ? {tx_be, 4'h0} : {4'h0, tx_be});
		hpd_req_o[5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))))-:((5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))))) >= ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)))))) ? ((5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))))) - ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5))))))) + 1 : (((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)))))) - (5 + ((cv32e40p_cache_pkg_Cfg[1353-:32] * (cv32e40p_cache_pkg_Cfg[1481-:32] / 8)) + (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))))))) + 1)] = (tx_we ? 5'h01 : 5'h00);
		hpd_req_o[3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))-:((3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))) >= (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)))) ? ((3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))) - (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5))))) + 1 : ((cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)))) - (3 + (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))))) + 1)] = decode_req_size(tx_be);
		hpd_req_o[cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))-:((cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))) >= (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5))) ? ((cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))) - (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)))) + 1 : ((cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5))) - (cv32e40p_cache_pkg_Cfg[1289-:32] + (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))))) + 1)] = sv2v_cast_950C1(REQ_SID);
		hpd_req_o[cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))-:((cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))) >= (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)) ? ((cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4))) - (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5))) + 1 : ((2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 5)) - (cv32e40p_cache_pkg_Cfg[1321-:32] + (2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)))) + 1)] = sv2v_cast_68ED7({1'b0, tx_tid_lsb});
		hpd_req_o[2 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)] = 1'b1;
		hpd_req_o[1 + (cv32e40p_cache_pkg_Cfg[415-:32] + 4)] = 1'b1;
		hpd_req_o[4-:5] = pma_req;
	end
	assign hpd_req_valid_o = use_queued_send || use_bypass_send;
	assign hpd_req_abort_o = 1'b0;
	assign hpd_req_tag_o = tx_addr[cv32e40p_cache_pkg_Cfg[351-:32]+:cv32e40p_cache_pkg_Cfg[415-:32]];
	assign hpd_req_pma_o = pma_req;
	assign latched_addr_o = slot_addr_q[miss_slot];
	assign latched_uncacheable_o = slot_uncacheable_q[miss_slot];
	assign hit_read_valid_o = (((obi_rvalid_o && !slot_we_q[head_q]) && !slot_uncacheable_q[head_q]) && !slot_miss_seen_q[head_q]) && !(evt_read_miss_i && (miss_slot == head_q));
	assign hit_read_addr_o = slot_addr_q[head_q];
	initial _sv2v_0 = 0;
endmodule
