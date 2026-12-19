// =============================================================================
// de2_domino_bist_top.v
// Board-Runnable Hardware BIST Demo for Area-Optimized Domino Prefetcher
// Target: Terasic DE2 (Cyclone II EP2C35F672C6)
//
// Operation on DE2 Board:
// - LEDR[9] blinks ~1.5 Hz (proves 50 MHz clock alive)
// - Press KEY[0] (Reset) -> Press KEY[1] (Run BIST):
//   1. Trains temporal miss stream: 0x1000 -> 0x2000 -> 0x3000 -> 0x4000
//   2. Replays trigger: 0x1000 -> 0x2000
//   3. Verifies Domino predicts 0x3000 (Degree 0) AND 0x4000 (Degree 1 MHT-2!)
// - LEDR[0]=DONE, LEDR[1]=PASS, LEDR[2]=FAIL, LEDR[3]=DEG0_OK, LEDR[4]=DEG1_OK
// - HEX5..HEX0 shows last predicted address (SW[0]=0: Deg1=004000, SW[0]=1: Deg0=003000)
// =============================================================================
module de10_b1b_domino_opt_bist_top (
    input  wire       CLOCK_50,
    input  wire [3:0] KEY,
    input  wire [9:0] SW,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0,
    output wire [6:0] HEX1,
    output wire [6:0] HEX2,
    output wire [6:0] HEX3,
    output wire [6:0] HEX4,
    output wire [6:0] HEX5
);
    // Reset synchronizer (KEY[0] active-low)
    reg [1:0] rst_sync;
    always @(posedge CLOCK_50 or negedge KEY[0]) begin
        if (!KEY[0]) rst_sync <= 2'b00;
        else         rst_sync <= {rst_sync[0], 1'b1};
    end
    wire rst_n = rst_sync[1];

    // Heartbeat & Start button synchronizer (KEY[1] active-low)
    reg [24:0] hb_cnt;
    reg [1:0]  start_sync;
    reg        evt_miss;
    reg [31:0] miss_addr;
    reg [4:0]  step_q;
    reg        running_q, done_q, deg0_ok_q, deg1_ok_q;
    reg [23:0] pred0_q, pred1_q;

    wire [32:0] pref_req_o; // {valid, pref_addr[31:0]}
    wire        pf_valid = pref_req_o[32];
    wire [31:0] pf_addr  = pref_req_o[31:0];

    domino_prefetcher_top u_domino (
        .clk_i                 (CLOCK_50),
        .rst_ni                (rst_n),
        .evt_cache_read_miss_i (evt_miss),
        .miss_addr_i           (miss_addr),
        .pref_req_o            (pref_req_o)
    );

    always @(posedge CLOCK_50 or negedge rst_n) begin
        if (!rst_n) begin
            hb_cnt     <= 25'd0;
            start_sync <= 2'b11;
            evt_miss   <= 1'b0;
            miss_addr  <= 32'h0;
            step_q     <= 5'd0;
            running_q  <= 1'b0;
            done_q     <= 1'b0;
            deg0_ok_q  <= 1'b0;
            deg1_ok_q  <= 1'b0;
            pred0_q    <= 24'h0;
            pred1_q    <= 24'h0;
        end else begin
            hb_cnt     <= hb_cnt + 25'd1;
            start_sync <= {start_sync[0], KEY[1]};
            evt_miss   <= 1'b0;

            if (!running_q && !done_q && !start_sync[1]) begin
                running_q <= 1'b1;
                step_q    <= 5'd0;
            end else if (running_q) begin
                step_q <= step_q + 5'd1;
                case (step_q)
                    // Phase 1: Train sequence 0x1000 -> 0x2000 -> 0x3000 -> 0x4000
                    5'd1:  begin evt_miss <= 1'b1; miss_addr <= 32'h0000_1000; end
                    5'd3:  begin evt_miss <= 1'b1; miss_addr <= 32'h0000_2000; end
                    5'd5:  begin evt_miss <= 1'b1; miss_addr <= 32'h0000_3000; end
                    5'd7:  begin evt_miss <= 1'b1; miss_addr <= 32'h0000_4000; end
                    // Phase 2: Break sequence with dummy 0x8000, then replay 0x1000 -> 0x2000
                    5'd11: begin evt_miss <= 1'b1; miss_addr <= 32'h0000_8000; end
                    5'd14: begin evt_miss <= 1'b1; miss_addr <= 32'h0000_1000; end
                    5'd17: begin evt_miss <= 1'b1; miss_addr <= 32'h0000_2000; end
                    5'd28: begin running_q <= 1'b0; done_q <= 1'b1; end
                    default: ;
                endcase

                // Capture predictions during replay phase (step >= 18)
                if (step_q >= 5'd18 && pf_valid) begin
                    if (pf_addr == 32'h0000_3000) begin
                        deg0_ok_q <= 1'b1;
                        pred0_q   <= pf_addr[23:0];
                    end
                    if (pf_addr == 32'h0000_4000) begin
                        deg1_ok_q <= 1'b1;
                        pred1_q   <= pf_addr[23:0];
                    end
                end
            end
        end
    end

    wire pass_flag = done_q && deg0_ok_q && deg1_ok_q;
    wire fail_flag = done_q && !pass_flag;

    assign LEDR[0] = done_q;
    assign LEDR[1] = pass_flag;
    assign LEDR[2] = fail_flag;
    assign LEDR[3] = deg0_ok_q;
    assign LEDR[4] = deg1_ok_q;
    assign LEDR[5] = running_q;
    assign LEDR[6] = SW[0];
    assign LEDR[7] = 1'b0;
    assign LEDR[8] = |KEY[3:2] & |SW[9:1];
    assign LEDR[9] = hb_cnt[24];

    wire [23:0] hex_val = SW[0] ? pred0_q : pred1_q;

    function [6:0] h7(input [3:0] n);
        case (n)
            4'h0: h7 = 7'b1000000; 4'h1: h7 = 7'b1111001;
            4'h2: h7 = 7'b0100100; 4'h3: h7 = 7'b0110000;
            4'h4: h7 = 7'b0011001; 4'h5: h7 = 7'b0010010;
            4'h6: h7 = 7'b0000010; 4'h7: h7 = 7'b1111000;
            4'h8: h7 = 7'b0000000; 4'h9: h7 = 7'b0010000;
            4'hA: h7 = 7'b0001000; 4'hB: h7 = 7'b0000011;
            4'hC: h7 = 7'b1000110; 4'hD: h7 = 7'b0100001;
            4'hE: h7 = 7'b0000110; 4'hF: h7 = 7'b0001110;
        endcase
    endfunction

    assign HEX0 = h7(hex_val[3:0]);
    assign HEX1 = h7(hex_val[7:4]);
    assign HEX2 = h7(hex_val[11:8]);
    assign HEX3 = h7(hex_val[15:12]);
    assign HEX4 = h7(hex_val[19:16]);
    assign HEX5 = h7(hex_val[23:20]);
endmodule
