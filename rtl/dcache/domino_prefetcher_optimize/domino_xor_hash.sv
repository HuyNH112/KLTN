// =============================================================================
// domino_xor_hash.sv (Area-Optimized)
// Folds cacheline address bits [29:6] into 8-bit MHT index (ignores zero [5:0]).
// =============================================================================
import domino_pkg::*;
module domino_xor_hash (
    input  logic [ADDR_WIDTH-1:0]  addr_in1_i,
    input  logic [ADDR_WIDTH-1:0]  addr_in2_i,
    output logic [INDEX_WIDTH-1:0] hash_idx_o
);
    logic [ADDR_WIDTH-1:0] folded_addr;
    assign folded_addr = addr_in1_i ^ addr_in2_i;

    // Fold active cacheline bits [29:6] into INDEX_WIDTH (8) bits
    assign hash_idx_o = folded_addr[13:6] ^
                        folded_addr[21:14] ^
                        folded_addr[29:22];
endmodule
