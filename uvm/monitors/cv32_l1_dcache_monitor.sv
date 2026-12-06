// =============================================================================
// cv32_l1_dcache_monitor.sv
// L1 Data Cache (HPDcache 8 KB, 2-Way PLRU) Telemetry Monitor
// =============================================================================

class cv32_l1_dcache_monitor extends uvm_component;
  `uvm_component_utils(cv32_l1_dcache_monitor)

  cv32_l1_config cfg;
  uvm_analysis_port#(cv32_l1_event_txn) event_ap;

  bit prev_dirty_set;
  bit prev_dirty_victim;
  bit prev_wb_start;
  bit prev_wb_done;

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

  function void emit_event(
    string       event_kind,
    logic [31:0] addr  = '0,
    int unsigned value = 1,
    logic [63:0] data  = '0
  );
    cv32_l1_event_txn txn;
    txn            = cv32_l1_event_txn::type_id::create("txn");
    txn.cycle      = cfg.perf_vif.cycle_count;
    txn.event_kind = event_kind;
    txn.addr       = addr;
    txn.data       = data;
    txn.value      = value;
    txn.source     = "dcache_monitor";
    event_ap.write(txn);
    `uvm_info("DCMON", txn.convert2string(), UVM_DEBUG)
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(posedge cfg.sys_vif.clk);
      if (!cfg.sys_vif.rst_n) begin
        prev_dirty_set    = 1'b0;
        prev_dirty_victim = 1'b0;
        prev_wb_start     = 1'b0;
        prev_wb_done      = 1'b0;
        continue;
      end

      if (cfg.cache_event_vif.dcache_read_miss) begin
        emit_event("DCACHE_READ_MISS", cfg.core_vif.data_addr);
      end
      if (cfg.cache_event_vif.dcache_write_miss) begin
        emit_event("DCACHE_WRITE_MISS", cfg.core_vif.data_addr);
      end
      if (cfg.cache_event_vif.dcache_uncached_req) begin
        emit_event("DCACHE_UNCACHED_REQ", cfg.core_vif.data_addr);
      end
      if (cfg.cache_event_vif.dcache_read_req) begin
        emit_event("DCACHE_READ_REQ", cfg.core_vif.data_addr);
      end
      if (cfg.cache_event_vif.dcache_write_req) begin
        emit_event("DCACHE_WRITE_REQ", cfg.core_vif.data_addr);
      end
      if (cfg.cache_event_vif.refill_write_data) begin
        emit_event("DCACHE_REFILL_WRITE_DATA",
                   cfg.cache_event_vif.refill_addr, 1,
                   cfg.cache_event_vif.refill_data);
      end
      if (cfg.cache_event_vif.dirty_set && !prev_dirty_set) begin
        emit_event("DIRTY_SET", cfg.core_vif.data_addr);
      end
      if ((cfg.cache_event_vif.victim_lookup && cfg.cache_event_vif.victim_dirty) && !prev_dirty_victim) begin
        emit_event("DIRTY_VICTIM", cfg.core_vif.data_addr, cfg.cache_event_vif.victim_way);
      end
      if ((cfg.mem_vif.dcache_mem_write_valid && cfg.mem_vif.dcache_mem_write_ready) && !prev_wb_start) begin
        emit_event("VBUF_WRITEBACK_START", cfg.mem_vif.dcache_mem_write_addr);
      end
      if ((cfg.mem_vif.dcache_mem_write_resp_valid && cfg.mem_vif.dcache_mem_write_resp_ready) && !prev_wb_done) begin
        emit_event("VBUF_WRITEBACK_DONE", cfg.mem_vif.dcache_mem_write_addr);
      end
      if (cfg.cache_event_vif.dcache_data_err) begin
        emit_event("DCACHE_DATA_ERR", cfg.core_vif.data_addr);
      end

      prev_dirty_set    = cfg.cache_event_vif.dirty_set;
      prev_dirty_victim = cfg.cache_event_vif.victim_lookup && cfg.cache_event_vif.victim_dirty;
      prev_wb_start     = cfg.mem_vif.dcache_mem_write_valid && cfg.mem_vif.dcache_mem_write_ready;
      prev_wb_done      = cfg.mem_vif.dcache_mem_write_resp_valid && cfg.mem_vif.dcache_mem_write_resp_ready;
    end
  endtask
endclass : cv32_l1_dcache_monitor
