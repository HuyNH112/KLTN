module icache_wrapper #(
  parameter bit PIPELINED_GNT = 1'b0
) (
  input  logic         clk_i,
  input  logic         rst_ni,
  
  // === CPU FETCH PORT (from CV32E40P IF) ===
  input  logic         instr_req_i,       // Request valid
  input  logic [31:2]  instr_addr_i,      // Word-aligned
  output logic         instr_gnt_o,       // Ready when no request is outstanding
  output logic         instr_rvalid_o,    // Response valid
  output logic [31:0]  instr_rdata_o,     // 32-bit instruction
  output logic         instr_err_o,       // Error (rare)
  
  // === L2 MEMORY PORT (OBI to L2 SRAM) ===
  output logic         mem_req_o,
  output logic [31:0]  mem_addr_o,        // [31:6] line-aligned
  output logic         mem_we_o,          // Always 0 (read-only)
  input  logic         mem_ack_i,
  input  logic         mem_rvalid_i,
  input  logic [63:0]  mem_rdata_i,       // 8 bytes/cycle
  output logic         mem_rready_o,
  
  // Monitoring
  output logic         hit_o,
  output logic         miss_o,

  // Error & Safe Flush Control (optional defaults preserve unit-TB compatibility)
  input  logic         mem_err_i = 1'b0,
  input  logic         flush_req_i = 1'b0,
  output logic         flush_ack_o
);

  // Internal signals
  icache_pkg::addr_t addr_dec;
  logic cache_hit, cache_hit_way0, cache_hit_way1;
  logic [511:0] cache_line_data_way0, cache_line_data_way1, cache_line_data;
  logic [31:0] cache_instruction;
  typedef enum logic [2:0] {
    IDLE, TAG_LOOKUP, MEM_REQUEST, REFILL, INSTALL, RESPONSE, FLUSH
  } state_t;
  state_t state;
  logic [31:0] req_addr_r;
  logic [31:0] rsp_data_r;
  logic        rsp_valid_q;
  logic        rsp_err_q;
  logic [5:0]  bram_rd_set;
  logic [511:0] refill_data_r;
  logic [2:0] refill_counter;
  logic victim_way_r;
  logic refill_err_r;
  logic flush_pending_r;
  logic flush_all;
  logic [19:0] tag_way0, tag_way1;
  logic valid_way0, valid_way1;
  logic plru_rd_val, victim_way;
  logic plru_wr_en, plru_wr_val;
  logic [5:0] plru_wr_set;
  logic wr_en, wr_way;
  logic [5:0] wr_set;
  logic [511:0] wr_data;
  logic replacement_update, replacement_way;
  
  // Decode address
  assign addr_dec = icache_pkg::decode_addr(req_addr_r);
  
  // Request handling (OBI A-channel):
  // - PIPELINED_GNT=0: single-outstanding (100% compatible with unit TBs IC-002..013)
  // - PIPELINED_GNT=1: back-to-back hit pipeline (1 instr/cycle peak throughput)
  assign instr_gnt_o = rst_ni && !flush_pending_r && !flush_req_i && (
                         (state == IDLE) ||
                         (PIPELINED_GNT && (
                           (state == RESPONSE) ||
                           ((state == TAG_LOOKUP) && cache_hit)
                         ))
                       );

  // Synchronous BRAM set address: capture incoming CPU set on grant edge, else hold req_addr_r set
  assign bram_rd_set = (instr_req_i && instr_gnt_o) ? instr_addr_i[11:6] : addr_dec.index;

  assign mem_req_o = rst_ni && (state == MEM_REQUEST);
  assign mem_addr_o = {req_addr_r[31:6], 6'b0};
  assign mem_we_o = 1'b0;
  // Also accept the first beat if it arrives with the request ACK.
  assign mem_rready_o = rst_ni && ((state == REFILL) ||
                                ((state == MEM_REQUEST) && mem_ack_i));
  assign wr_en = rst_ni && (state == INSTALL) && !refill_err_r;
  assign flush_all = rst_ni && (state == FLUSH);
  assign flush_ack_o = rst_ni && (state == FLUSH);
  assign wr_set = addr_dec.index;
  assign wr_way = victim_way_r;
  assign wr_data = refill_data_r;
  
  // Data array read (synchronous Block RAM)
  icache_data_array data_array_inst (
    .clk_i            (clk_i),
    .rst_ni          (rst_ni),
    .wr_en          (wr_en),
    .wr_set         (wr_set),
    .wr_way         (wr_way),
    .wr_data        (wr_data),
    .rd_set         (bram_rd_set),
    .rd_ways        (2'b11),  // Read both ways in parallel
    .rd_data_way0   (cache_line_data_way0),
    .rd_data_way1   (cache_line_data_way1)
  );
  
  icache_tag_array tag_array_inst (
    .clk_i(clk_i), .rst_ni(rst_ni),
    .wr_en(wr_en), .wr_set(wr_set), .wr_way(wr_way),
    .wr_tag(addr_dec.tag), .wr_valid(1'b1),
    .rd_set(bram_rd_set),
    .rd_tag_way0(tag_way0), .rd_valid_way0(valid_way0),
    .rd_tag_way1(tag_way1), .rd_valid_way1(valid_way1),
    .plru_wr_en(plru_wr_en), .plru_wr_set(plru_wr_set),
    .plru_wr_val(plru_wr_val), .plru_rd_set(addr_dec.index),
    .plru_rd_val(plru_rd_val),
    .flush_all_i(flush_all)
  );

  icache_comparator comparator_inst (
    .tag_in(addr_dec.tag),
    .tag_way0(tag_way0), .valid_way0(valid_way0),
    .tag_way1(tag_way1), .valid_way1(valid_way1),
    .hit_way0(cache_hit_way0), .hit_way1(cache_hit_way1),
    .hit(cache_hit)
  );

  assign replacement_update = hit_o || wr_en;
  assign replacement_way = wr_en ? victim_way_r : cache_hit_way1;
  icache_replacement replacement_inst (
    .clk_i(clk_i), .rst_ni(rst_ni),
    .hit(replacement_update), .hit_way(replacement_way),
    .hit_set(addr_dec.index), .miss(miss_o),
    .miss_set(addr_dec.index), .victim_way(victim_way),
    .plru_wr_en(plru_wr_en), .plru_wr_set(plru_wr_set),
    .plru_wr_val(plru_wr_val), .plru_rd_val(plru_rd_val)
  );
  
  // Select data from hit way
  assign cache_line_data = cache_hit_way0 ? cache_line_data_way0 : cache_line_data_way1;
  
  // Extract 32-bit instruction from 512-bit line (call function, not instantiate module)
  assign cache_instruction = icache_pkg::extract_instr(
    cache_line_data,
    addr_dec.offset
  );
  
  // Response handling (OBI R-channel)
  assign instr_rdata_o  = rsp_data_r;
  assign instr_rvalid_o = rst_ni && rsp_valid_q;
  assign instr_err_o    = rst_ni && rsp_valid_q && rsp_err_q;
  
  // Miss monitoring
  assign hit_o  = rst_ni && (state == TAG_LOOKUP) && cache_hit;
  assign miss_o = rst_ni && (state == TAG_LOOKUP) && !cache_hit;

  // Control FSM (supports both 1-outstanding legacy mode and pipelined hit mode)
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      state <= IDLE;
      req_addr_r <= '0;
      rsp_data_r <= '0;
      rsp_valid_q <= 1'b0;
      rsp_err_q <= 1'b0;
      refill_data_r <= '0;
      refill_counter <= '0;
      victim_way_r <= 1'b0;
      refill_err_r <= 1'b0;
      flush_pending_r <= 1'b0;
    end else begin
      rsp_valid_q <= 1'b0;
      rsp_err_q   <= 1'b0;

      if (flush_req_i && (state != IDLE) && (state != FLUSH)) begin
        flush_pending_r <= 1'b1;
      end else if (state == FLUSH) begin
        flush_pending_r <= 1'b0;
      end

      case (state)
        IDLE: begin
          refill_err_r <= 1'b0;
          if (flush_pending_r || flush_req_i) begin
            flush_pending_r <= 1'b0;
            state <= FLUSH;
          end else if (instr_req_i && instr_gnt_o) begin
            req_addr_r <= {instr_addr_i, 2'b00};
            state <= TAG_LOOKUP;
          end
        end
        TAG_LOOKUP: begin
          if (cache_hit) begin
            rsp_valid_q <= 1'b1;
            rsp_data_r  <= cache_instruction;
            rsp_err_q   <= 1'b0;
            refill_err_r <= 1'b0;
            if (PIPELINED_GNT && instr_req_i && instr_gnt_o) begin
              req_addr_r <= {instr_addr_i, 2'b00};
              state <= TAG_LOOKUP;
            end else begin
              state <= RESPONSE;
            end
          end else begin
            if (!valid_way0) victim_way_r <= 1'b0;
            else if (!valid_way1) victim_way_r <= 1'b1;
            else victim_way_r <= victim_way;
            refill_data_r <= '0;
            refill_counter <= '0;
            refill_err_r <= 1'b0;
            state <= MEM_REQUEST;
          end
        end
        MEM_REQUEST: begin
          if (mem_req_o && mem_ack_i) begin
            state <= REFILL;
            if (mem_rvalid_i && mem_rready_o) begin
              refill_data_r[63:0] <= mem_rdata_i;
              refill_err_r <= refill_err_r | mem_err_i;
              refill_counter <= 3'd1;
            end
          end
        end
        REFILL: begin
          if (mem_rvalid_i && mem_rready_o) begin
            refill_data_r[refill_counter * 64 +: 64] <= mem_rdata_i;
            refill_err_r <= refill_err_r | mem_err_i;
            if (refill_counter == 3'd7) state <= INSTALL;
            else refill_counter <= refill_counter + 3'd1;
          end
        end
        INSTALL: begin
          // Do not cache poisoned lines on L2 bus error; still answer CPU with err_o.
          rsp_valid_q <= 1'b1;
          rsp_data_r  <= refill_err_r ? 32'h0 : icache_pkg::extract_instr(refill_data_r, addr_dec.offset);
          rsp_err_q   <= refill_err_r;
          state       <= RESPONSE;
        end
        RESPONSE: begin
          if (PIPELINED_GNT && (flush_pending_r || flush_req_i)) begin
            flush_pending_r <= 1'b0;
            state <= FLUSH;
          end else if (PIPELINED_GNT && instr_req_i && instr_gnt_o) begin
            req_addr_r <= {instr_addr_i, 2'b00};
            state <= TAG_LOOKUP;
          end else begin
            state <= IDLE;
          end
        end
        FLUSH: begin
          flush_pending_r <= 1'b0;
          state <= IDLE;
        end
        default: state <= IDLE;
      endcase
    end
  end

endmodule
