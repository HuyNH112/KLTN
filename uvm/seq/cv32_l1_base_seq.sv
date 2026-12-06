// =============================================================================
// cv32_l1_base_seq.sv
// Base UVM Sequence for cv32e40p_with_cache Verification Environment
// =============================================================================

class cv32_l1_base_seq extends uvm_sequence #(uvm_sequence_item);
  `uvm_object_utils(cv32_l1_base_seq)

  cv32_l1_config cfg;

  function new(string name = "cv32_l1_base_seq");
    super.new(name);
  endfunction

  task body();
    `uvm_info("BASESEQ", "Base sequence executing", UVM_DEBUG)
  endtask
endclass : cv32_l1_base_seq
