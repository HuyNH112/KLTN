// =============================================================================
// cv32_l1_phase3_directed_seq.sv
// Phase 3 Directed Sequence Wrapper
// =============================================================================

class cv32_l1_phase3_directed_seq extends cv32_l1_base_seq;
  `uvm_object_utils(cv32_l1_phase3_directed_seq)

  function new(string name = "cv32_l1_phase3_directed_seq");
    super.new(name);
  endfunction

  task body();
    `uvm_info("P3SEQ", {
      "Directed stimulus provided by ",
      cv32_l1_phase3_program_lib::active_program_name()
    }, UVM_LOW)
  endtask
endclass : cv32_l1_phase3_directed_seq
