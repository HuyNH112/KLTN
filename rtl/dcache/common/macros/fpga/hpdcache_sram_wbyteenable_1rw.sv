/*
 *  FPGA-Synthesizable 1RW Byte-Enable SRAM Macro (Block RAM inference, no async array reset)
 *  Drop-in replacement for macros/behav/hpdcache_sram_wbyteenable_1rw.sv
 *  Follows Intel Quartus (M9K/M10K) & Xilinx Vivado single-port byte-enable BRAM idiom.
 */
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

    (* ramstyle = "no_rw_check" *) logic [NUM_BYTES-1:0][7:0] mem [DEPTH];
    logic [NUM_BYTES-1:0]      we_bytes;
    logic [NUM_BYTES-1:0][7:0] wdata_bytes;
    logic [NUM_BYTES-1:0][7:0] rdata_q;

    assign we_bytes    = wbyteenable;
    assign wdata_bytes = wdata;
    assign rdata       = rdata_q;

    logic _unused_rst;
    assign _unused_rst = 1'b0 && rst_ni;

`ifndef SYNTHESIS
    initial begin
        for (int i = 0; i < DEPTH; i++) begin
            mem[i] = '0;
        end
        rdata_q = '0;
    end
`endif

`ifdef SYNTHESIS
    always_ff @(posedge clk_i)
`else
    always @(posedge clk_i)
`endif
    begin : mem_update_ff
        if (cs == 1'b1) begin
            if (we == 1'b1) begin
                for (int b = 0; b < NUM_BYTES; b++) begin
                    if (we_bytes[b]) begin
                        mem[addr][b] <= wdata_bytes[b];
                    end
                end
            end else begin
                rdata_q <= mem[addr];
            end
        end
    end : mem_update_ff

endmodule
