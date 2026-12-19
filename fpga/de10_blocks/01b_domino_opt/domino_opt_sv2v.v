module domino_trigger_detector (
	clk_i,
	rst_ni,
	evt_cache_read_miss_i,
	miss_addr_i,
	miss_detected_o,
	miss_addr_o
);
	input wire clk_i;
	input wire rst_ni;
	input wire evt_cache_read_miss_i;
	localparam signed [31:0] domino_pkg_ADDR_WIDTH = 32;
	input wire [31:0] miss_addr_i;
	output wire miss_detected_o;
	output wire [31:0] miss_addr_o;
	reg miss_q;
	localparam signed [31:0] domino_pkg_LINE_OFFSET_BITS = 6;
	localparam signed [31:0] domino_pkg_LINE_ADDR_WIDTH = domino_pkg_ADDR_WIDTH - domino_pkg_LINE_OFFSET_BITS;
	reg [domino_pkg_LINE_ADDR_WIDTH - 1:0] miss_line_q;
	wire [domino_pkg_LINE_ADDR_WIDTH - 1:0] miss_line_in = miss_addr_i[31:domino_pkg_LINE_OFFSET_BITS];
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin
			miss_q <= 1'b0;
			miss_line_q <= 1'sb0;
		end
		else begin
			miss_q <= evt_cache_read_miss_i;
			if (evt_cache_read_miss_i)
				miss_line_q <= miss_line_in;
		end
	assign miss_detected_o = evt_cache_read_miss_i && (!miss_q || (miss_line_in != miss_line_q));
	assign miss_addr_o = {miss_line_in, {domino_pkg_LINE_OFFSET_BITS {1'b0}}};
endmodule
module domino_history_buffers (
	clk_i,
	rst_ni,
	update_en_i,
	curr_miss_i,
	pre_miss_o,
	pre2_miss_o
);
	input wire clk_i;
	input wire rst_ni;
	input wire update_en_i;
	localparam signed [31:0] domino_pkg_ADDR_WIDTH = 32;
	input wire [31:0] curr_miss_i;
	output wire [31:0] pre_miss_o;
	output wire [31:0] pre2_miss_o;
	localparam signed [31:0] domino_pkg_LINE_OFFSET_BITS = 6;
	localparam signed [31:0] domino_pkg_LINE_ADDR_WIDTH = domino_pkg_ADDR_WIDTH - domino_pkg_LINE_OFFSET_BITS;
	reg [domino_pkg_LINE_ADDR_WIDTH - 1:0] pre_line_q;
	reg [domino_pkg_LINE_ADDR_WIDTH - 1:0] pre2_line_q;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin
			pre_line_q <= 1'sb0;
			pre2_line_q <= 1'sb0;
		end
		else if (update_en_i) begin
			pre2_line_q <= pre_line_q;
			pre_line_q <= curr_miss_i[31:domino_pkg_LINE_OFFSET_BITS];
		end
	assign pre_miss_o = {pre_line_q, {domino_pkg_LINE_OFFSET_BITS {1'b0}}};
	assign pre2_miss_o = {pre2_line_q, {domino_pkg_LINE_OFFSET_BITS {1'b0}}};
endmodule
module domino_xor_hash (
	addr_in1_i,
	addr_in2_i,
	hash_idx_o
);
	localparam signed [31:0] domino_pkg_ADDR_WIDTH = 32;
	input wire [31:0] addr_in1_i;
	input wire [31:0] addr_in2_i;
	localparam signed [31:0] domino_pkg_INDEX_WIDTH = 8;
	output wire [7:0] hash_idx_o;
	wire [31:0] folded_addr;
	assign folded_addr = addr_in1_i ^ addr_in2_i;
	assign hash_idx_o = (folded_addr[13:6] ^ folded_addr[21:14]) ^ folded_addr[29:22];
endmodule
module domino_mht_ram (
	clk_i,
	rst_ni,
	read_en_i,
	read_idx_i,
	read_tag_i,
	read_valid_o,
	read_data_o,
	write_en_i,
	write_idx_i,
	write_tag_i,
	write_data_i
);
	localparam signed [31:0] domino_pkg_TAG_WIDTH = 12;
	parameter [31:0] TAG_W = domino_pkg_TAG_WIDTH;
	input wire clk_i;
	input wire rst_ni;
	input wire read_en_i;
	localparam signed [31:0] domino_pkg_INDEX_WIDTH = 8;
	input wire [7:0] read_idx_i;
	input wire [TAG_W - 1:0] read_tag_i;
	output wire read_valid_o;
	localparam signed [31:0] domino_pkg_ADDR_WIDTH = 32;
	output wire [31:0] read_data_o;
	input wire write_en_i;
	input wire [7:0] write_idx_i;
	input wire [TAG_W - 1:0] write_tag_i;
	input wire [31:0] write_data_i;
	localparam signed [31:0] domino_pkg_LINE_OFFSET_BITS = 6;
	localparam signed [31:0] domino_pkg_LINE_ADDR_WIDTH = domino_pkg_ADDR_WIDTH - domino_pkg_LINE_OFFSET_BITS;
	localparam [31:0] ENTRY_W = TAG_W + domino_pkg_LINE_ADDR_WIDTH;
	reg [255:0] valid_array;
	(* ramstyle = "no_rw_check" *) reg [ENTRY_W - 1:0] entry_ram [0:255];
	reg [ENTRY_W - 1:0] ram_dout_q;
	reg rd_en_q;
	reg rd_bypass_q;
	reg rd_valid_bit_q;
	reg [TAG_W - 1:0] rd_tag_q;
	reg [TAG_W - 1:0] byp_tag_q;
	reg [domino_pkg_LINE_ADDR_WIDTH - 1:0] byp_line_q;
	wire [domino_pkg_LINE_ADDR_WIDTH - 1:0] write_line = write_data_i[31:domino_pkg_LINE_OFFSET_BITS];
	always @(posedge clk_i) begin
		if (write_en_i)
			entry_ram[write_idx_i] <= {write_tag_i, write_line};
		if (read_en_i)
			ram_dout_q <= entry_ram[read_idx_i];
	end
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin
			valid_array <= 1'sb0;
			rd_en_q <= 1'b0;
			rd_bypass_q <= 1'b0;
			rd_valid_bit_q <= 1'b0;
			rd_tag_q <= 1'sb0;
			byp_tag_q <= 1'sb0;
			byp_line_q <= 1'sb0;
		end
		else begin
			if (write_en_i)
				valid_array[write_idx_i] <= 1'b1;
			rd_en_q <= read_en_i;
			if (read_en_i) begin
				rd_bypass_q <= write_en_i && (write_idx_i == read_idx_i);
				rd_valid_bit_q <= valid_array[read_idx_i];
				rd_tag_q <= read_tag_i;
				byp_tag_q <= write_tag_i;
				byp_line_q <= write_line;
			end
		end
	wire [TAG_W - 1:0] ram_tag = ram_dout_q[ENTRY_W - 1:domino_pkg_LINE_ADDR_WIDTH];
	wire [domino_pkg_LINE_ADDR_WIDTH - 1:0] ram_line = ram_dout_q[domino_pkg_LINE_ADDR_WIDTH - 1:0];
	assign read_valid_o = (rd_en_q ? (rd_bypass_q ? byp_tag_q == rd_tag_q : rd_valid_bit_q && (ram_tag == rd_tag_q)) : 1'b0);
	assign read_data_o = {(rd_bypass_q ? byp_line_q : ram_line), {domino_pkg_LINE_OFFSET_BITS {1'b0}}};
endmodule
module domino_prefetcher_top (
	clk_i,
	rst_ni,
	evt_cache_read_miss_i,
	miss_addr_i,
	pref_req_o
);
	reg _sv2v_0;
	input wire clk_i;
	input wire rst_ni;
	input wire evt_cache_read_miss_i;
	localparam signed [31:0] domino_pkg_ADDR_WIDTH = 32;
	input wire [31:0] miss_addr_i;
	output wire [32:0] pref_req_o;
	wire miss_detected;
	wire [31:0] curr_miss_addr;
	wire [31:0] pre_miss;
	wire [31:0] pre2_miss;
	domino_trigger_detector u_trigger(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.evt_cache_read_miss_i(evt_cache_read_miss_i),
		.miss_addr_i(miss_addr_i),
		.miss_detected_o(miss_detected),
		.miss_addr_o(curr_miss_addr)
	);
	wire history_update_en;
	assign history_update_en = miss_detected && (curr_miss_addr != pre_miss);
	domino_history_buffers u_history(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.update_en_i(history_update_en),
		.curr_miss_i(curr_miss_addr),
		.pre_miss_o(pre_miss),
		.pre2_miss_o(pre2_miss)
	);
	reg deg0_pending_q;
	localparam signed [31:0] domino_pkg_LINE_OFFSET_BITS = 6;
	localparam signed [31:0] domino_pkg_LINE_ADDR_WIDTH = domino_pkg_ADDR_WIDTH - domino_pkg_LINE_OFFSET_BITS;
	reg [domino_pkg_LINE_ADDR_WIDTH - 1:0] trig_line_q;
	reg chain_active_q;
	reg [1:0] chain_cnt_q;
	reg [domino_pkg_LINE_ADDR_WIDTH - 1:0] chain_prev_line_q;
	reg [domino_pkg_LINE_ADDR_WIDTH - 1:0] chain_first_line_q;
	wire [31:0] trig_addr = {trig_line_q, {domino_pkg_LINE_OFFSET_BITS {1'b0}}};
	wire [31:0] chain_prev_addr = {chain_prev_line_q, {domino_pkg_LINE_OFFSET_BITS {1'b0}}};
	wire [31:0] chain_first_addr = {chain_first_line_q, {domino_pkg_LINE_OFFSET_BITS {1'b0}}};
	wire mht1_valid;
	wire mht2_valid;
	wire [31:0] mht1_data;
	wire [31:0] mht2_data;
	wire deg0_hit;
	wire [31:0] deg0_pred_addr;
	wire chain_step_hit;
	reg chain_lookup_en;
	reg [31:0] chain_lookup_older;
	reg [31:0] chain_lookup_newer;
	assign deg0_hit = deg0_pending_q && (mht2_valid || mht1_valid);
	assign deg0_pred_addr = (mht2_valid ? mht2_data : mht1_data);
	assign chain_step_hit = ((((chain_active_q && mht2_valid) && (mht2_data != {32 {1'sb0}})) && (mht2_data != chain_prev_addr)) && (mht2_data != chain_first_addr)) && (mht2_data != trig_addr);
	localparam signed [31:0] domino_pkg_MAX_EXTRA_DEGREE = 3;
	function automatic signed [1:0] sv2v_cast_2_signed;
		input signed [1:0] inp;
		sv2v_cast_2_signed = inp;
	endfunction
	always @(*) begin
		if (_sv2v_0)
			;
		chain_lookup_en = 1'b0;
		chain_lookup_older = 1'sb0;
		chain_lookup_newer = 1'sb0;
		if (!miss_detected) begin
			if ((deg0_hit && (deg0_pred_addr != {32 {1'sb0}})) && (deg0_pred_addr != trig_addr)) begin
				chain_lookup_en = 1'b1;
				chain_lookup_older = trig_addr;
				chain_lookup_newer = deg0_pred_addr;
			end
			else if (chain_step_hit && (chain_cnt_q < sv2v_cast_2_signed(domino_pkg_MAX_EXTRA_DEGREE))) begin
				chain_lookup_en = 1'b1;
				chain_lookup_older = chain_prev_addr;
				chain_lookup_newer = mht2_data;
			end
		end
	end
	localparam signed [31:0] domino_pkg_INDEX_WIDTH = 8;
	wire [7:0] write_hash_mht1;
	wire [7:0] write_hash_mht2;
	wire [7:0] read_hash_mht1;
	wire [7:0] read_hash_mht2;
	wire [31:0] mht2_read_addr_newer;
	wire [31:0] mht2_read_addr_older;
	localparam signed [31:0] domino_pkg_TAG_WIDTH = 12;
	wire [11:0] write_tag_mht1;
	wire [11:0] read_tag_mht1;
	wire [11:0] write_tag_mht2;
	wire [11:0] read_tag_mht2;
	assign mht2_read_addr_newer = (miss_detected ? curr_miss_addr : chain_lookup_newer);
	assign mht2_read_addr_older = (miss_detected ? pre_miss : chain_lookup_older);
	localparam signed [31:0] sv2v_uu_u_hash_write_mht1_domino_pkg_ADDR_WIDTH = 32;
	localparam [31:0] sv2v_uu_u_hash_write_mht1_ext_addr_in2_i_0 = 1'sb0;
	domino_xor_hash u_hash_write_mht1(
		.addr_in1_i(pre_miss),
		.addr_in2_i(sv2v_uu_u_hash_write_mht1_ext_addr_in2_i_0),
		.hash_idx_o(write_hash_mht1)
	);
	domino_xor_hash u_hash_write_mht2(
		.addr_in1_i(pre_miss),
		.addr_in2_i(pre2_miss),
		.hash_idx_o(write_hash_mht2)
	);
	localparam signed [31:0] sv2v_uu_u_hash_read_mht1_domino_pkg_ADDR_WIDTH = 32;
	localparam [31:0] sv2v_uu_u_hash_read_mht1_ext_addr_in2_i_0 = 1'sb0;
	domino_xor_hash u_hash_read_mht1(
		.addr_in1_i(curr_miss_addr),
		.addr_in2_i(sv2v_uu_u_hash_read_mht1_ext_addr_in2_i_0),
		.hash_idx_o(read_hash_mht1)
	);
	domino_xor_hash u_hash_read_mht2(
		.addr_in1_i(mht2_read_addr_newer),
		.addr_in2_i(mht2_read_addr_older),
		.hash_idx_o(read_hash_mht2)
	);
	function automatic [11:0] domino_pkg_domino_tag_mht1;
		input [31:0] addr;
		domino_pkg_domino_tag_mht1 = (addr[17:6] ^ addr[29:18]) ^ {10'b0000000000, addr[31:30]};
	endfunction
	assign write_tag_mht1 = domino_pkg_domino_tag_mht1(pre_miss);
	assign read_tag_mht1 = domino_pkg_domino_tag_mht1(curr_miss_addr);
	function automatic [11:0] domino_pkg_domino_tag_mht2;
		input [31:0] addr_older;
		input [31:0] addr_newer;
		reg [5:0] tag_older;
		reg [5:0] tag_newer;
		begin
			tag_older = ((addr_older[11:6] ^ addr_older[17:12]) ^ addr_older[23:18]) ^ addr_older[29:24];
			tag_newer = ((addr_newer[11:6] ^ addr_newer[17:12]) ^ addr_newer[23:18]) ^ addr_newer[29:24];
			domino_pkg_domino_tag_mht2 = {tag_older, tag_newer};
		end
	endfunction
	assign write_tag_mht2 = domino_pkg_domino_tag_mht2(pre2_miss, pre_miss);
	assign read_tag_mht2 = domino_pkg_domino_tag_mht2(mht2_read_addr_older, mht2_read_addr_newer);
	wire mht1_write_en;
	wire mht2_write_en;
	wire mht1_read_en;
	wire mht2_read_en;
	assign mht1_write_en = history_update_en && (pre_miss != {32 {1'sb0}});
	assign mht2_write_en = (history_update_en && (pre_miss != {32 {1'sb0}})) && (pre2_miss != {32 {1'sb0}});
	assign mht1_read_en = miss_detected;
	assign mht2_read_en = (miss_detected && (pre_miss != {32 {1'sb0}})) || chain_lookup_en;
	domino_mht_ram u_mht1(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.read_en_i(mht1_read_en),
		.read_idx_i(read_hash_mht1),
		.read_tag_i(read_tag_mht1),
		.read_valid_o(mht1_valid),
		.read_data_o(mht1_data),
		.write_en_i(mht1_write_en),
		.write_idx_i(write_hash_mht1),
		.write_tag_i(write_tag_mht1),
		.write_data_i(curr_miss_addr)
	);
	domino_mht_ram u_mht2(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.read_en_i(mht2_read_en),
		.read_idx_i(read_hash_mht2),
		.read_tag_i(read_tag_mht2),
		.read_valid_o(mht2_valid),
		.read_data_o(mht2_data),
		.write_en_i(mht2_write_en),
		.write_idx_i(write_hash_mht2),
		.write_tag_i(write_tag_mht2),
		.write_data_i(curr_miss_addr)
	);
	reg pref_valid_q;
	reg [domino_pkg_LINE_ADDR_WIDTH - 1:0] pref_line_q;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin
			pref_valid_q <= 1'b0;
			pref_line_q <= 1'sb0;
			deg0_pending_q <= 1'b0;
			trig_line_q <= 1'sb0;
			chain_active_q <= 1'b0;
			chain_cnt_q <= 2'd0;
			chain_prev_line_q <= 1'sb0;
			chain_first_line_q <= 1'sb0;
		end
		else begin
			deg0_pending_q <= miss_detected;
			if (miss_detected)
				trig_line_q <= curr_miss_addr[31:domino_pkg_LINE_OFFSET_BITS];
			if ((deg0_hit && (deg0_pred_addr != {32 {1'sb0}})) && (deg0_pred_addr != trig_addr)) begin
				pref_valid_q <= 1'b1;
				pref_line_q <= deg0_pred_addr[31:domino_pkg_LINE_OFFSET_BITS];
			end
			else if (!deg0_pending_q && chain_step_hit) begin
				pref_valid_q <= 1'b1;
				pref_line_q <= mht2_data[31:domino_pkg_LINE_OFFSET_BITS];
			end
			else
				pref_valid_q <= 1'b0;
			if (miss_detected) begin
				chain_active_q <= 1'b0;
				chain_cnt_q <= 2'd0;
			end
			else if ((deg0_hit && (deg0_pred_addr != {32 {1'sb0}})) && (deg0_pred_addr != trig_addr)) begin
				chain_active_q <= 1'b1;
				chain_cnt_q <= 2'd1;
				chain_prev_line_q <= deg0_pred_addr[31:domino_pkg_LINE_OFFSET_BITS];
				chain_first_line_q <= deg0_pred_addr[31:domino_pkg_LINE_OFFSET_BITS];
			end
			else if (chain_active_q) begin
				if (chain_step_hit && (chain_cnt_q < sv2v_cast_2_signed(domino_pkg_MAX_EXTRA_DEGREE))) begin
					chain_cnt_q <= chain_cnt_q + 2'd1;
					chain_prev_line_q <= mht2_data[31:domino_pkg_LINE_OFFSET_BITS];
				end
				else begin
					chain_active_q <= 1'b0;
					chain_cnt_q <= 2'd0;
				end
			end
		end
	assign pref_req_o[32] = pref_valid_q;
	assign pref_req_o[31-:domino_pkg_ADDR_WIDTH] = {pref_line_q, {domino_pkg_LINE_OFFSET_BITS {1'b0}}};
	initial _sv2v_0 = 0;
endmodule
