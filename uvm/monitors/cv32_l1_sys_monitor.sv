// =============================================================================
// cv32_l1_sys_monitor.sv
// System Control, Reset, Mailbox Completion, IRQ, Debug & Error Monitor
// =============================================================================

class cv32_l1_sys_monitor extends uvm_component;
  `uvm_component_utils(cv32_l1_sys_monitor)

  cv32_l1_config cfg;
  uvm_analysis_port#(cv32_l1_sys_txn) sys_ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    sys_ap = new("sys_ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cv32_l1_config)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("NO_CFG", "cv32_l1_config not found")
    end
  endfunction

  function void emit_sys_txn(string event_kind);
    cv32_l1_sys_txn txn;
    txn = cv32_l1_sys_txn::type_id::create("txn");
    txn.cycle            = cfg.perf_vif.cycle_count;
    txn.rst_n            = cfg.sys_vif.rst_n;
    txn.fetch_enable     = cfg.sys_vif.fetch_enable;
    txn.done             = cfg.sys_vif.done;
    txn.pass             = cfg.sys_vif.pass;
    txn.timeout_seen     = cfg.sys_vif.timeout_seen;
    txn.critical_xz_seen = cfg.sys_vif.critical_xz_seen;
    txn.mb_test_id       = cfg.sys_vif.mb_test_id;
    txn.mb_signature     = cfg.sys_vif.mb_signature;
    txn.mb_fail_code     = cfg.sys_vif.mb_fail_code;
    txn.event_kind       = event_kind;
    sys_ap.write(txn);
    `uvm_info("SYSMON", txn.convert2string(), UVM_DEBUG)
  endfunction

  task run_phase(uvm_phase phase);
    bit initialized;
    bit prev_rst_n;
    bit prev_fetch_enable;
    bit prev_done;
    bit prev_pass;
    bit prev_timeout_seen;
    bit prev_critical_xz_seen;

    forever begin
      @(posedge cfg.sys_vif.clk);
      if ($isunknown({cfg.sys_vif.rst_n, cfg.sys_vif.fetch_enable, cfg.sys_vif.done, cfg.sys_vif.pass})) begin
        cfg.sys_vif.critical_xz_seen = 1'b1;
        if (!prev_critical_xz_seen) begin
          emit_sys_txn("CRITICAL_XZ");
          `uvm_error("SYSXZ", "Critical X/Z detected on rst_n/fetch_enable/done/pass")
        end
      end

      if (!initialized) begin
        initialized           = 1'b1;
        prev_rst_n            = cfg.sys_vif.rst_n;
        prev_fetch_enable     = cfg.sys_vif.fetch_enable;
        prev_done             = cfg.sys_vif.done;
        prev_pass             = cfg.sys_vif.pass;
        prev_timeout_seen     = cfg.sys_vif.timeout_seen;
        prev_critical_xz_seen = cfg.sys_vif.critical_xz_seen;
        continue;
      end

      if (!prev_rst_n && cfg.sys_vif.rst_n) begin
        emit_sys_txn("RESET_DEASSERT");
      end
      if (prev_rst_n && !cfg.sys_vif.rst_n) begin
        emit_sys_txn("RESET_ASSERT");
      end
      if (!prev_fetch_enable && cfg.sys_vif.fetch_enable) begin
        emit_sys_txn("FETCH_ENABLE_ASSERT");
      end
      if (!prev_done && cfg.sys_vif.done) begin
        emit_sys_txn("DONE_ASSERT");
      end
      if (!prev_pass && cfg.sys_vif.pass) begin
        emit_sys_txn("PASS_ASSERT");
      end
      if (!prev_timeout_seen && cfg.sys_vif.timeout_seen) begin
        emit_sys_txn("TIMEOUT");
      end
      if (!prev_critical_xz_seen && cfg.sys_vif.critical_xz_seen) begin
        emit_sys_txn("CRITICAL_XZ");
      end

      prev_rst_n            = cfg.sys_vif.rst_n;
      prev_fetch_enable     = cfg.sys_vif.fetch_enable;
      prev_done             = cfg.sys_vif.done;
      prev_pass             = cfg.sys_vif.pass;
      prev_timeout_seen     = cfg.sys_vif.timeout_seen;
      prev_critical_xz_seen = cfg.sys_vif.critical_xz_seen;
    end
  endtask
endclass : cv32_l1_sys_monitor
