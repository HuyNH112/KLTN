// =============================================================================
// cv32_l1_core_if.sv
// CPU OBI Instruction & Data Bus + Pipeline Retire Taps Interface
// =============================================================================

interface cv32_l1_core_if;
  timeunit 1ns;
  timeprecision 1ps;

  // OBI Instruction Channel (CPU <-> L1 ICache)
  logic        instr_req;
  logic        instr_gnt;
  logic        instr_rvalid;
  logic [31:0] instr_addr;
  logic [31:0] instr_rdata;
  logic        instr_err;

  // OBI Data Channel (CPU LSU <-> OBI-to-HPDcache Adapter)
  logic        data_req;
  logic        data_gnt;
  logic        data_rvalid;
  logic        data_we;
  logic [3:0]  data_be;
  logic [31:0] data_addr;
  logic [31:0] data_wdata;
  logic [31:0] data_rdata;
  logic        data_uncacheable;
  logic        data_err;

  // Core Pipeline Retire / PC Visibility Taps (from cv32e40p_soc_probe_if)
  logic [31:0] core_pc_if;
  logic [31:0] core_pc_id;
  logic        core_id_valid;
  logic        core_wb_valid;
  logic        core_instr_valid_id;

endinterface : cv32_l1_core_if
