// =============================================================================
// cv32e40p_soc_probe_if.sv
// Passive observability interface for Pre-UVM Smoke & CORE-V-VERIF UVM
// scoreboarding (captures OBI Instruction/Data, Retire PCs, Cache & Domino events).
// =============================================================================

interface cv32e40p_soc_probe_if (
  input  logic        clk_i,
  input  logic        rst_ni,

  // CPU OBI Instruction & Data buses
  input  logic        instr_req,
  input  logic        instr_gnt,
  input  logic        instr_rvalid,
  input  logic [31:0] instr_addr,
  input  logic [31:0] instr_rdata,

  input  logic        data_req,
  input  logic        data_gnt,
  input  logic        data_rvalid,
  input  logic        data_we,
  input  logic [3:0]  data_be,
  input  logic [31:0] data_addr,
  input  logic [31:0] data_wdata,
  input  logic [31:0] data_rdata,
  input  logic        data_uncacheable,

  // Core internal pipeline visibility (non-intrusive RVFI/retire monitor taps)
  input  logic [31:0] core_pc_if,
  input  logic [31:0] core_pc_id,
  input  logic        core_id_valid,
  input  logic        core_wb_valid,
  input  logic        core_instr_valid_id,

  // Cache, Prefetcher, Error, Interrupt & Debug events
  input  logic        ic_hit,
  input  logic        ic_miss,
  input  logic        ic_instr_err,
  input  logic        ic_flush_ack,
  input  logic        dc_data_err,
  input  logic        dc_wbuf_empty,
  input  logic        dc_evt_read_miss,
  input  logic        dc_evt_write_miss,
  input  logic        dc_evt_uncached_req,
  input  logic        dc_evt_prefetch_req,
  input  logic        domino_fire,
  input  logic        irq_ack,
  input  logic [4:0]  irq_id,
  input  logic        debug_halted,
  input  logic        core_sleep
);

  clocking mon_cb @(posedge clk_i);
    default input #1step;
    input rst_ni, instr_req, instr_gnt, instr_rvalid, instr_addr, instr_rdata;
    input data_req, data_gnt, data_rvalid, data_we, data_be, data_addr, data_wdata, data_rdata, data_uncacheable;
    input core_pc_if, core_pc_id, core_id_valid, core_wb_valid, core_instr_valid_id;
    input ic_hit, ic_miss, ic_instr_err, ic_flush_ack;
    input dc_data_err, dc_wbuf_empty, dc_evt_read_miss, dc_evt_write_miss, dc_evt_uncached_req, dc_evt_prefetch_req, domino_fire;
    input irq_ack, irq_id, debug_halted, core_sleep;
  endclocking

endinterface : cv32e40p_soc_probe_if
