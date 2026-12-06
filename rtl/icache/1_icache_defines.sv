`ifndef ICACHE_DEFINES_SV
`define ICACHE_DEFINES_SV

// ========== ARCHITECTURE PARAMETERS ==========
`define ICACHE_SIZE      8192    // 8 KB
`define ICACHE_WAYS      2       // 2-way associative
`define ICACHE_LINE_SIZE 64      // 64 bytes per line
`define ICACHE_SETS      64      // 8KB / 2ways / 64B = 64 sets

// ========== DERIVED PARAMETERS ==========
`define ICACHE_SET_WIDTH    6    // log2(64) = 6 bits
`define ICACHE_TAG_WIDTH    20   // 32 - 6 (index) - 6 (offset) = 20
`define ICACHE_OFFSET_WIDTH 6    // log2(64) = 6 bits

`define ICACHE_DATA_BITS    65536  // 64 sets × 2 ways × 512 bits
`define ICACHE_TAG_BITS     2560   // 64 sets × 2 ways × 20 bits
`define ICACHE_PLRU_BITS    64     // 64 sets × 1 bit

// ========== INTERFACE WIDTHS ==========
`define ICACHE_ADDR_WIDTH   32     // CPU fetch address
`define ICACHE_INSTR_WIDTH  32     // 32-bit instruction word
`define ICACHE_LINE_WIDTH   512    // 64-byte line = 512 bits
`define ICACHE_OBI_DATA_WIDTH 64   // OBI 64-bit (8 bytes/cycle)

// ========== TIMING CONSTANTS ==========
`define ICACHE_HIT_LATENCY  2      // 2 cycles
`define ICACHE_MISS_LATENCY 10     // 10-12 cycles

`endif