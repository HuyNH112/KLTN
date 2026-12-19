import domino_pkg::*;
module domino_mht_ram #(
    parameter int unsigned TAG_W = TAG_WIDTH
) (
    input  logic                   clk_i,
    input  logic                   rst_ni,

    input  logic                   read_en_i,
    input  logic [INDEX_WIDTH-1:0] read_idx_i,
    input  logic [TAG_W-1:0]       read_tag_i,
    output logic                   read_valid_o,
    output logic [ADDR_WIDTH-1:0]  read_data_o,

    input  logic                   write_en_i,
    input  logic [INDEX_WIDTH-1:0] write_idx_i,
    input  logic [TAG_W-1:0]       write_tag_i,
    input  logic [ADDR_WIDTH-1:0]  write_data_i
);
    // Valid array kept as compact 1-bit FF vector (resettable to 0 on rst_ni)
    logic [(1<<INDEX_WIDTH)-1:0] valid_array;

    // Packed Tag + Data stored in synchronous Simple Dual-Port M10K Block RAM (no async reset)
    (* ramstyle = "M10K, no_rw_check" *) logic [TAG_W+ADDR_WIDTH-1:0] entry_ram [0:(1<<INDEX_WIDTH)-1];
    logic [TAG_W+ADDR_WIDTH-1:0] ram_dout_q;

    logic                  rd_en_q;
    logic                  rd_bypass_q;
    logic                  rd_valid_bit_q;
    logic [TAG_W-1:0]      rd_tag_q;
    logic [TAG_W-1:0]      byp_tag_q;
    logic [ADDR_WIDTH-1:0] byp_data_q;

    // Synchronous write & read for M10K Block RAM (no async reset on RAM)
    always_ff @(posedge clk_i) begin
        if (write_en_i) begin
            entry_ram[write_idx_i] <= {write_tag_i, write_data_i};
        end
        if (read_en_i) begin
            ram_dout_q <= entry_ram[read_idx_i];
        end
    end

    // Resettable valid bits & pipeline control/bypass registers
    always_ff @(posedge clk_i or negedge rst_ni) begin
        if (!rst_ni) begin
            valid_array    <= '0;
            rd_en_q        <= 1'b0;
            rd_bypass_q    <= 1'b0;
            rd_valid_bit_q <= 1'b0;
            rd_tag_q       <= '0;
            byp_tag_q      <= '0;
            byp_data_q     <= '0;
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
                byp_data_q     <= write_data_i;
            end
        end
    end

    wire [TAG_W-1:0]      ram_tag  = ram_dout_q[TAG_W+ADDR_WIDTH-1:ADDR_WIDTH];
    wire [ADDR_WIDTH-1:0] ram_data = ram_dout_q[ADDR_WIDTH-1:0];

    assign read_valid_o = rd_en_q ? (rd_bypass_q ? (byp_tag_q == rd_tag_q)
                                                 : (rd_valid_bit_q && (ram_tag == rd_tag_q)))
                                  : 1'b0;
    assign read_data_o  = rd_bypass_q ? byp_data_q : ram_data;

endmodule
