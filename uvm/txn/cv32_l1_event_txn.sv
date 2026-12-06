// =============================================================================
// cv32_l1_event_txn.sv
// Cache, Domino Prefetcher, WBUF, MSHR/RTAB, PLRU & Arbiter Event Transaction
// =============================================================================

class cv32_l1_event_txn extends uvm_sequence_item;
  `uvm_object_utils(cv32_l1_event_txn)

  int unsigned cycle;
  string       event_kind;
  logic [31:0] addr;
  logic [63:0] data;
  int unsigned value;
  string       source;

  function new(string name = "cv32_l1_event_txn");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf(
      "cycle=%0d source=%s event=%s addr=0x%08x data=0x%016x value=%0d",
      cycle, source, event_kind, addr, data, value
    );
  endfunction
endclass : cv32_l1_event_txn
