// Copyright (c) 2014-2020 ETH Zurich, University of Bologna
// Adapted for CV32E40P + HPDCache integration

//! AXI Package (CV32E40P Simplified)
/// Minimal AXI4 definitions for CV32E40P data cache + memory interface
package axi_pkg;

  // === BASIC TYPEDEFS ===
  typedef logic [1:0] burst_t;      // Burst type
  typedef logic [1:0] resp_t;        // Response type
  typedef logic [3:0] cache_t;       // Cache policy
  typedef logic [2:0] prot_t;        // Protection type
  typedef logic [3:0] qos_t;         // Quality of Service
  typedef logic [3:0] region_t;      // Region type
  typedef logic [7:0] len_t;         // Burst length
  typedef logic [2:0] size_t;        // Burst size (bytes = 2^size)

  // === BURST TYPES ===
  localparam BURST_FIXED = 2'b00;    // Fixed address (rarely used)
  localparam BURST_INCR  = 2'b01;    // Incrementing address (RECOMMENDED for CV32E40P)
  localparam BURST_WRAP  = 2'b10;    // Wrapping burst (not needed)

  // === RESPONSE TYPES ===
  localparam RESP_OKAY   = 2'b00;    // Normal success
  localparam RESP_EXOKAY = 2'b01;    // Exclusive success (atomic, not used)
  localparam RESP_SLVERR = 2'b10;    // Slave error
  localparam RESP_DECERR = 2'b11;    // Decode error

  // === CACHE POLICY BITS ===
  localparam CACHE_BUFFERABLE = 4'b0001;  // Can buffer in interconnect
  localparam CACHE_MODIFIABLE = 4'b0010;  // Transaction can be modified
  localparam CACHE_RD_ALLOC   = 4'b0100;  // Read allocation
  localparam CACHE_WR_ALLOC   = 4'b1000;  // Write allocation

  // === UTILITY FUNCTIONS ===

  /// Number of bytes per transfer based on size field
  function automatic shortint unsigned num_bytes(size_t size);
    return 1 << size;  // 2^size
  endfunction

  /// Aligned address (rounded down to size boundary)
  function automatic logic [31:0] aligned_addr(logic [31:0] addr, size_t size);
    return (addr >> size) << size;
  endfunction

  /// Address of specific beat in burst
  function automatic logic [31:0]
  beat_addr(logic [31:0] addr, size_t size, len_t len, burst_t burst,
            shortint unsigned i_beat);
    if (i_beat == 0 || burst == BURST_FIXED) begin
      return addr;
    end else begin
      // For BURST_INCR: each beat increments by num_bytes
      return aligned_addr(addr, size) + (i_beat * num_bytes(size));
    end
  endfunction

  /// Lowest byte index in beat
  function automatic shortint unsigned
  beat_lower_byte(logic [31:0] addr, size_t size, len_t len, burst_t burst,
                  shortint unsigned strobe_width, shortint unsigned i_beat);
    logic [31:0] _addr = beat_addr(addr, size, len, burst, i_beat);
    return _addr - (_addr / strobe_width) * strobe_width;
  endfunction

  /// Highest byte index in beat
  function automatic shortint unsigned
  beat_upper_byte(logic [31:0] addr, size_t size, len_t len, burst_t burst,
                  shortint unsigned strobe_width, shortint unsigned i_beat);
    if (i_beat == 0) begin
      return aligned_addr(addr, size) + (num_bytes(size) - 1) -
             (addr / strobe_width) * strobe_width;
    end else begin
      return beat_lower_byte(addr, size, len, burst, strobe_width, i_beat) +
             num_bytes(size) - 1;
    end
  endfunction

  /// Response precedence: DECERR > SLVERR > OKAY > EXOKAY
  function automatic resp_t resp_precedence(resp_t resp_a, resp_t resp_b);
    if (resp_a == RESP_DECERR) return resp_a;          // DECERR highest priority
    if (resp_b == RESP_DECERR) return resp_b;
    if (resp_a == RESP_SLVERR) return resp_a;          // SLVERR second
    if (resp_b == RESP_SLVERR) return resp_b;
    if (resp_a == RESP_OKAY)   return resp_a;          // OKAY third
    return resp_b;                                      // EXOKAY lowest
  endfunction

  /// Is cache bufferable?
  function automatic logic bufferable(cache_t cache);
    return |(cache & CACHE_BUFFERABLE);
  endfunction

  /// Is cache modifiable?
  function automatic logic modifiable(cache_t cache);
    return |(cache & CACHE_MODIFIABLE);
  endfunction

  // === ATOMIC OPERATION (ATOP) TYPES ===
  typedef logic [5:0] atop_t;       // Atomic operation type
  
  localparam atop_t ATOP_NONE         = 6'b000000;  // No atomic operation
  localparam atop_t ATOP_ADD          = 6'b000001;  // Atomic add
  localparam atop_t ATOP_CLR          = 6'b000010;  // Atomic clear
  localparam atop_t ATOP_EXC          = 6'b000011;  // Exclusive access
  localparam atop_t ATOP_EXCC         = 6'b000100;  // Exclusive compare
  localparam atop_t ATOP_SWAP         = 6'b000110;  // Atomic swap
  localparam atop_t ATOP_SET          = 6'b000111;  // Atomic set
  localparam atop_t ATOP_SMIN         = 6'b001000;  // Signed minimum
  localparam atop_t ATOP_SMAX         = 6'b001001;  // Signed maximum
  localparam atop_t ATOP_UMIN         = 6'b001010;  // Unsigned minimum
  localparam atop_t ATOP_UMAX         = 6'b001011;  // Unsigned maximum
  localparam atop_t ATOP_AND          = 6'b001100;  // Atomic AND
  localparam atop_t ATOP_OR           = 6'b001101;  // Atomic OR
  localparam atop_t ATOP_XOR          = 6'b001110;  // Atomic XOR
  localparam atop_t ATOP_LITTLE_END   = 6'b010000;  // Little endian (for endian-swap atomics)
  localparam atop_t ATOP_EOR          = 6'b010001;  // End of atomic region marker
  localparam atop_t ATOP_ATOMICLOAD   = 6'b010010;  // Atomic load
  localparam atop_t ATOP_ATOMICSTORE  = 6'b010011;  // Atomic store
  localparam atop_t ATOP_ATOMICSWAP   = 6'b010100;  // Atomic swap variant

endpackage
