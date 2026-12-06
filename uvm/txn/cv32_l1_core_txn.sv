// =============================================================================
// cv32_l1_core_txn.sv
// CPU OBI Instruction & Data Transaction
// =============================================================================

class cv32_l1_core_txn extends uvm_sequence_item;
  `uvm_object_utils(cv32_l1_core_txn)

  int unsigned cycle;
  string       channel;
  string       op;
  logic [31:0] addr;
  logic [31:0] rdata;
  logic [31:0] wdata;
  logic [3:0]  be;
  bit          we;
  bit          uncacheable;
  bit          err;

  function new(string name = "cv32_l1_core_txn");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf(
      "cycle=%0d channel=%s op=%s addr=0x%08x rdata=0x%08x wdata=0x%08x be=0x%01x we=%0b unc=%0b err=%0b",
      cycle, channel, op, addr, rdata, wdata, be, we, uncacheable, err
    );
  endfunction
endclass : cv32_l1_core_txn
