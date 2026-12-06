// =============================================================================
// cv32_l1_sys_if.sv
// System Control, Reset, Boot, Interrupt, Debug, Flush & Cache Mode Interface
// Includes MMIO Command/Ack Handshake & L2 RAM Probe/Patch hooks for Phase U2+
// =============================================================================

interface cv32_l1_sys_if;
  timeunit 1ns;
  timeprecision 1ps;

  // Core Clock, Reset & Boot Control
  logic        clk;
  logic        rst_n;
  logic        fetch_enable;
  logic [31:0] boot_addr;

  // Test Completion & Mailbox Status
  logic        done;
  logic        pass;
  logic        timeout_seen;
  logic        critical_xz_seen;
  logic [31:0] mb_test_id;
  logic [31:0] mb_signature;
  logic [31:0] mb_fail_code;
  logic [31:0] mb_done_flag;

  // MMIO Smoke Command/Ack & L2 RAM Patch/Probe Interface (Phase U2+)
  logic [31:0] mmio_cmd_word;
  logic [31:0] mmio_fail_word;
  logic [31:0] mmio_done_word;
  logic [31:0] mmio_wl_sig [1:4];
  logic        mmio_ack_write_en;
  logic [31:0] mmio_ack_write_val;
  logic        reload_hex_en;

  logic        ram_patch_en;
  logic [31:0] ram_patch_addr;
  logic [31:0] ram_patch_wdata;
  logic [31:0] ram_probe_addr;
  logic [31:0] ram_probe_rdata;

  // Internal ICache FSM State Tap (for deterministic idle/mid-refill flush tests)
  logic [2:0]  icache_fsm_state;

  // Cache Flush & Policy Sidebands
  logic        ic_flush_req;
  logic        ic_flush_ack;
  logic        dc_wbuf_flush;
  logic        dc_wbuf_empty;
  logic        cfg_prefetch_en;
  logic [31:0] cfg_prefetch_base;
  logic [31:0] cfg_prefetch_limit;
  logic        cfg_default_wb;
  logic        ext_uncacheable;

  // Error Propagation Sidebands
  logic        ic_instr_err;
  logic        dc_data_err;

  // Interrupt & Sleep Sidebands
  logic [31:0] mtvec_addr;
  logic [31:0] irq;
  logic        irq_ack;
  logic [4:0]  irq_id;
  logic        core_sleep;

  // Debug Interface Sidebands
  logic        debug_req;
  logic [31:0] dm_halt_addr;
  logic [31:0] dm_exception_addr;
  logic        debug_havereset;
  logic        debug_running;
  logic        debug_halted;

endinterface : cv32_l1_sys_if
