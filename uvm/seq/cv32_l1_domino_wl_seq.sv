// =============================================================================
// cv32_l1_domino_wl_seq.sv
// Phase U4 Domino Temporal Prefetcher Workload Evaluation Sequence (WL-1 .. WL-4)
// Reference: Bakhshalipour et al., IEEE Computer Architecture Letters, 2017
// Synchronizes with test_domino_wl_64b.hex via cv32_l1_ctrl_sequencer
// =============================================================================

typedef struct {
  int unsigned cycles;
  int unsigned rd_reqs;
  int unsigned rd_misses;
  int unsigned dom_fires;
  int unsigned pf_issued;
  int unsigned pf_timely;
  logic [31:0] sig;
} domino_wl_stat_t;

class cv32_l1_domino_wl_seq extends uvm_sequence #(cv32_l1_ctrl_txn);
  `uvm_object_utils(cv32_l1_domino_wl_seq)

  cv32_l1_config   cfg;
  bit              enable_domino = 1'b1;
  domino_wl_stat_t res[1:4];

  localparam logic [31:0] CMD_WL1_TRAIN     = 32'h8100_0001;
  localparam logic [31:0] CMD_WL1_EVICT     = 32'h8100_0002;
  localparam logic [31:0] CMD_WL1_START     = 32'h8100_0003;
  localparam logic [31:0] CMD_WL1_END       = 32'h8100_0004;

  localparam logic [31:0] CMD_WL2_TRAIN     = 32'h8200_0001;
  localparam logic [31:0] CMD_WL2_EVICT_MID = 32'h8200_0011;
  localparam logic [31:0] CMD_WL2_TRAIN_B   = 32'h8200_0012;
  localparam logic [31:0] CMD_WL2_EVICT     = 32'h8200_0002;
  localparam logic [31:0] CMD_WL2_START     = 32'h8200_0003;
  localparam logic [31:0] CMD_WL2_END       = 32'h8200_0004;

  localparam logic [31:0] CMD_WL3_EVICT     = 32'h8300_0002;
  localparam logic [31:0] CMD_WL3_START     = 32'h8300_0003;
  localparam logic [31:0] CMD_WL3_END       = 32'h8300_0004;

  localparam logic [31:0] CMD_WL4_START     = 32'h8400_0001;
  localparam logic [31:0] CMD_WL4_END       = 32'h8400_0002;

  function new(string name = "cv32_l1_domino_wl_seq");
    super.new(name);
  endfunction

  task wait_cmd(logic [31:0] exp_cmd);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_wait");
    start_item(req);
    req.op      = CTRL_WAIT_MMIO_CMD;
    req.cmd_val = exp_cmd;
    finish_item(req);
  endtask

  task ack_cmd(logic [31:0] exp_cmd);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_ack");
    start_item(req);
    req.op      = CTRL_SET_MMIO_ACK;
    req.cmd_val = exp_cmd;
    finish_item(req);
  endtask

  task set_pf(bit pf_en);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_pf");
    start_item(req);
    req.op          = CTRL_SET_POLICY;
    req.prefetch_en = pf_en;
    req.default_wb  = 1'b1;
    finish_item(req);
  endtask

  task set_axi_delays(int ar_d, int r_lat, int r_gap, bit interleave);
    cv32_l1_ctrl_txn req = cv32_l1_ctrl_txn::type_id::create("req_axi");
    start_item(req);
    req.op           = CTRL_AXI_DELAY_PROFILE;
    req.ar_delay     = ar_d;
    req.r_latency    = r_lat;
    req.r_beat_gap   = r_gap;
    req.aw_delay     = 0;
    req.w_delay      = 0;
    req.b_latency    = 0;
    req.interleave_r = interleave;
    req.b_reorder    = 1'b0;
    req.b_id0_extra  = 0;
    finish_item(req);
  endtask

  function void snap_start(output domino_wl_stat_t s);
    s.cycles    = cfg.perf_vif.cycle_count;
    s.rd_reqs   = cfg.perf_vif.core_load_count;
    s.rd_misses = cfg.perf_vif.read_miss_count;
    s.dom_fires = cfg.perf_vif.domino_fire_count;
    s.pf_issued = cfg.perf_vif.dcache_prefetch_req_count;
    s.pf_timely = cfg.perf_vif.domino_pf_hit_count;
    s.sig       = 32'h0;
  endfunction

  function void snap_end(inout domino_wl_stat_t s);
    s.cycles    = cfg.perf_vif.cycle_count               - s.cycles;
    s.rd_reqs   = cfg.perf_vif.core_load_count           - s.rd_reqs;
    s.rd_misses = cfg.perf_vif.read_miss_count           - s.rd_misses;
    s.dom_fires = cfg.perf_vif.domino_fire_count         - s.dom_fires;
    s.pf_issued = cfg.perf_vif.dcache_prefetch_req_count - s.pf_issued;
    s.pf_timely = cfg.perf_vif.domino_pf_hit_count       - s.pf_timely;
  endfunction

  task body();
    if (cfg == null) `uvm_fatal("NO_CFG", "cv32_l1_domino_wl_seq requires cfg")

    set_pf(1'b0);
    set_axi_delays(0, 0, 0, 1'b0);

    // --- WL-1: Irregular Pointer Chasing ---
    wait_cmd(CMD_WL1_TRAIN);
    set_pf(enable_domino);
    ack_cmd(CMD_WL1_TRAIN);

    wait_cmd(CMD_WL1_EVICT);
    set_pf(1'b0);
    ack_cmd(CMD_WL1_EVICT);

    wait_cmd(CMD_WL1_START);
    set_pf(enable_domino);
    snap_start(res[1]);
    ack_cmd(CMD_WL1_START);

    wait_cmd(CMD_WL1_END);
    snap_end(res[1]);
    set_pf(1'b0);
    ack_cmd(CMD_WL1_END);

    // --- WL-2: Divergent Temporal Streams (MHT-2 > MHT-1) ---
    wait_cmd(CMD_WL2_TRAIN);
    set_pf(enable_domino);
    ack_cmd(CMD_WL2_TRAIN);

    wait_cmd(CMD_WL2_EVICT_MID);
    set_pf(1'b0);
    ack_cmd(CMD_WL2_EVICT_MID);

    wait_cmd(CMD_WL2_TRAIN_B);
    set_pf(enable_domino);
    ack_cmd(CMD_WL2_TRAIN_B);

    wait_cmd(CMD_WL2_EVICT);
    set_pf(1'b0);
    ack_cmd(CMD_WL2_EVICT);

    wait_cmd(CMD_WL2_START);
    set_pf(enable_domino);
    snap_start(res[2]);
    ack_cmd(CMD_WL2_START);

    wait_cmd(CMD_WL2_END);
    snap_end(res[2]);
    set_pf(1'b0);
    ack_cmd(CMD_WL2_END);

    // --- WL-3: High-Latency AXI / DRAM Stress (ar_delay=14, r_latency=10, beat_gap=1) ---
    wait_cmd(CMD_WL3_EVICT);
    set_pf(1'b0);
    ack_cmd(CMD_WL3_EVICT);

    wait_cmd(CMD_WL3_START);
    set_axi_delays(14, 10, 1, 1'b1);
    set_pf(enable_domino);
    snap_start(res[3]);
    ack_cmd(CMD_WL3_START);

    wait_cmd(CMD_WL3_END);
    snap_end(res[3]);
    set_axi_delays(0, 0, 0, 1'b0);
    set_pf(1'b0);
    ack_cmd(CMD_WL3_END);

    // --- WL-4: Baseline Mixed Control ---
    wait_cmd(CMD_WL4_START);
    set_pf(enable_domino);
    snap_start(res[4]);
    ack_cmd(CMD_WL4_START);

    wait_cmd(CMD_WL4_END);
    snap_end(res[4]);
    set_pf(1'b0);
    ack_cmd(CMD_WL4_END);
  endtask
endclass : cv32_l1_domino_wl_seq
