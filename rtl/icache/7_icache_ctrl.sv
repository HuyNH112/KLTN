module icache_ctrl (
  input  logic        clk_i,
  input  logic        rst_ni,
  
  // CPU request (from CV32E40P IF stage)
  input  logic        cpu_req_valid,
  input  logic [31:0] cpu_req_addr,
  output logic        cpu_req_ready,  // ≤1 cycle latency
  
  // CPU response
  output logic        cpu_rsp_valid,  // 2 cycles on hit
  output logic [31:0] cpu_rsp_data,
  input  logic        cpu_rsp_ready,
  
  // Cache hit/miss signals
  input  logic        cache_hit,
  input  logic [511:0] cache_line_data,
  input  logic [5:0]  cache_line_offset,
  
  // L2 miss interface
  output logic        l2_req_valid,
  output logic [31:0] l2_req_addr,     // [31:6] line-aligned
  input  logic        l2_req_ready,
  input  logic        l2_rsp_valid,
  input  logic [63:0] l2_rsp_data,     // 8 bytes per cycle
  output logic        l2_rsp_ready
);

  // FSM states
  typedef enum logic [2:0] {
    IDLE,
    TAG_LOOKUP,        // Cycle 1: TAG match
    DATA_MUX,          // Cycle 2: Data multiplexing (HIT path)
    L2_REFILL,         // Multi-cycle: L2 refill (MISS path)
    L2_DONE            // Last refill beat received
  } state_t;
  
  state_t state, next_state;
  logic [31:0] req_addr_r;
  logic [8:0] refill_counter;  // Count 8 beats of 64-bit data
  
  // FSM: simplified
  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) state <= IDLE;
    else        state <= next_state;
  end
  
  always_comb begin
    next_state = state;
    
    case (state)
      IDLE: begin
        cpu_req_ready = 1'b1;
        if (cpu_req_valid) begin
          next_state = TAG_LOOKUP;
          req_addr_r = cpu_req_addr;
        end
      end
      
      TAG_LOOKUP: begin
        // Parallel tag compare this cycle
        cpu_req_ready = 1'b0;
        if (cache_hit) begin
          next_state = DATA_MUX;  // Hit: mux data next cycle
        end else begin
          next_state = L2_REFILL; // Miss: request L2
        end
      end
      
      DATA_MUX: begin
        // Response ready (cycle 2 from request)
        cpu_rsp_valid = 1'b1;
        if (cpu_rsp_ready)
          next_state = IDLE;
      end
      
      L2_REFILL: begin
        l2_req_valid = 1'b1;
        if (l2_req_ready) begin
          // Counting refill beats
          if (refill_counter == 9'd7) begin
            next_state = L2_DONE;
          end
        end
      end
      
      L2_DONE: begin
        cpu_rsp_valid = 1'b1;
        if (cpu_rsp_ready)
          next_state = IDLE;
      end
    endcase
  end

endmodule