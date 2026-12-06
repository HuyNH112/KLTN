// =============================================================================
// cv32_l1_basic_program_seq.sv
// Basic Firmware Execution & Watchdog Sequence for cv32e40p_with_cache
// =============================================================================

class cv32_l1_basic_program_seq extends cv32_l1_base_seq;
  `uvm_object_utils(cv32_l1_basic_program_seq)

  function new(string name = "cv32_l1_basic_program_seq");
    super.new(name);
  endfunction

  task body();
    if (cfg == null) begin
      `uvm_fatal("NO_CFG", "cv32_l1_basic_program_seq requires cfg handle")
    end

    cfg.sys_vif.fetch_enable = 1'b1;
    `uvm_info("BASICSEQ", $sformatf(
      "CPU fetch enabled @ boot_addr=0x%08x (max_cycles=%0d, hex=%s)",
      cfg.boot_addr, cfg.max_cycles, cfg.hex_file
    ), UVM_LOW)

    for (int unsigned i = 0; i < cfg.max_cycles; i++) begin
      @(posedge cfg.sys_vif.clk);
      if ($isunknown({cfg.sys_vif.rst_n, cfg.sys_vif.fetch_enable, cfg.sys_vif.done, cfg.sys_vif.pass})) begin
        cfg.sys_vif.critical_xz_seen = 1'b1;
      end
      if (cfg.sys_vif.done) begin
        break;
      end
    end

    if (!cfg.sys_vif.done) begin
      cfg.sys_vif.timeout_seen = 1'b1;
    end else begin
      // Allow trailing AXI write-back responses to drain cleanly
      repeat (20) @(posedge cfg.sys_vif.clk);
    end
  endtask
endclass : cv32_l1_basic_program_seq
