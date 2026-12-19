module hpdcache_sram_wbyteenable_1rw
#(
    parameter int unsigned ADDR_SIZE = 0,
    parameter int unsigned DATA_SIZE = 0,
    parameter int unsigned DEPTH = 2**ADDR_SIZE,
    parameter int unsigned NDATA = 1
)
(
    input  logic                              clk_i,
    input  logic                              rst_ni,
    input  logic                              cs,
    input  logic                              we,
    input  logic [ADDR_SIZE-1:0]              addr,
    input  logic [NDATA-1:0][DATA_SIZE-1:0]   wdata,
    input  logic [NDATA-1:0][DATA_SIZE/8-1:0] wbyteenable,
    output logic [NDATA-1:0][DATA_SIZE-1:0]   rdata
);

    localparam int unsigned NUM_BYTES = (NDATA * DATA_SIZE) / 8;

    logic [NUM_BYTES-1:0]      we_bytes;
    logic [NUM_BYTES*8-1:0]    wdata_flat;
    logic [NUM_BYTES*8-1:0]    rdata_flat;

    assign we_bytes   = wbyteenable;
    assign wdata_flat = wdata;
    assign rdata      = rdata_flat;

    logic _unused_rst;
    assign _unused_rst = 1'b0 && rst_ni;

    wire rd_en = cs & ~we;

    genvar b;
    generate
        for (b = 0; b < NUM_BYTES; b = b + 1) begin : gen_byte_ram
            (* ramstyle = "no_rw_check" *) logic [7:0] mem_b [0:DEPTH-1];
            logic [7:0] rdata_b;
            wire wr_en_b = cs & we & we_bytes[b];
            always_ff @(posedge clk_i) begin
                if (wr_en_b) begin
                    mem_b[addr] <= wdata_flat[b*8 +: 8];
                end
                if (rd_en) begin
                    rdata_b <= mem_b[addr];
                end
            end
            assign rdata_flat[b*8 +: 8] = rdata_b;
        end
    endgenerate

endmodule
