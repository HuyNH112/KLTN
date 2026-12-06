// =============================================================================
// cv32_l1_plru_monitor.sv
// 2-Way Tree-PLRU Victim Replacement Policy Monitor
// =============================================================================

class cv32_l1_plru_monitor extends uvm_component;
  `uvm_component_utils(cv32_l1_plru_monitor)

  cv32_l1_config cfg;
  uvm_analysis_port#(cv32_l1_event_txn) event_ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    event_ap = new("event_ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cv32_l1_config)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("NO_CFG", "cv32_l1_config not found")
    end
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(posedge cfg.sys_vif.clk);
      if (!cfg.sys_vif.rst_n) begin
        continue;
      end
      if (cfg.cache_event_vif.refill_updt_sel_victim) begin
        cv32_l1_event_txn txn = cv32_l1_event_txn::type_id::create("txn");
        txn.cycle      = cfg.perf_vif.cycle_count;
        txn.event_kind = "PLRU_VICTIM_SELECT";
        txn.addr       = cfg.cache_event_vif.refill_addr;
        txn.value      = cfg.cache_event_vif.refill_way;
        txn.source     = "plru_monitor";
        event_ap.write(txn);
      end
    end
  endtask
endclass : cv32_l1_plru_monitor
