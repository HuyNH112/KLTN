// ============================================================
// l15_pkg.sv - L1.5 Cache Protocol Package
//
// Purpose: Define L1.5 cache protocol types for OpenPiton
//          hpdcache_to_l15.sv uses these to encode AMO operations
//          Mapped from HPDCache atomic types
//
// Date: 2 October 2026
// ============================================================

package l15_pkg;

  // ===== THREAD ID WIDTH =====
  localparam int L15_TID_WIDTH = 5;   // 5-bit thread ID
  localparam int THID_WIDTH = 5;      // Alias for compatibility
  localparam int THID_LIST_SIZE = 16; // Max thread IDs
  
  // ===== AMO (ATOMIC MEMORY OPERATION) ENUM =====
  // Mapped from HPDCache atomic types for OpenPiton L1.5 protocol
  // Each value corresponds to HPDCACHE_MEM_ATOMIC_* from hpdcache_pkg.sv
  typedef enum logic [3:0] {
    AMO_ADD   = 4'h0,  // HPDCACHE_MEM_ATOMIC_ADD (0b0000)
    AMO_AND   = 4'h1,  // HPDCACHE_MEM_ATOMIC_CLR (0b0001) → AND
    AMO_OR    = 4'h2,  // HPDCACHE_MEM_ATOMIC_SET (0b0010) → OR
    AMO_XOR   = 4'h3,  // HPDCACHE_MEM_ATOMIC_EOR (0b0011)
    AMO_MAX   = 4'h4,  // HPDCACHE_MEM_ATOMIC_SMAX (0b0100)
    AMO_MIN   = 4'h5,  // HPDCACHE_MEM_ATOMIC_SMIN (0b0101)
    AMO_MAXU  = 4'h6,  // HPDCACHE_MEM_ATOMIC_UMAX (0b0110)
    AMO_MINU  = 4'h7,  // HPDCACHE_MEM_ATOMIC_UMIN (0b0111)
    AMO_SWAP  = 4'h8,  // HPDCACHE_MEM_ATOMIC_SWAP (0b1000)
    AMO_LR    = 4'hC,  // HPDCACHE_MEM_ATOMIC_LDEX (0b1100) → Load Reserved
    AMO_SC    = 4'hD,  // HPDCACHE_MEM_ATOMIC_STEX (0b1101) → Store Conditional
    AMO_NONE  = 4'hF   // No atomic operation (default/unused)
  } l15_amo_e;
  // L1.5 request types
  typedef enum logic [4:0] {
    L15_LOAD_RQ   = 5'b00000,
    L15_IMISS_RQ  = 5'b10000,
    L15_STORE_RQ  = 5'b00001,
    L15_ATOMIC_RQ = 5'b00110
  } l15_reqtypes_t;

  // L1.5 return types
  typedef enum logic [3:0] {
    L15_EVICT_REQ              = 4'b0011,
    L15_ERR_RET                = 4'b1100,
    L15_CPX_RESTYPE_ATOMIC_RES = 4'b1110
  } l15_rtrntypes_t;
  
  // Free thread list type
  typedef logic [31:0] free_thid_list_t;

endpackage : l15_pkg
