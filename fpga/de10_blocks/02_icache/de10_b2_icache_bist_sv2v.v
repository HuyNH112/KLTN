module icache_data_array (
	clk_i,
	rst_ni,
	wr_en,
	wr_set,
	wr_way,
	wr_data,
	rd_set,
	rd_ways,
	rd_data_way0,
	rd_data_way1
);
	input wire clk_i;
	input wire rst_ni;
	input wire wr_en;
	input wire [5:0] wr_set;
	input wire wr_way;
	input wire [511:0] wr_data;
	input wire [5:0] rd_set;
	input wire [1:0] rd_ways;
	output wire [511:0] rd_data_way0;
	output wire [511:0] rd_data_way1;
	(* ramstyle = "no_rw_check" *) reg [511:0] sram_way0 [0:63];
	(* ramstyle = "no_rw_check" *) reg [511:0] sram_way1 [0:63];
	reg [511:0] rd_data_way0_q;
	reg [511:0] rd_data_way1_q;
	wire _unused_rst_rd;
	assign _unused_rst_rd = &{1'b0, rst_ni, rd_ways};
	always @(posedge clk_i) begin
		if (wr_en && !wr_way)
			sram_way0[wr_set] <= wr_data;
		rd_data_way0_q <= sram_way0[rd_set];
	end
	always @(posedge clk_i) begin
		if (wr_en && wr_way)
			sram_way1[wr_set] <= wr_data;
		rd_data_way1_q <= sram_way1[rd_set];
	end
	assign rd_data_way0 = rd_data_way0_q;
	assign rd_data_way1 = rd_data_way1_q;
endmodule
module icache_tag_array (
	clk_i,
	rst_ni,
	wr_en,
	wr_set,
	wr_way,
	wr_tag,
	wr_valid,
	rd_set,
	rd_tag_way0,
	rd_valid_way0,
	rd_tag_way1,
	rd_valid_way1,
	plru_wr_en,
	plru_wr_set,
	plru_wr_val,
	plru_rd_set,
	plru_rd_val,
	flush_all_i
);
	input wire clk_i;
	input wire rst_ni;
	input wire wr_en;
	input wire [5:0] wr_set;
	input wire wr_way;
	input wire [19:0] wr_tag;
	input wire wr_valid;
	input wire [5:0] rd_set;
	output wire [19:0] rd_tag_way0;
	output wire rd_valid_way0;
	output wire [19:0] rd_tag_way1;
	output wire rd_valid_way1;
	input wire plru_wr_en;
	input wire [5:0] plru_wr_set;
	input wire plru_wr_val;
	input wire [5:0] plru_rd_set;
	output wire plru_rd_val;
	input flush_all_i;
	(* ramstyle = "no_rw_check" *) reg [19:0] tag_sram [0:63][0:1];
	reg [19:0] rd_tag_way0_q;
	reg [19:0] rd_tag_way1_q;
	reg valid_sram [0:63][0:1];
	reg rd_valid_way0_q;
	reg rd_valid_way1_q;
	reg plru_sram [0:63];
	always @(posedge clk_i)
		if (wr_en)
			tag_sram[wr_set][wr_way] <= wr_tag;
		else begin
			rd_tag_way0_q <= tag_sram[rd_set][0];
			rd_tag_way1_q <= tag_sram[rd_set][1];
		end
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin
			begin : sv2v_autoblock_1
				reg signed [31:0] i;
				for (i = 0; i < 64; i = i + 1)
					begin
						valid_sram[i][0] <= 1'b0;
						valid_sram[i][1] <= 1'b0;
					end
			end
			rd_valid_way0_q <= 1'b0;
			rd_valid_way1_q <= 1'b0;
		end
		else if (flush_all_i) begin
			begin : sv2v_autoblock_2
				reg signed [31:0] i;
				for (i = 0; i < 64; i = i + 1)
					begin
						valid_sram[i][0] <= 1'b0;
						valid_sram[i][1] <= 1'b0;
					end
			end
			rd_valid_way0_q <= 1'b0;
			rd_valid_way1_q <= 1'b0;
		end
		else if (wr_en)
			valid_sram[wr_set][wr_way] <= wr_valid;
		else begin
			rd_valid_way0_q <= valid_sram[rd_set][0];
			rd_valid_way1_q <= valid_sram[rd_set][1];
		end
	assign rd_tag_way0 = rd_tag_way0_q;
	assign rd_valid_way0 = rd_valid_way0_q;
	assign rd_tag_way1 = rd_tag_way1_q;
	assign rd_valid_way1 = rd_valid_way1_q;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin : sv2v_autoblock_3
			reg signed [31:0] i;
			for (i = 0; i < 64; i = i + 1)
				plru_sram[i] <= 1'b0;
		end
		else if (plru_wr_en)
			plru_sram[plru_wr_set] <= plru_wr_val;
	assign plru_rd_val = (plru_wr_en && (plru_wr_set == plru_rd_set) ? plru_wr_val : plru_sram[plru_rd_set]);
endmodule
module icache_comparator (
	tag_in,
	tag_way0,
	valid_way0,
	tag_way1,
	valid_way1,
	hit_way0,
	hit_way1,
	hit
);
	input wire [19:0] tag_in;
	input wire [19:0] tag_way0;
	input wire valid_way0;
	input wire [19:0] tag_way1;
	input wire valid_way1;
	output wire hit_way0;
	output wire hit_way1;
	output wire hit;
	assign hit_way0 = (tag_in == tag_way0) && valid_way0;
	assign hit_way1 = (tag_in == tag_way1) && valid_way1;
	assign hit = hit_way0 || hit_way1;
endmodule
module icache_replacement (
	clk_i,
	rst_ni,
	hit,
	hit_way,
	hit_set,
	miss,
	miss_set,
	victim_way,
	plru_wr_en,
	plru_wr_set,
	plru_wr_val,
	plru_rd_val
);
	input wire clk_i;
	input wire rst_ni;
	input wire hit;
	input wire hit_way;
	input wire [5:0] hit_set;
	input wire miss;
	input wire [5:0] miss_set;
	output wire victim_way;
	output reg plru_wr_en;
	output reg [5:0] plru_wr_set;
	output reg plru_wr_val;
	input wire plru_rd_val;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni)
			plru_wr_en <= 1'b0;
		else if (hit) begin
			plru_wr_en <= 1'b1;
			plru_wr_set <= hit_set;
			plru_wr_val <= ~hit_way;
		end
		else
			plru_wr_en <= 1'b0;
	assign victim_way = plru_rd_val;
endmodule
module icache_wrapper (
	clk_i,
	rst_ni,
	instr_req_i,
	instr_addr_i,
	instr_gnt_o,
	instr_rvalid_o,
	instr_rdata_o,
	instr_err_o,
	mem_req_o,
	mem_addr_o,
	mem_we_o,
	mem_ack_i,
	mem_rvalid_i,
	mem_rdata_i,
	mem_rready_o,
	hit_o,
	miss_o,
	mem_err_i,
	flush_req_i,
	flush_ack_o
);
	parameter [0:0] PIPELINED_GNT = 1'b0;
	input wire clk_i;
	input wire rst_ni;
	input wire instr_req_i;
	input wire [31:2] instr_addr_i;
	output wire instr_gnt_o;
	output wire instr_rvalid_o;
	output wire [31:0] instr_rdata_o;
	output wire instr_err_o;
	output wire mem_req_o;
	output wire [31:0] mem_addr_o;
	output wire mem_we_o;
	input wire mem_ack_i;
	input wire mem_rvalid_i;
	input wire [63:0] mem_rdata_i;
	output wire mem_rready_o;
	output wire hit_o;
	output wire miss_o;
	input mem_err_i;
	input flush_req_i;
	output wire flush_ack_o;
	wire [31:0] addr_dec;
	wire cache_hit;
	wire cache_hit_way0;
	wire cache_hit_way1;
	wire [511:0] cache_line_data_way0;
	wire [511:0] cache_line_data_way1;
	wire [511:0] cache_line_data;
	wire [31:0] cache_instruction;
	reg [2:0] state;
	reg [31:0] req_addr_r;
	reg [31:0] rsp_data_r;
	reg rsp_valid_q;
	reg rsp_err_q;
	wire [5:0] bram_rd_set;
	reg [511:0] refill_data_r;
	reg [2:0] refill_counter;
	reg victim_way_r;
	reg refill_err_r;
	reg flush_pending_r;
	wire flush_all;
	wire [19:0] tag_way0;
	wire [19:0] tag_way1;
	wire valid_way0;
	wire valid_way1;
	wire plru_rd_val;
	wire victim_way;
	wire plru_wr_en;
	wire plru_wr_val;
	wire [5:0] plru_wr_set;
	wire wr_en;
	wire wr_way;
	wire [5:0] wr_set;
	wire [511:0] wr_data;
	wire replacement_update;
	wire replacement_way;
	function automatic [31:0] icache_pkg_decode_addr;
		input [31:0] addr;
		begin
			icache_pkg_decode_addr[31-:20] = addr[31:12];
			icache_pkg_decode_addr[11-:6] = addr[11:6];
			icache_pkg_decode_addr[5-:6] = addr[5:0];
		end
	endfunction
	assign addr_dec = icache_pkg_decode_addr(req_addr_r);
	assign instr_gnt_o = ((rst_ni && !flush_pending_r) && !flush_req_i) && ((state == 3'd0) || (PIPELINED_GNT && ((state == 3'd5) || ((state == 3'd1) && cache_hit))));
	assign bram_rd_set = (instr_req_i && instr_gnt_o ? instr_addr_i[11:6] : addr_dec[11-:6]);
	assign mem_req_o = rst_ni && (state == 3'd2);
	assign mem_addr_o = {req_addr_r[31:6], 6'b000000};
	assign mem_we_o = 1'b0;
	assign mem_rready_o = rst_ni && ((state == 3'd3) || ((state == 3'd2) && mem_ack_i));
	assign wr_en = (rst_ni && (state == 3'd4)) && !refill_err_r;
	assign flush_all = rst_ni && (state == 3'd6);
	assign flush_ack_o = rst_ni && (state == 3'd6);
	assign wr_set = addr_dec[11-:6];
	assign wr_way = victim_way_r;
	assign wr_data = refill_data_r;
	icache_data_array data_array_inst(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.wr_en(wr_en),
		.wr_set(wr_set),
		.wr_way(wr_way),
		.wr_data(wr_data),
		.rd_set(bram_rd_set),
		.rd_ways(2'b11),
		.rd_data_way0(cache_line_data_way0),
		.rd_data_way1(cache_line_data_way1)
	);
	icache_tag_array tag_array_inst(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.wr_en(wr_en),
		.wr_set(wr_set),
		.wr_way(wr_way),
		.wr_tag(addr_dec[31-:20]),
		.wr_valid(1'b1),
		.rd_set(bram_rd_set),
		.rd_tag_way0(tag_way0),
		.rd_valid_way0(valid_way0),
		.rd_tag_way1(tag_way1),
		.rd_valid_way1(valid_way1),
		.plru_wr_en(plru_wr_en),
		.plru_wr_set(plru_wr_set),
		.plru_wr_val(plru_wr_val),
		.plru_rd_set(addr_dec[11-:6]),
		.plru_rd_val(plru_rd_val),
		.flush_all_i(flush_all)
	);
	icache_comparator comparator_inst(
		.tag_in(addr_dec[31-:20]),
		.tag_way0(tag_way0),
		.valid_way0(valid_way0),
		.tag_way1(tag_way1),
		.valid_way1(valid_way1),
		.hit_way0(cache_hit_way0),
		.hit_way1(cache_hit_way1),
		.hit(cache_hit)
	);
	assign replacement_update = hit_o || wr_en;
	assign replacement_way = (wr_en ? victim_way_r : cache_hit_way1);
	icache_replacement replacement_inst(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.hit(replacement_update),
		.hit_way(replacement_way),
		.hit_set(addr_dec[11-:6]),
		.miss(miss_o),
		.miss_set(addr_dec[11-:6]),
		.victim_way(victim_way),
		.plru_wr_en(plru_wr_en),
		.plru_wr_set(plru_wr_set),
		.plru_wr_val(plru_wr_val),
		.plru_rd_val(plru_rd_val)
	);
	assign cache_line_data = (cache_hit_way0 ? cache_line_data_way0 : cache_line_data_way1);
	function automatic [31:0] icache_pkg_extract_instr;
		input [511:0] line_data;
		input [5:0] byte_offset;
		reg [5:0] word_offset;
		begin
			word_offset = byte_offset[5:2];
			icache_pkg_extract_instr = line_data[word_offset * 32+:32];
		end
	endfunction
	assign cache_instruction = icache_pkg_extract_instr(cache_line_data, addr_dec[5-:6]);
	assign instr_rdata_o = rsp_data_r;
	assign instr_rvalid_o = rst_ni && rsp_valid_q;
	assign instr_err_o = (rst_ni && rsp_valid_q) && rsp_err_q;
	assign hit_o = (rst_ni && (state == 3'd1)) && cache_hit;
	assign miss_o = (rst_ni && (state == 3'd1)) && !cache_hit;
	always @(posedge clk_i or negedge rst_ni)
		if (!rst_ni) begin
			state <= 3'd0;
			req_addr_r <= 1'sb0;
			rsp_data_r <= 1'sb0;
			rsp_valid_q <= 1'b0;
			rsp_err_q <= 1'b0;
			refill_data_r <= 1'sb0;
			refill_counter <= 1'sb0;
			victim_way_r <= 1'b0;
			refill_err_r <= 1'b0;
			flush_pending_r <= 1'b0;
		end
		else begin
			rsp_valid_q <= 1'b0;
			rsp_err_q <= 1'b0;
			if ((flush_req_i && (state != 3'd0)) && (state != 3'd6))
				flush_pending_r <= 1'b1;
			else if (state == 3'd6)
				flush_pending_r <= 1'b0;
			case (state)
				3'd0: begin
					refill_err_r <= 1'b0;
					if (flush_pending_r || flush_req_i) begin
						flush_pending_r <= 1'b0;
						state <= 3'd6;
					end
					else if (instr_req_i && instr_gnt_o) begin
						req_addr_r <= {instr_addr_i, 2'b00};
						state <= 3'd1;
					end
				end
				3'd1:
					if (cache_hit) begin
						rsp_valid_q <= 1'b1;
						rsp_data_r <= cache_instruction;
						rsp_err_q <= 1'b0;
						refill_err_r <= 1'b0;
						if ((PIPELINED_GNT && instr_req_i) && instr_gnt_o) begin
							req_addr_r <= {instr_addr_i, 2'b00};
							state <= 3'd1;
						end
						else
							state <= 3'd5;
					end
					else begin
						if (!valid_way0)
							victim_way_r <= 1'b0;
						else if (!valid_way1)
							victim_way_r <= 1'b1;
						else
							victim_way_r <= victim_way;
						refill_data_r <= 1'sb0;
						refill_counter <= 1'sb0;
						refill_err_r <= 1'b0;
						state <= 3'd2;
					end
				3'd2:
					if (mem_req_o && mem_ack_i) begin
						state <= 3'd3;
						if (mem_rvalid_i && mem_rready_o) begin
							refill_data_r[63:0] <= mem_rdata_i;
							refill_err_r <= refill_err_r | mem_err_i;
							refill_counter <= 3'd1;
						end
					end
				3'd3:
					if (mem_rvalid_i && mem_rready_o) begin
						refill_data_r[refill_counter * 64+:64] <= mem_rdata_i;
						refill_err_r <= refill_err_r | mem_err_i;
						if (refill_counter == 3'd7)
							state <= 3'd4;
						else
							refill_counter <= refill_counter + 3'd1;
					end
				3'd4: begin
					rsp_valid_q <= 1'b1;
					rsp_data_r <= (refill_err_r ? 32'h00000000 : icache_pkg_extract_instr(refill_data_r, addr_dec[5-:6]));
					rsp_err_q <= refill_err_r;
					state <= 3'd5;
				end
				3'd5:
					if (PIPELINED_GNT && (flush_pending_r || flush_req_i)) begin
						flush_pending_r <= 1'b0;
						state <= 3'd6;
					end
					else if ((PIPELINED_GNT && instr_req_i) && instr_gnt_o) begin
						req_addr_r <= {instr_addr_i, 2'b00};
						state <= 3'd1;
					end
					else
						state <= 3'd0;
				3'd6: begin
					flush_pending_r <= 1'b0;
					state <= 3'd0;
				end
				default: state <= 3'd0;
			endcase
		end
endmodule
module icache_top (
	clk_i,
	rst_ni,
	instr_req_i,
	instr_addr_i,
	instr_gnt_o,
	instr_rvalid_o,
	instr_rdata_o,
	instr_err_o,
	mem_req_o,
	mem_addr_o,
	mem_we_o,
	mem_ack_i,
	mem_rvalid_i,
	mem_rdata_i,
	mem_rready_o,
	flush_req_i,
	flush_ack_o,
	mem_err_i,
	hit_o,
	miss_o
);
	parameter [0:0] PIPELINED_GNT = 1'b0;
	input wire clk_i;
	input wire rst_ni;
	input wire instr_req_i;
	input wire [31:2] instr_addr_i;
	output wire instr_gnt_o;
	output wire instr_rvalid_o;
	output wire [31:0] instr_rdata_o;
	output wire instr_err_o;
	output wire mem_req_o;
	output wire [31:0] mem_addr_o;
	output wire mem_we_o;
	input wire mem_ack_i;
	input wire mem_rvalid_i;
	input wire [63:0] mem_rdata_i;
	output wire mem_rready_o;
	input wire flush_req_i;
	output wire flush_ack_o;
	input mem_err_i;
	output wire hit_o;
	output wire miss_o;
	wire icache_hit;
	wire icache_miss;
	icache_wrapper #(.PIPELINED_GNT(PIPELINED_GNT)) icache_wrapper_inst(
		.clk_i(clk_i),
		.rst_ni(rst_ni),
		.instr_req_i(instr_req_i),
		.instr_addr_i(instr_addr_i),
		.instr_gnt_o(instr_gnt_o),
		.instr_rvalid_o(instr_rvalid_o),
		.instr_rdata_o(instr_rdata_o),
		.instr_err_o(instr_err_o),
		.mem_req_o(mem_req_o),
		.mem_addr_o(mem_addr_o),
		.mem_we_o(mem_we_o),
		.mem_ack_i(mem_ack_i),
		.mem_rvalid_i(mem_rvalid_i),
		.mem_rdata_i(mem_rdata_i),
		.mem_rready_o(mem_rready_o),
		.hit_o(icache_hit),
		.miss_o(icache_miss),
		.mem_err_i(mem_err_i),
		.flush_req_i(flush_req_i),
		.flush_ack_o(flush_ack_o)
	);
	assign hit_o = icache_hit;
	assign miss_o = icache_miss;
endmodule
module de2_b2_icache_bist_top (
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
	wire instr_req;
	wire [31:2] instr_addr;
	wire instr_gnt;
	wire instr_rvalid;
	wire instr_err;
	wire [31:0] instr_rdata;
	wire mem_req;
	wire mem_we;
	wire mem_rready;
	wire [31:0] mem_addr;
	wire mem_ack;
	wire mem_rvalid;
	wire [63:0] mem_rdata;
	wire hit_evt;
	wire miss_evt;
	icache_top #(.PIPELINED_GNT(1'b0)) u_icache(
		.clk_i(CLOCK_50),
		.rst_ni(rst_n),
		.instr_req_i(instr_req),
		.instr_addr_i(instr_addr),
		.instr_gnt_o(instr_gnt),
		.instr_rvalid_o(instr_rvalid),
		.instr_rdata_o(instr_rdata),
		.instr_err_o(instr_err),
		.mem_req_o(mem_req),
		.mem_addr_o(mem_addr),
		.mem_we_o(mem_we),
		.mem_ack_i(mem_ack),
		.mem_rvalid_i(mem_rvalid),
		.mem_rdata_i(mem_rdata),
		.mem_rready_o(mem_rready),
		.flush_req_i(1'b0),
		.flush_ack_o(),
		.mem_err_i(1'b0),
		.hit_o(hit_evt),
		.miss_o(miss_evt)
	);
	reg refill_busy_q;
	reg [2:0] beat_q;
	reg [3:0] refill_cnt_q;
	assign mem_ack = mem_req && !refill_busy_q;
	assign mem_rvalid = refill_busy_q;
	assign mem_rdata = {32'hcafe1000 + {28'd0, beat_q, 1'b1}, 32'hcafe1000 + {28'd0, beat_q, 1'b0}};
	localparam [2:0] S_IDLE = 0;
	localparam [2:0] S_REQ1 = 1;
	localparam [2:0] S_WAIT1 = 2;
	localparam [2:0] S_REQ2 = 3;
	localparam [2:0] S_WAIT2 = 4;
	localparam [2:0] S_DONE = 5;
	reg [2:0] st_q;
	reg [23:0] word1_q;
	reg [23:0] word2_q;
	reg miss_ok_q;
	reg hit_ok_q;
	assign instr_req = (st_q == S_REQ1) || (st_q == S_REQ2);
	assign instr_addr = (st_q == S_REQ1 ? 30'h00000040 : 30'h00000041);
	always @(posedge CLOCK_50 or negedge rst_n)
		if (!rst_n) begin
			hb_cnt <= 25'd0;
			start_sync <= 2'b11;
			refill_busy_q <= 1'b0;
			beat_q <= 3'd0;
			refill_cnt_q <= 4'd0;
			st_q <= S_IDLE;
			word1_q <= 24'h000000;
			word2_q <= 24'h000000;
			miss_ok_q <= 1'b0;
			hit_ok_q <= 1'b0;
		end
		else begin
			hb_cnt <= hb_cnt + 25'd1;
			start_sync <= {start_sync[0], KEY[1]};
			if (mem_ack) begin
				refill_busy_q <= 1'b1;
				beat_q <= 3'd0;
				refill_cnt_q <= refill_cnt_q + 4'd1;
			end
			else if (refill_busy_q && mem_rready) begin
				if (beat_q == 3'd7)
					refill_busy_q <= 1'b0;
				else
					beat_q <= beat_q + 3'd1;
			end
			case (st_q)
				S_IDLE:
					if (!start_sync[1])
						st_q <= S_REQ1;
				S_REQ1:
					if (instr_gnt)
						st_q <= S_WAIT1;
				S_WAIT1:
					if (instr_rvalid) begin
						word1_q <= instr_rdata[23:0];
						miss_ok_q <= ((instr_rdata == 32'hcafe1000) && (refill_cnt_q == 4'd1)) && !instr_err;
						st_q <= S_REQ2;
					end
				S_REQ2:
					if (instr_gnt)
						st_q <= S_WAIT2;
				S_WAIT2:
					if (instr_rvalid) begin
						word2_q <= instr_rdata[23:0];
						hit_ok_q <= ((instr_rdata == 32'hcafe1001) && (refill_cnt_q == 4'd1)) && !instr_err;
						st_q <= S_DONE;
					end
				S_DONE:
					;
				default: st_q <= S_IDLE;
			endcase
		end
	wire done_flag = st_q == S_DONE;
	wire pass_flag = (done_flag && miss_ok_q) && hit_ok_q;
	wire fail_flag = done_flag && !pass_flag;
	assign LEDR[0] = done_flag;
	assign LEDR[1] = pass_flag;
	assign LEDR[2] = fail_flag;
	assign LEDR[3] = miss_ok_q;
	assign LEDR[4] = hit_ok_q;
	assign LEDR[5] = (st_q != S_IDLE) && !done_flag;
	assign LEDR[6] = SW[0];
	assign LEDR[7] = refill_cnt_q != 4'd0;
	assign LEDR[8] = (|KEY[3:2] & |SW[9:1]) & (((hit_evt | miss_evt) | mem_we) | (|mem_addr));
	assign LEDR[9] = hb_cnt[24];
	wire [23:0] hex_val = (SW[0] ? word1_q : word2_q);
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
endmodule
