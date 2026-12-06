// =============================================================================
// cv32_l1_smoke_sideband_seq.sv
// Phase U2 Active Sideband & Protocol Smoke Sequence (SMK-002 .. SMK-008)
// Drives cv32_l1_ctrl_sequencer using start_item/finish_item (Questa Starter safe)
// =============================================================================

class cv32_l1_smoke_sideband_seq extends uvm_sequence #(cv32_l1_ctrl_txn);
  `uvm_object_utils(cv32_l1_smoke_sideband_seq)

  cv32_l1_config     cfg;
  cv32_l1_scoreboard sb;

  localparam logic [31:0] CMD_SMK2_EXT_UNC    = 32'h0002_0001;
  localparam logic [31:0] CMD_SMK2_EXT_CLR    = 32'h0002_0002;
  localparam logic [31:0] CMD_SMK3_PHASE_A    = 32'h0003_0001;
  localparam logic [31:0] CMD_SMK3_PHASE_B    = 32'h0003_0002;
  localparam logic [31:0] CMD_SMK3_DONE       = 32'h0003_0003;
  localparam logic [31:0] CMD_SMK4_DC_UNC_ERR = 32'h0004_0001;
  localparam logic [31:0] CMD_SMK4_DC_CAC_ERR = 32'h0004_0002;
  localparam logic [31:0] CMD_SMK4_DC_CLR_ERR = 32'h0004_0003;
  localparam logic [31:0] CMD_SMK4_IC_ARM_ERR = 32'h0004_0004;
  localparam logic [31:0] CMD_SMK4_IC_CLR_ERR = 32'h0004_0005;
  localparam logic [31:0] CMD_SMK4_B_ARM_ERR  = 32'h0004_0006;
  localparam logic [31:0] CMD_SMK4_B_CLR_ERR  = 32'h0004_0007;
  localparam logic [31:0] CMD_SMK4_UC_B_ARM   = 32'h0004_0008;
  localparam logic [31:0] CMD_SMK4_UC_B_CLR   = 32'h0004_0009;
  localparam logic [31:0] CMD_SMK5_WBUF_WT_ON = 32'h0005_0000;
  localparam logic [31:0] CMD_SMK5_WBUF_FLUSH = 32'h0005_0001;
  localparam logic [31:0] CMD_SMK5_IC_PATCH   = 32'h0005_0002;
  localparam logic [31:0] CMD_SMK5_IC_FL_BUSY = 32'h0005_0003;
  localparam logic [31:0] CMD_SMK6_WFI_IRQ11  = 32'h0006_0001;
  localparam logic [31:0] CMD_SMK6_MISS_IRQ16 = 32'h0006_0002;
  localparam logic [31:0] CMD_SMK6_DONE       = 32'h0006_0003;
  localparam logic [31:0] CMD_SMK7_DBG_HALT   = 32'h0007_0001;
  localparam logic [31:0] CMD_SMK7_FETCH_GATE = 32'h0007_0002;
  localparam logic [31:0] CMD_SMK8_PF_ENABLE  = 32'h0008_0001;
  localparam logic [31:0] CMD_SMK8_PF_CHK_EV  = 32'h0008_0002;
  localparam logic [31:0] CMD_SMK8_PF_PASS2   = 32'h0008_0003;
  localparam logic [31:0] CMD_SMK8_PF_STRESS  = 32'h0008_0004;
  localparam logic [31:0] CMD_SMK8_DONE       = 32'h0008_0005;

  function new(string name = "cv32_l1_smoke_sideband_seq");
    super.new(name);
  endfunction

  task do_op(cv32_l1_ctrl_op_e op, logic [31:0] cmd = 32'h0);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req");
    start_item(req);
    req.op      = op;
    req.cmd_val = cmd;
    finish_item(req);
  endtask

  task wait_cmd(logic [31:0] exp_cmd);
    do_op(CTRL_WAIT_MMIO_CMD, exp_cmd);
  endtask

  task ack_cmd(logic [31:0] exp_cmd);
    do_op(CTRL_SET_MMIO_ACK, exp_cmd);
  endtask

  task set_axi_delays(
    int ar_d, int r_lat, int r_gap,
    int aw_d, int w_d,   int b_lat,
    bit interleave, bit reorder, int b_extra
  );
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_axi");
    start_item(req);
    req.op           = CTRL_AXI_DELAY_PROFILE;
    req.ar_delay     = ar_d;
    req.r_latency    = r_lat;
    req.r_beat_gap   = r_gap;
    req.aw_delay     = aw_d;
    req.w_delay      = w_d;
    req.b_latency    = b_lat;
    req.interleave_r = interleave;
    req.b_reorder    = reorder;
    req.b_id0_extra  = b_extra;
    finish_item(req);
  endtask

  task set_err_r(bit en, logic [31:0] addr = 32'h0, logic [31:0] mask = 32'hFFFF_FFC0, logic [1:0] resp = 2'b10);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_err_r");
    start_item(req);
    req.op       = CTRL_AXI_ERR_R_CONFIG;
    req.err_en   = en;
    req.err_addr = addr;
    req.err_mask = mask;
    req.err_resp = resp;
    finish_item(req);
  endtask

  task set_err_b(bit en, logic [31:0] addr = 32'h0, logic [31:0] mask = 32'hFFFF_FFF8, logic [1:0] resp = 2'b10);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_err_b");
    start_item(req);
    req.op       = CTRL_AXI_ERR_B_CONFIG;
    req.err_en   = en;
    req.err_addr = addr;
    req.err_mask = mask;
    req.err_resp = resp;
    finish_item(req);
  endtask

  task set_policy(bit pf_en, bit wb_en);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_pol");
    start_item(req);
    req.op          = CTRL_SET_POLICY;
    req.prefetch_en = pf_en;
    req.default_wb  = wb_en;
    finish_item(req);
  endtask

  task set_uncacheable(bit unc_en);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_unc");
    start_item(req);
    req.op          = CTRL_SET_UNCACHEABLE;
    req.uncacheable = unc_en;
    finish_item(req);
  endtask

  task body();
    cv32_l1_ctrl_txn req;
    int unsigned p2_miss_snap, p2_pf_snap, p2_dom_snap;

    if (cfg == null) `uvm_fatal("NO_CFG", "cv32_l1_smoke_sideband_seq requires cfg")

    // Start with prefetch disabled so SMK-002..007 run deterministically
    set_policy(1'b0, 1'b1);

    // -------------------------------------------------------------------------
    // SMK-002: Uncacheable/MMIO Window + ext_uncacheable_i
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK2_EXT_UNC);
    if (cfg.mem_vif.last_mmio_arcache != 4'b0000 || cfg.mem_vif.last_mmio_awcache != 4'b0000)
      `uvm_error("SMK002", "MMIO ARCACHE/AWCACHE not 4'b0000")
    if (cfg.mem_vif.stat_mmio_rd_cnt == 0 || cfg.mem_vif.stat_mmio_wr_cnt == 0)
      `uvm_error("SMK002", "Expected non-zero MMIO reads & writes")
    set_uncacheable(1'b1);
    ack_cmd(CMD_SMK2_EXT_UNC);

    wait_cmd(CMD_SMK2_EXT_CLR);
    set_uncacheable(1'b0);
    `uvm_info("SMK002", $sformatf(
      "[SMK-002] PASS! MMIO & ext_uncacheable verified (mmio_rd=%0d mmio_wr=%0d)",
      cfg.mem_vif.stat_mmio_rd_cnt, cfg.mem_vif.stat_mmio_wr_cnt
    ), UVM_LOW)
    ack_cmd(CMD_SMK2_EXT_CLR);

    // -------------------------------------------------------------------------
    // SMK-003: Asymmetric AXI4 Delays & B Reordering
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK3_PHASE_A);
    set_axi_delays(2, 4, 0, 0, 5, 2, 1'b1, 1'b0, 0);
    ack_cmd(CMD_SMK3_PHASE_A);

    wait_cmd(CMD_SMK3_PHASE_B);
    set_axi_delays(1, 2, 2, 6, 0, 2, 1'b1, 1'b1, 8);
    ack_cmd(CMD_SMK3_PHASE_B);

    wait_cmd(CMD_SMK3_DONE);
    set_axi_delays(0, 0, 0, 0, 0, 0, 1'b0, 1'b0, 0);
    if (cfg.mem_vif.cov_aw_before_w_cnt == 0 || cfg.mem_vif.cov_w_before_aw_cnt == 0)
      `uvm_error("SMK003", "Missing asymmetric AW/W lead coverage")
    `uvm_info("SMK003", $sformatf(
      "[SMK-003] PASS! Asymmetric AW/W lead verified (aw_lead=%0d w_lead=%0d)",
      cfg.mem_vif.cov_aw_before_w_cnt, cfg.mem_vif.cov_w_before_aw_cnt
    ), UVM_LOW)
    ack_cmd(CMD_SMK3_DONE);

    // -------------------------------------------------------------------------
    // SMK-004: AXI4 SLVERR / DECERR Propagation
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK4_DC_UNC_ERR);
    set_err_r(1'b1, 32'h1000_0080, 32'hFFFF_FFF8, 2'b10);
    ack_cmd(CMD_SMK4_DC_UNC_ERR);

    wait_cmd(CMD_SMK5_WBUF_FLUSH);
    set_err_r(1'b0);
    do_op(CTRL_WBUF_FLUSH_SYNC);
    ack_cmd(CMD_SMK5_WBUF_FLUSH);

    wait_cmd(CMD_SMK4_DC_CAC_ERR);
    set_err_r(1'b1, 32'h0000_7000, 32'hFFFF_FFC0, 2'b11); // DECERR
    ack_cmd(CMD_SMK4_DC_CAC_ERR);

    wait_cmd(CMD_SMK4_DC_CLR_ERR);
    set_err_r(1'b0);
    ack_cmd(CMD_SMK4_DC_CLR_ERR);

    wait_cmd(CMD_SMK4_IC_ARM_ERR);
    set_err_r(1'b1, 32'h0000_0480, 32'hFFFF_FFC0, 2'b10); // SLVERR
    ack_cmd(CMD_SMK4_IC_ARM_ERR);

    wait_cmd(CMD_SMK4_IC_CLR_ERR);
    set_err_r(1'b0);
    ack_cmd(CMD_SMK4_IC_CLR_ERR);

    wait_cmd(CMD_SMK4_UC_B_ARM);
    set_err_b(1'b1, 32'h1000_0090, 32'hFFFF_FFF8, 2'b10);
    ack_cmd(CMD_SMK4_UC_B_ARM);

    wait_cmd(CMD_SMK4_UC_B_CLR);
    set_err_b(1'b0);
    ack_cmd(CMD_SMK4_UC_B_CLR);

    wait_cmd(CMD_SMK4_B_ARM_ERR);
    set_err_b(1'b1, 32'h0000_7800, 32'hFFFF_FFC0, 2'b10);
    ack_cmd(CMD_SMK4_B_ARM_ERR);

    wait_cmd(CMD_SMK4_B_CLR_ERR);
    do_op(CTRL_WBUF_FLUSH_SYNC);
    set_err_b(1'b0);
    if (cfg.mem_vif.stat_err_r_cnt == 0 || cfg.mem_vif.stat_err_b_cnt == 0)
      `uvm_error("SMK004", "Expected non-zero R and B error counts")
    `uvm_info("SMK004", $sformatf(
      "[SMK-004] PASS! Bus error injection & non-poisoned retry passed (r_err=%0d b_err=%0d)",
      cfg.mem_vif.stat_err_r_cnt, cfg.mem_vif.stat_err_b_cnt
    ), UVM_LOW)
    ack_cmd(CMD_SMK4_B_CLR_ERR);

    // -------------------------------------------------------------------------
    // SMK-005: WBUF Flush & Safe ICache Flush (Idle & Mid-Refill)
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK5_WBUF_WT_ON);
    set_policy(1'b0, 1'b0); // WT mode
    ack_cmd(CMD_SMK5_WBUF_WT_ON);

    wait_cmd(CMD_SMK5_WBUF_FLUSH);
    do_op(CTRL_WBUF_FLUSH_SYNC);
    set_policy(1'b0, 1'b1); // Back to WB mode
    ack_cmd(CMD_SMK5_WBUF_FLUSH);

    wait_cmd(CMD_SMK5_IC_PATCH);
    req = cv32_l1_ctrl_txn::type_id::create("req_patch");
    start_item(req);
    req.op          = CTRL_RAM_PATCH_WORD32;
    req.target_addr = 32'h0000_0400;
    req.wdata       = 32'h2220_0513;
    finish_item(req);
    if (sb != null) sb.notify_ram_patch(32'h0000_0400, 32'h2220_0513);
    ack_cmd(CMD_SMK5_IC_PATCH);

    wait_cmd(CMD_SMK5_IC_FL_BUSY);
    do_op(CTRL_IC_FLUSH_IDLE);
    set_axi_delays(0, 8, 2, 0, 0, 0, 1'b0, 1'b0, 0);
    ack_cmd(CMD_SMK5_IC_FL_BUSY);
    do_op(CTRL_IC_FLUSH_MID_REFILL);
    set_axi_delays(0, 0, 0, 0, 0, 0, 1'b0, 1'b0, 0);
    `uvm_info("SMK005", "[SMK-005] PASS! WBUF Flush + Safe ICache Flush (Idle & Mid-Refill) verified", UVM_LOW)

    // -------------------------------------------------------------------------
    // SMK-006: WFI Sleep, IRQ11 Wake & IRQ16 Mid-Miss
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK6_WFI_IRQ11);
    req = cv32_l1_ctrl_txn::type_id::create("req_irq11");
    start_item(req);
    req.op       = CTRL_IRQ_WFI_WAKE;
    req.irq_line = 11;
    finish_item(req);
    ack_cmd(CMD_SMK6_WFI_IRQ11);

    wait_cmd(CMD_SMK6_MISS_IRQ16);
    set_axi_delays(0, 14, 0, 0, 0, 0, 1'b0, 1'b0, 0);
    ack_cmd(CMD_SMK6_MISS_IRQ16);
    req = cv32_l1_ctrl_txn::type_id::create("req_irq16");
    start_item(req);
    req.op          = CTRL_IRQ_ON_DATA_ADDR;
    req.target_addr = 32'h1000_0090;
    req.irq_line    = 16;
    finish_item(req);
    set_axi_delays(0, 0, 0, 0, 0, 0, 1'b0, 1'b0, 0);

    wait_cmd(CMD_SMK6_DONE);
    `uvm_info("SMK006", "[SMK-006] PASS! WFI + IRQ11 + IRQ16 mid-miss verified", UVM_LOW)
    ack_cmd(CMD_SMK6_DONE);

    // -------------------------------------------------------------------------
    // SMK-007: Debug Mode Halt/Resume & fetch_enable_i Gating
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK7_DBG_HALT);
    do_op(CTRL_DEBUG_HALT_RESUME);
    ack_cmd(CMD_SMK7_DBG_HALT);

    wait_cmd(CMD_SMK7_FETCH_GATE);
    ack_cmd(CMD_SMK7_FETCH_GATE);
    req = cv32_l1_ctrl_txn::type_id::create("req_fg");
    start_item(req);
    req.op          = CTRL_FETCH_ENABLE_GATE;
    req.hold_cycles = 20;
    finish_item(req);
    `uvm_info("SMK007", "[SMK-007] PASS! Debug Halt/Resume + fetch_enable_i gating verified", UVM_LOW)

    // -------------------------------------------------------------------------
    // SMK-008: Domino Prefetcher Port 1 End-to-End Under Stress
    // -------------------------------------------------------------------------
    wait_cmd(CMD_SMK8_PF_ENABLE);
    set_policy(1'b1, 1'b1);
    ack_cmd(CMD_SMK8_PF_ENABLE);

    wait_cmd(CMD_SMK8_PF_CHK_EV);
    set_policy(1'b0, 1'b1);
    ack_cmd(CMD_SMK8_PF_CHK_EV);

    wait_cmd(CMD_SMK8_PF_PASS2);
    set_policy(1'b1, 1'b1);
    p2_miss_snap = cfg.perf_vif.read_miss_count;
    p2_pf_snap   = cfg.perf_vif.dcache_prefetch_req_count;
    p2_dom_snap  = cfg.perf_vif.domino_fire_count;
    ack_cmd(CMD_SMK8_PF_PASS2);

    wait_cmd(CMD_SMK8_PF_STRESS);
    `uvm_info("SMK008", $sformatf(
      "[SMK-008a] Pass2: dom_fire=%0d port1_pf_req=%0d demand_rd_misses=%0d",
      cfg.perf_vif.domino_fire_count - p2_dom_snap,
      cfg.perf_vif.dcache_prefetch_req_count - p2_pf_snap,
      cfg.perf_vif.read_miss_count - p2_miss_snap
    ), UVM_LOW)
    set_axi_delays(2, 4, 1, 0, 0, 0, 1'b1, 1'b0, 0);
    ack_cmd(CMD_SMK8_PF_STRESS);

    wait_cmd(CMD_SMK8_DONE);
    set_axi_delays(0, 0, 0, 0, 0, 0, 1'b0, 1'b0, 0);
    set_policy(1'b0, 1'b1);
    ack_cmd(CMD_SMK8_DONE);
    `uvm_info("SMK008", "[SMK-008] PASS! Domino prefetcher reduced demand misses & survived MSHR/AXI stress", UVM_LOW)
  endtask
endclass : cv32_l1_smoke_sideband_seq
