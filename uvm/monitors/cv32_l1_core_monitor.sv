// =============================================================================
// cv32_l1_core_monitor.sv
// Passive CPU OBI Instruction & Data Monitor
// =============================================================================

class cv32_l1_core_monitor extends uvm_component;
  `uvm_component_utils(cv32_l1_core_monitor)

  cv32_l1_config cfg;
  uvm_analysis_port#(cv32_l1_core_txn) core_ap;

  int          instr_pending;
  logic [31:0] instr_addr_q[$];
  bit          data_rsp_is_store_q[$];
  logic [31:0] data_rsp_addr_q[$];
  logic [31:0] data_rsp_wdata_q[$];
  logic [3:0]  data_rsp_be_q[$];
  bit          data_rsp_unc_q[$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
    core_ap = new("core_ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cv32_l1_config)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("NO_CFG", "cv32_l1_config not found")
    end
  endfunction

  function void emit_core_txn(
    string       channel,
    string       op,
    logic [31:0] addr,
    logic [31:0] rdata,
    logic [31:0] wdata,
    logic [3:0]  be,
    bit          we,
    bit          uncacheable,
    bit          err
  );
    cv32_l1_core_txn txn;
    txn             = cv32_l1_core_txn::type_id::create("txn");
    txn.cycle       = cfg.perf_vif.cycle_count;
    txn.channel     = channel;
    txn.op          = op;
    txn.addr        = addr;
    txn.rdata       = rdata;
    txn.wdata       = wdata;
    txn.be          = be;
    txn.we          = we;
    txn.uncacheable = uncacheable;
    txn.err         = err;
    core_ap.write(txn);
    `uvm_info("COREMON", txn.convert2string(), UVM_DEBUG)
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(posedge cfg.sys_vif.clk);
      if (!cfg.sys_vif.rst_n) begin
        instr_pending = 0;
        instr_addr_q.delete();
        data_rsp_is_store_q.delete();
        data_rsp_addr_q.delete();
        data_rsp_wdata_q.delete();
        data_rsp_be_q.delete();
        data_rsp_unc_q.delete();
        continue;
      end

      if (!cfg.sys_vif.done && cfg.core_vif.instr_req && cfg.core_vif.instr_gnt) begin
        instr_pending++;
        instr_addr_q.push_back(cfg.core_vif.instr_addr);
        emit_core_txn("INSTR", "IFETCH_ACCEPT", cfg.core_vif.instr_addr,
                      '0, '0, 4'hF, 1'b0, 1'b0, cfg.core_vif.instr_err);
      end

      if (cfg.core_vif.instr_rvalid && (instr_pending > 0)) begin
        logic [31:0] if_addr;
        instr_pending--;
        if (instr_addr_q.size() > 0) begin
          if_addr = instr_addr_q.pop_front();
        end else begin
          if_addr = cfg.core_vif.instr_addr;
        end
        emit_core_txn("INSTR", "IFETCH_RSP", if_addr,
                      cfg.core_vif.instr_rdata, '0, 4'hF, 1'b0, 1'b0, cfg.core_vif.instr_err);
      end

      if (cfg.core_vif.data_req && cfg.core_vif.data_gnt && !cfg.core_vif.data_we) begin
        data_rsp_is_store_q.push_back(1'b0);
        data_rsp_addr_q.push_back(cfg.core_vif.data_addr);
        data_rsp_wdata_q.push_back(cfg.core_vif.data_wdata);
        data_rsp_be_q.push_back(cfg.core_vif.data_be);
        data_rsp_unc_q.push_back(cfg.core_vif.data_uncacheable);
        emit_core_txn("DATA", "LOAD_ACCEPT", cfg.core_vif.data_addr,
                      '0, cfg.core_vif.data_wdata, cfg.core_vif.data_be,
                      1'b0, cfg.core_vif.data_uncacheable, cfg.core_vif.data_err);
      end

      if (cfg.core_vif.data_req && cfg.core_vif.data_gnt && cfg.core_vif.data_we) begin
        data_rsp_is_store_q.push_back(1'b1);
        data_rsp_addr_q.push_back(cfg.core_vif.data_addr);
        data_rsp_wdata_q.push_back(cfg.core_vif.data_wdata);
        data_rsp_be_q.push_back(cfg.core_vif.data_be);
        data_rsp_unc_q.push_back(cfg.core_vif.data_uncacheable);
        emit_core_txn("DATA", "STORE_ACCEPT", cfg.core_vif.data_addr,
                      '0, cfg.core_vif.data_wdata, cfg.core_vif.data_be,
                      1'b1, cfg.core_vif.data_uncacheable, cfg.core_vif.data_err);
      end

      if (cfg.core_vif.data_rvalid && (data_rsp_is_store_q.size() > 0)) begin
        bit          is_store_rsp;
        logic [31:0] rsp_addr;
        logic [31:0] rsp_wdata;
        logic [3:0]  rsp_be;
        bit          rsp_unc;

        is_store_rsp = data_rsp_is_store_q.pop_front();
        rsp_addr     = data_rsp_addr_q.pop_front();
        rsp_wdata    = data_rsp_wdata_q.pop_front();
        rsp_be       = data_rsp_be_q.pop_front();
        rsp_unc      = data_rsp_unc_q.pop_front();

        if (is_store_rsp) begin
          emit_core_txn("DATA", "STORE_RSP", rsp_addr,
                        cfg.core_vif.data_rdata, rsp_wdata, rsp_be,
                        1'b1, rsp_unc, cfg.core_vif.data_err);
        end else begin
          emit_core_txn("DATA", "LOAD_RSP", rsp_addr,
                        cfg.core_vif.data_rdata, '0, rsp_be,
                        1'b0, rsp_unc, cfg.core_vif.data_err);
        end
      end
    end
  endtask
endclass : cv32_l1_core_monitor
