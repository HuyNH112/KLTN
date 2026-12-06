// =============================================================================
// cv32_l1_sys_txn.sv
// System Control & Status Transaction (No rand for Questa Starter compatibility)
// =============================================================================

class cv32_l1_sys_txn extends uvm_sequence_item;
  `uvm_object_utils(cv32_l1_sys_txn)

  int unsigned cycle;
  bit          rst_n;
  bit          fetch_enable;
  bit          done;
  bit          pass;
  bit          timeout_seen;
  bit          critical_xz_seen;
  logic [31:0] mb_test_id;
  logic [31:0] mb_signature;
  logic [31:0] mb_fail_code;
  string       event_kind;

  function new(string name = "cv32_l1_sys_txn");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf(
      "cycle=%0d event=%s rst_n=%0b fetch_en=%0b done=%0b pass=%0b sig=0x%08x timeout=%0b xz=%0b",
      cycle, event_kind, rst_n, fetch_enable, done, pass, mb_signature, timeout_seen, critical_xz_seen
    );
  endfunction
endclass : cv32_l1_sys_txn
