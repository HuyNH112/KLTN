// =============================================================================
// domino_mht_ram.sv (Area-Optimized for FPGA Block RAM + Simulation)
// - 256 entries x 38 bits ({12-bit tag, 26-bit cacheline addr[31:6]})
// - Fits into 1x M10K (Cyclone V) or 2x M9K/M4K Block RAM natively
// - Compact 256-bit resettable valid_array (4x smaller than 1024-bit original)
// - Synchronous read with same-cycle write-bypass matching original timing
// =============================================================================
import domino_pkg::*;
module domino_mht_ram #(
    parameter int unsigned TAG_W = TAG_WIDTH
) (
    input  logic                   clk_i,
    input  logic                   rst_ni,

    // Read Port (Lookup with Tag verification)
    input  logic                   read_en_i,
    input  logic [INDEX_WIDTH-1:0] read_idx_i,
    input  logic [TAG_W-1:0]       read_tag_i,
    output logic                   read_valid_o,
    output logic [ADDR_WIDTH-1:0]  read_data_o,

    // Write Port (Record miss history with Tag)
    input  logic                   write_en_i,
    input  logic [INDEX_WIDTH-1:0] write_idx_i,
    input  logic [TAG_W-1:0]       write_tag_i,
    input  logic [ADDR_WIDTH-1:0]  write_data_i
);
    localparam int unsigned ENTRY_W = TAG_W + LINE_ADDR_WIDTH; // 12 + 26 = 38 bits

    // Compact 256-bit valid vector (resets to 0 in 1 cycle)
    logic [(1<<INDEX_WIDTH)-1:0] valid_array;

    // Synchronous Simple Dual-Port Block RAM (no async reset -> infers M10K/M9K/M4K)
    (* ramstyle = "no_rw_check" *) logic [ENTRY_W-1:0] entry_ram [0:(1<<INDEX_WIDTH)-1];
    logic [ENTRY_W-1:0] ram_dout_q;

    logic                       rd_en_q;
    logic                       rd_bypass_q;
    logic                       rd_valid_bit_q;
    logic [TAG_W-1:0]           rd_tag_q;
    logic [TAG_W-1:0]           byp_tag_q;
    logic [LINE_ADDR_WIDTH-1:0] byp_line_q;

    wire [LINE_ADDR_WIDTH-1:0] write_line = write_data_i[ADDR_WIDTH-1:LINE_OFFSET_BITS];

    // Synchronous Block RAM write & read
    always_ff @(posedge clk_i) begin
        if (write_en_i) begin
            entry_ram[write_idx_i] <= {write_tag_i, write_line};
        end
        if (read_en_i) begin
            ram_dout_q <= entry_ram[read_idx_i];
        end
    end

    // Resettable valid vector & 1-cycle lookup pipeline registers
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            valid_array    <= '0;
            rd_en_q        <= 1'b0;
            rd_bypass_q    <= 1'b0;
            rd_valid_bit_q <= 1'b0;
            rd_tag_q       <= '0;
            byp_tag_q      <= '0;
            byp_line_q     <= '0;
        end else begin
            if (write_en_i) begin
                valid_array[write_idx_i] <= 1'b1;
            end
            rd_en_q <= read_en_i;
            if (read_en_i) begin
                rd_bypass_q    <= write_en_i && (write_idx_i == read_idx_i);
                rd_valid_bit_q <= valid_array[read_idx_i];
                rd_tag_q       <= read_tag_i;
                byp_tag_q      <= write_tag_i;
                byp_line_q     <= write_line;
            end
        end
    end

    wire [TAG_W-1:0]           ram_tag  = ram_dout_q[ENTRY_W-1:LINE_ADDR_WIDTH];
    wire [LINE_ADDR_WIDTH-1:0] ram_line = ram_dout_q[LINE_ADDR_WIDTH-1:0];

    assign read_valid_o = rd_en_q ? (rd_bypass_q ? (byp_tag_q == rd_tag_q)
                                                 : (rd_valid_bit_q && (ram_tag == rd_tag_q)))
                                  : 1'b0;
    assign read_data_o  = { (rd_bypass_q ? byp_line_q : ram_line), {LINE_OFFSET_BITS{1'b0}} };

endmodule
