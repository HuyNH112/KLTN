// =============================================================================
// cv32_l1_icache_monitor.sv
// L1 Instruction Cache Telemetry Monitor (8 KB, 2-Way PLRU, 64B Line)
// =============================================================================

class cv32_l1_icache_monitor extends uvm_component;
  `uvm_component_utils(cv32_l1_icache_monitor)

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

  function void emit_event(string event_kind, logic [31:0] addr = '0, int unsigned value = 1);
    cv32_l1_event_txn txn;
    txn            = cv32_l1_event_txn::type_id::create("txn");
    txn.cycle      = cfg.perf_vif.cycle_count;
    txn.event_kind = event_kind;
    txn.addr       = addr;
    txn.data       = '0;
    txn.value      = value;
    txn.source     = "icache_monitor";
    event_ap.write(txn);
    `uvm_info("ICMON", txn.convert2string(), UVM_DEBUG)
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(posedge cfg.sys_vif.clk);
      if (!cfg.sys_vif.rst_n) begin
        continue;
      end
      if (cfg.cache_event_vif.icache_hit) begin
        emit_event("ICACHE_HIT", cfg.core_vif.instr_addr);
      end
      if (cfg.cache_event_vif.icache_miss) begin
        emit_event("ICACHE_MISS", cfg.core_vif.instr_addr);
      end
      if (cfg.cache_event_vif.icache_refill_return) begin
        emit_event("ICACHE_REFILL_RETURN", cfg.mem_vif.ic_l1_read_req_addr);
      end
      if (cfg.cache_event_vif.icache_flush_ack) begin
        emit_event("ICACHE_FLUSH_ACK");
      end
      if (cfg.cache_event_vif.icache_instr_err) begin
        emit_event("ICACHE_INSTR_ERR", cfg.core_vif.instr_addr);
      end
    end
  endtask
endclass : cv32_l1_icache_monitor
