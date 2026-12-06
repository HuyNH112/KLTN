// =============================================================================
// cv32_l1_ctrl_txn.sv
// Active Sideband Control & AXI4 Stress/Error Injection Transaction
// Zero rand/randomize() usage for QuestaSim 2023.3 Starter Edition compatibility
// =============================================================================

typedef enum int {
  CTRL_NOP                  = 0,
  CTRL_WAIT_MMIO_CMD        = 1,
  CTRL_SET_MMIO_ACK         = 2,
  CTRL_SET_UNCACHEABLE      = 3,
  CTRL_SET_POLICY           = 4,
  CTRL_WBUF_FLUSH_SYNC      = 5,
  CTRL_IC_FLUSH_IDLE        = 6,
  CTRL_IC_FLUSH_MID_REFILL  = 7,
  CTRL_RAM_PATCH_WORD32     = 8,
  CTRL_IRQ_WFI_WAKE         = 9,
  CTRL_IRQ_ON_DATA_ADDR     = 10,
  CTRL_DEBUG_HALT_RESUME    = 11,
  CTRL_FETCH_ENABLE_GATE    = 12,
  CTRL_AXI_DELAY_PROFILE    = 13,
  CTRL_AXI_ERR_R_CONFIG     = 14,
  CTRL_AXI_ERR_B_CONFIG     = 15,
  CTRL_MID_FLIGHT_RESET     = 16
} cv32_l1_ctrl_op_e;

class cv32_l1_ctrl_txn extends uvm_sequence_item;
  `uvm_object_utils(cv32_l1_ctrl_txn)

  cv32_l1_ctrl_op_e op            = CTRL_NOP;
  logic [31:0]      cmd_val       = 32'h0;
  logic [31:0]      target_addr   = 32'h0;
  logic [31:0]      wdata         = 32'h0;
  int unsigned      hold_cycles   = 10;
  int unsigned      irq_line      = 11;

  // Cache / Prefetch / Uncacheable Policy Knobs
  bit               prefetch_en   = 1'b1;
  bit               default_wb    = 1'b1;
  bit               uncacheable   = 1'b0;

  // AXI4 Slave Delay / Interleave / Reorder Knobs
  int               ar_delay      = 0;
  int               r_latency     = 0;
  int               r_beat_gap    = 0;
  int               aw_delay      = 0;
  int               w_delay       = 0;
  int               b_latency     = 0;
  bit               interleave_r  = 1'b0;
  bit               b_reorder     = 1'b0;
  int               b_id0_extra   = 0;

  // AXI4 Slave Fault-Injection Knobs (SLVERR = 2'b10, DECERR = 2'b11)
  bit               err_en        = 1'b0;
  logic [31:0]      err_addr      = 32'h0;
  logic [31:0]      err_mask      = 32'hFFFF_FFC0;
  logic [1:0]       err_resp      = 2'b10;

  function new(string name = "cv32_l1_ctrl_txn");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf(
      "op=%s cmd=0x%08x addr=0x%08x wdata=0x%08x pf=%0b wb=%0b unc=%0b ar=%0d r=%0d aw=%0d w=%0d b=%0d err=%0b",
      op.name(), cmd_val, target_addr, wdata, prefetch_en, default_wb, uncacheable,
      ar_delay, r_latency, aw_delay, w_delay, b_latency, err_en
    );
  endfunction
endclass : cv32_l1_ctrl_txn
