// =============================================================================
// cv32_l1_axi_stress_seq.sv
// Phase U2 Active AXI4 Stress, R-Interleave & B-Reorder Sequence
// Uses $urandom_range(seed) + start_item/finish_item (Zero rand / vsim-1 safe)
// =============================================================================

class cv32_l1_axi_stress_seq extends uvm_sequence #(cv32_l1_ctrl_txn);
  `uvm_object_utils(cv32_l1_axi_stress_seq)

  cv32_l1_config cfg;
  int unsigned   seed = 1;

  function new(string name = "cv32_l1_axi_stress_seq");
    super.new(name);
  endfunction

  task send_delay_profile(
    int ar_d, int r_lat, int r_gap,
    int aw_d, int w_d,   int b_lat,
    bit interleave, bit reorder, int b_extra,
    int unsigned hold_cyc
  );
    cv32_l1_ctrl_txn req;
    req = cv32_l1_ctrl_txn::type_id::create("req");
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

    req = cv32_l1_ctrl_txn::type_id::create("req_wait");
    start_item(req);
    req.op          = CTRL_NOP;
    req.hold_cycles = hold_cyc;
    finish_item(req);
  endtask

  task body();
    int unsigned s;
    int ar_d, r_lat, r_gap, aw_d, w_d, b_lat;

    if (cfg == null) `uvm_fatal("NO_CFG", "cv32_l1_axi_stress_seq requires cfg")
    s = (cfg.seed != 0) ? cfg.seed : seed;
    void'($urandom(s));

    `uvm_info("AXI_STRESS_SEQ", $sformatf(
      "Starting dynamic AXI4 stress sequence (seed=%0d)", s
    ), UVM_LOW)

    // Profile 1: Baseline Stress (ar=3, r=4, gap=2, aw=2, w=3, b=4, interleave=1, reorder=1)
    send_delay_profile(3, 4, 2, 2, 3, 4, 1'b1, 1'b1, 6, 1200);

    // Profile 2..N: Pseudo-random dynamic delay modulation until program completes
    while (!cfg.sys_vif.done && !cfg.sys_vif.timeout_seen) begin
      ar_d  = $urandom_range(4, 0);
      r_lat = $urandom_range(6, 1);
      r_gap = $urandom_range(3, 0);
      aw_d  = $urandom_range(5, 0);
      w_d   = $urandom_range(5, 0);
      b_lat = $urandom_range(5, 1);
      send_delay_profile(ar_d, r_lat, r_gap, aw_d, w_d, b_lat, 1'b1, 1'b1, 4, 800);
    end

    // Restore zero-delay profile for post-done drain
    send_delay_profile(0, 0, 0, 0, 0, 0, 1'b0, 1'b0, 0, 10);
  endtask
endclass : cv32_l1_axi_stress_seq
