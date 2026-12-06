// =============================================================================
// cv32_l1_phase3_program_lib.sv
// Phase 3 Program Metadata Helper
// =============================================================================

class cv32_l1_phase3_program_lib extends uvm_object;
  `uvm_object_utils(cv32_l1_phase3_program_lib)

  function new(string name = "cv32_l1_phase3_program_lib");
    super.new(name);
  endfunction

  static function string active_program_name();
    return "test_int_suite_64b.hex";
  endfunction

  static function string stimulus_scope();
    return "Phase 3 directed checks run compiled RISC-V GCC firmware over 64-bit AXI4 Slave Memory.";
  endfunction
endclass : cv32_l1_phase3_program_lib
