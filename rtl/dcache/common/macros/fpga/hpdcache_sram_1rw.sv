/*
 *  FPGA-Synthesizable 1RW SRAM Macro (Block RAM inference, no async array reset)
 *  Drop-in replacement for macros/behav/hpdcache_sram_1rw.sv
 *  Safe with HPDcache directory init FSM (hpdcache_memctrl initializes all sets on reset).
 */
module hpdcache_sram_1rw
#(
    parameter int unsigned ADDR_SIZE = 0,
    parameter int unsigned DATA_SIZE = 0,
    parameter int unsigned DEPTH = 2**ADDR_SIZE,
    parameter int unsigned NDATA = 1
)
(
    input  logic                            clk_i,
    input  logic                            rst_ni,
    input  logic                            cs,
    input  logic                            we,
    input  logic [ADDR_SIZE-1:0]            addr,
    input  logic [NDATA-1:0][DATA_SIZE-1:0] wdata,
    output logic [NDATA-1:0][DATA_SIZE-1:0] rdata
);

    typedef logic [NDATA-1:0][DATA_SIZE-1:0] mem_t [DEPTH];
    (* ramstyle = "no_rw_check" *) mem_t mem;
    logic [NDATA-1:0][DATA_SIZE-1:0] rdata_q;

    assign rdata = rdata_q;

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
                mem[addr] <= wdata;
            end else begin
                rdata_q <= mem[addr];
            end
        end
    end : mem_update_ff

endmodule
