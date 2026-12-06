// =============================================================================
// cv32_l1_domino_wbuf_monitor.sv
// Domino Temporal Prefetcher (MHT-1/MHT-2/Multi-Degree/PF-Bit) & WBUF Monitor
// =============================================================================

class cv32_l1_domino_wbuf_monitor extends uvm_component;
  `uvm_component_utils(cv32_l1_domino_wbuf_monitor)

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
    txn.source     = "domino_wbuf_monitor";
    event_ap.write(txn);
    `uvm_info("DOMWBUFMON", txn.convert2string(), UVM_DEBUG)
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(posedge cfg.sys_vif.clk);
      if (!cfg.sys_vif.rst_n) begin
        continue;
      end

      if (cfg.cache_event_vif.domino_fire) begin
        emit_event("DOMINO_FIRE", cfg.cache_event_vif.domino_pred_addr,
                   cfg.cache_event_vif.domino_degree_cnt);
      end
      if (cfg.cache_event_vif.dcache_prefetch_req) begin
        emit_event("DOMINO_PORT1_PREFETCH_REQ", cfg.cache_event_vif.domino_pred_addr);
      end
      if (cfg.cache_event_vif.domino_mht2_hit) begin
        emit_event("DOMINO_MHT2_HIT", cfg.cache_event_vif.domino_pred_addr);
      end else if (cfg.cache_event_vif.domino_mht1_hit) begin
        emit_event("DOMINO_MHT1_HIT", cfg.cache_event_vif.domino_pred_addr);
      end
      if (cfg.cache_event_vif.domino_pf_bit_hit_train) begin
        emit_event("DOMINO_PF_BIT_HIT_TRAIN", cfg.core_vif.data_addr);
      end
      if (!cfg.cache_event_vif.wbuf_empty) begin
        `uvm_info("DOMWBUFMON", "HPDcache Write Buffer (WBUF) active", UVM_DEBUG)
      end
    end
  endtask
endclass : cv32_l1_domino_wbuf_monitor
