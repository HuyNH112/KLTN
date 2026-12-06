// =============================================================================
// cv32_l1_reset_seq.sv
// Reset & HPDcache Directory Initialization Sequence (Respects 64-cycle dir_init)
// =============================================================================

class cv32_l1_reset_seq extends cv32_l1_base_seq;
  `uvm_object_utils(cv32_l1_reset_seq)

  int unsigned reset_hold_cycles = 10;
  int unsigned dir_init_cycles   = 70;

  function new(string name = "cv32_l1_reset_seq");
    super.new(name);
  endfunction

  task body();
    if (cfg == null) begin
      `uvm_fatal("NO_CFG", "cv32_l1_reset_seq requires cfg handle")
    end

    cfg.sys_vif.timeout_seen     = 1'b0;
    cfg.sys_vif.critical_xz_seen = 1'b0;
    cfg.sys_vif.rst_n            = 1'b0;
    cfg.sys_vif.fetch_enable     = 1'b0;
    cfg.sys_vif.boot_addr        = cfg.boot_addr;

    repeat (reset_hold_cycles) @(posedge cfg.sys_vif.clk);
    cfg.sys_vif.rst_n = 1'b1;

    // Wait for HPDcache 64-cycle dir_init before enabling CPU fetch
    repeat (dir_init_cycles) @(posedge cfg.sys_vif.clk);
    `uvm_info("RESETSEQ", "Reset deasserted and 64-cycle HPDcache dir_init completed", UVM_LOW)
  endtask
endclass : cv32_l1_reset_seq
