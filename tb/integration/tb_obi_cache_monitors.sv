// =============================================================================
// tb_obi_cache_monitors.sv
// Passive Protocol & Telemetry Monitors for CV32E40P OBI + ICache + HPDcache + L2 Arbiter
// Zero stimulus or backdoor interference; verifies protocol invariants cycle-by-cycle.
// =============================================================================

module tb_obi_cache_monitors #(
  parameter logic [31:0] MAILBOX_TEST_ID_ADDR = 32'h0000_F000,
  parameter logic [31:0] MAILBOX_SIG_ADDR     = 32'h0000_F004,
  parameter logic [31:0] MAILBOX_FAIL_ADDR    = 32'h0000_F008,
  parameter logic [31:0] MAILBOX_DONE_ADDR    = 32'h0000_F00C
) (
  input  logic        clk_i,
  input  logic        rst_ni,

  // CPU OBI Instruction Channel
  input  logic        instr_req_i,
  input  logic        instr_gnt_i,
  input  logic        instr_rvalid_i,
  input  logic [31:0] instr_addr_i,
  input  logic [31:0] instr_rdata_i,

  // CPU OBI Data Channel
  input  logic        data_req_i,
  input  logic        data_gnt_i,
  input  logic        data_rvalid_i,
  input  logic        data_we_i,
  input  logic [3:0]  data_be_i,
  input  logic [31:0] data_addr_i,
  input  logic [31:0] data_wdata_i,
  input  logic [31:0] data_rdata_i,

  // Internal Cache & Arbiter Observation Wires (Read-Only)
  input  logic        ic_hit_i,
  input  logic        ic_miss_i,
  input  logic        ic_mem_req_i,
  input  logic        dc_mem_req_read_valid_i,
  input  logic        axi_arvalid_i,
  input  logic        axi_arready_i,
  input  logic [31:0] axi_araddr_i,
  input  logic [4:0]  axi_arid_i,
  input  logic        dc_evt_read_req_i,
  input  logic        dc_evt_write_req_i,
  input  logic        dc_evt_read_miss_i,
  input  logic        dc_evt_write_miss_i,
  input  logic        core_sleep_i,

  // Captured Mailbox & Coverage Outputs
  output logic [31:0] mb_test_id_o,
  output logic [31:0] mb_sig_o,
  output logic [31:0] mb_fail_o,
  output logic [31:0] mb_done_o,
  output bit          done_seen_o,
  output int          cycle_cnt_o,
  output int          instr_req_cnt_o,
  output int          instr_rsp_cnt_o,
  output int          data_req_cnt_o,
  output int          data_rsp_cnt_o,
  output int          ic_hit_cnt_o,
  output int          ic_miss_cnt_o,
  output int          dc_read_evt_cnt_o,
  output int          dc_write_evt_cnt_o,
  output int          dc_read_miss_cnt_o,
  output int          dc_write_miss_cnt_o,
  output int          l2_arb_contention_cnt_o
);

  int unsigned instr_out_q;
  bit          instr_stall_q;
  logic [31:0] held_instr_addr_q;

  int unsigned data_out_q;
  bit          data_stall_q;
  logic [68:0] held_data_payload_q;

  bit          ar_stall_q;
  logic [31:0] held_ar_addr_q;
  logic [4:0]  held_ar_id_q;

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      instr_out_q             <= 0;
      instr_stall_q           <= 1'b0;
      held_instr_addr_q       <= '0;

      data_out_q              <= 0;
      data_stall_q            <= 1'b0;
      held_data_payload_q     <= '0;

      ar_stall_q              <= 1'b0;
      held_ar_addr_q          <= '0;
      held_ar_id_q            <= '0;

      mb_test_id_o            <= '0;
      mb_sig_o                <= '0;
      mb_fail_o               <= '0;
      mb_done_o               <= '0;
      done_seen_o             <= 1'b0;

      cycle_cnt_o             <= 0;
      instr_req_cnt_o         <= 0;
      instr_rsp_cnt_o         <= 0;
      data_req_cnt_o          <= 0;
      data_rsp_cnt_o          <= 0;
      ic_hit_cnt_o            <= 0;
      ic_miss_cnt_o           <= 0;
      dc_read_evt_cnt_o       <= 0;
      dc_write_evt_cnt_o      <= 0;
      dc_read_miss_cnt_o      <= 0;
      dc_write_miss_cnt_o     <= 0;
      l2_arb_contention_cnt_o <= 0;
    end else begin
      cycle_cnt_o <= cycle_cnt_o + 1;

      // 1. Unknown Control Check
      if ($isunknown({instr_req_i, instr_gnt_i, instr_rvalid_i,
                      data_req_i, data_gnt_i, data_rvalid_i,
                      axi_arvalid_i, axi_arready_i, core_sleep_i})) begin
        $fatal(1, "[MON] X/Z detected on control interface at t=%0t cycle=%0d", $time, cycle_cnt_o);
      end

      // 2. OBI Instruction Stability & Outstanding Conservation
      if (instr_stall_q && (!instr_req_i || (instr_addr_i !== held_instr_addr_q))) begin
        $fatal(1, "[MON] OBI Instruction address changed/dropped before gnt at t=%0t", $time);
      end
      instr_stall_q     <= instr_req_i && !instr_gnt_i;
      held_instr_addr_q <= instr_addr_i;

      if (instr_rvalid_i && (instr_out_q == 0)) begin
        $fatal(1, "[MON] Spurious instr_rvalid without pending request at t=%0t", $time);
      end
      if ((instr_out_q + ((instr_req_i && instr_gnt_i) ? 1 : 0) - (instr_rvalid_i ? 1 : 0)) > 2) begin
        $fatal(1, "[MON] ICache accepted >2 outstanding instr requests at t=%0t", $time);
      end
      instr_out_q <= instr_out_q + ((instr_req_i && instr_gnt_i) ? 1 : 0) - (instr_rvalid_i ? 1 : 0);
      if (instr_req_i && instr_gnt_i) begin
        instr_req_cnt_o <= instr_req_cnt_o + 1;
      end
      if (instr_rvalid_i) begin
        if ($isunknown(instr_rdata_i)) begin
          $fatal(1, "[MON] Unknown instr_rdata returned to CPU at t=%0t", $time);
        end
        instr_rsp_cnt_o <= instr_rsp_cnt_o + 1;
      end

      // 3. OBI Data Stability, DEPTH=2 Outstanding Conservation & Mailbox Capture
      if (data_stall_q && (!data_req_i || ({data_addr_i, data_we_i, data_be_i, data_wdata_i} !== held_data_payload_q))) begin
        $fatal(1, "[MON] OBI Data payload changed/dropped before gnt at t=%0t", $time);
      end
      data_stall_q        <= data_req_i && !data_gnt_i;
      held_data_payload_q <= {data_addr_i, data_we_i, data_be_i, data_wdata_i};

      if (data_rvalid_i && (data_out_q == 0)) begin
        $fatal(1, "[MON] Spurious data_rvalid without pending data txn at t=%0t", $time);
      end
      if ((data_out_q + ((data_req_i && data_gnt_i) ? 1 : 0) - (data_rvalid_i ? 1 : 0)) > 2) begin
        $fatal(1, "[MON] Adapter exceeded DEPTH=2 outstanding data txns at t=%0t", $time);
      end
      data_out_q <= data_out_q + ((data_req_i && data_gnt_i) ? 1 : 0) - (data_rvalid_i ? 1 : 0);

      if (data_req_i && data_gnt_i) begin
        data_req_cnt_o <= data_req_cnt_o + 1;

        if (data_we_i && (data_be_i == 4'hF)) begin
          if (data_addr_i == MAILBOX_TEST_ID_ADDR) begin
            mb_test_id_o <= data_wdata_i;
            $display("[MON] t=%0t Entering Phase INT-%03d", $time, data_wdata_i);
          end else if (data_addr_i == MAILBOX_SIG_ADDR) begin
            mb_sig_o <= data_wdata_i;
            $display("[MON] t=%0t Mailbox SIGNATURE = 0x%08h", $time, data_wdata_i);
          end else if (data_addr_i == MAILBOX_FAIL_ADDR) begin
            mb_fail_o <= data_wdata_i;
            if (data_wdata_i != 32'h0) begin
              $fatal(1, "[MON] Firmware reported FAIL_CODE = 0x%08h (Phase INT-%03d) at t=%0t",
                     data_wdata_i, mb_test_id_o, $time);
            end
          end else if (data_addr_i == MAILBOX_DONE_ADDR) begin
            mb_done_o   <= data_wdata_i;
            done_seen_o <= 1'b1;
            $display("[MON] t=%0t Mailbox DONE = 0x%08h", $time, data_wdata_i);
            if (data_wdata_i != 32'hACED_0001) begin
              $fatal(1, "[MON] Unexpected DONE/Trap code = 0x%08h at t=%0t", data_wdata_i, $time);
            end
          end
        end
      end

      if (data_rvalid_i) begin
        data_rsp_cnt_o <= data_rsp_cnt_o + 1;
      end

      // 4. L2 Arbiter Lock & Contention Telemetry
      if (ar_stall_q && (!axi_arvalid_i || (axi_araddr_i !== held_ar_addr_q) || (axi_arid_i !== held_ar_id_q))) begin
        $fatal(1, "[MON] L2 AXI AR arbiter switched/dropped master while ARVALID && !ARREADY at t=%0t", $time);
      end
      ar_stall_q     <= axi_arvalid_i && !axi_arready_i;
      held_ar_addr_q <= axi_araddr_i;
      held_ar_id_q   <= axi_arid_i;

      if (ic_mem_req_i && dc_mem_req_read_valid_i) begin
        l2_arb_contention_cnt_o <= l2_arb_contention_cnt_o + 1;
      end

      // 5. Cache Event Counters
      if (ic_hit_i)            ic_hit_cnt_o        <= ic_hit_cnt_o + 1;
      if (ic_miss_i)           ic_miss_cnt_o       <= ic_miss_cnt_o + 1;
      if (dc_evt_read_req_i)   dc_read_evt_cnt_o   <= dc_read_evt_cnt_o + 1;
      if (dc_evt_write_req_i)  dc_write_evt_cnt_o  <= dc_write_evt_cnt_o + 1;
      if (dc_evt_read_miss_i)  dc_read_miss_cnt_o  <= dc_read_miss_cnt_o + 1;
      if (dc_evt_write_miss_i) dc_write_miss_cnt_o <= dc_write_miss_cnt_o + 1;
    end
  end

endmodule
