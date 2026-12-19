// =============================================================================
// domino_pkg.sv (Area-Optimized for FPGA)
// Optimizations vs original:
// - INDEX_WIDTH: 10 (1024 entries) -> 8 (256 entries): cuts valid_array FFs by 4x
//   and fits each MHT cleanly into 1x M10K/M9K Block RAM (256 x 38-bit).
// - TAG_WIDTH: 16 -> 12 (MHT-1: 12b tag, MHT-2: {6b tag_older, 6b tag_newer}).
// - LINE_ADDR_WIDTH: 26 bits (addr[31:6]), dropping redundant 6-bit zero offset.
// - Preserves full Multi-degree MHT-2 (MAX_EXTRA_DEGREE = 3 -> degree <= 4).
// =============================================================================
package domino_pkg;
    parameter int ADDR_WIDTH       = 32; // Matches CONF_HPDCACHE_PA_WIDTH
    parameter int LINE_OFFSET_BITS = 6;  // 64-byte cache line (bits [5:0] == 0)
    parameter int LINE_ADDR_WIDTH  = ADDR_WIDTH - LINE_OFFSET_BITS; // 26 bits
    parameter int INDEX_WIDTH      = 8;  // 256 entries per MHT (2^8)
    parameter int TAG_WIDTH        = 12; // 12-bit tag (MHT1: 12b, MHT2: {6b, 6b})
    parameter int MAX_EXTRA_DEGREE = 3;  // Up to +3 extra MHT-2 prefetches (degree <= 4)

    // Output prefetch request struct (identical interface to original)
    typedef struct packed {
        logic                  valid;
        logic [ADDR_WIDTH-1:0] pref_addr;
    } domino_pref_req_t;

    // 12-bit folded Tag for MHT-1 from cacheline address (ignores [5:0])
    function automatic logic [TAG_WIDTH-1:0] domino_tag_mht1(
        input logic [ADDR_WIDTH-1:0] addr
    );
        return addr[17:6] ^ addr[29:18] ^ {10'b0, addr[31:30]};
    endfunction

    // Dual 6-bit Tag {Tag_Pre2Miss[5:0], Tag_PreMiss[5:0]} for MHT-2
    function automatic logic [TAG_WIDTH-1:0] domino_tag_mht2(
        input logic [ADDR_WIDTH-1:0] addr_older,
        input logic [ADDR_WIDTH-1:0] addr_newer
    );
        logic [5:0] tag_older;
        logic [5:0] tag_newer;
        tag_older = addr_older[11:6] ^ addr_older[17:12] ^ addr_older[23:18] ^ addr_older[29:24];
        tag_newer = addr_newer[11:6] ^ addr_newer[17:12] ^ addr_newer[23:18] ^ addr_newer[29:24];
        return {tag_older, tag_newer};
    endfunction
endpackage
