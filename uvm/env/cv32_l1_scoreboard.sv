// =============================================================================
// cv32_l1_scoreboard.sv
// Self-Learning Byte-Accurate Shadow Memory & Protocol Coherency Scoreboard
// Supports Phase U1/U2/U3: 64B lines, 64-bit AXI4 Full, Domino Prefetch,
// MMIO Uncacheable, SLVERR/DECERR Bus Faults, Flush, IRQ & Debug Events
// =============================================================================

class cv32_l1_scoreboard extends uvm_component;
  `uvm_component_utils(cv32_l1_scoreboard)

  cv32_l1_config cfg;
  uvm_analysis_imp_sys#(cv32_l1_sys_txn, cv32_l1_scoreboard)     sys_export;
  uvm_analysis_imp_core#(cv32_l1_core_txn, cv32_l1_scoreboard)   core_export;
  uvm_analysis_imp_mem#(cv32_l1_mem_txn, cv32_l1_scoreboard)     mem_export;
  uvm_analysis_imp_event#(cv32_l1_event_txn, cv32_l1_scoreboard) event_export;

  typedef logic [7:0]  byte_t;
  typedef logic [31:0] addr_t;

  bit saw_done;
  bit saw_pass;
  bit saw_timeout;
  bit saw_critical_xz;
  bit saw_counter_error;
  bit final_checks_done;

  int unsigned instr_accept_count;
  int unsigned instr_rsp_count;
  int unsigned load_accept_count;
  int unsigned store_accept_count;
  int unsigned load_rsp_count;
  int unsigned store_rsp_count;

  int unsigned icache_read_req_count;
  int unsigned icache_read_rsp_count;
  int unsigned icache_read_rsp_last_count;
  int unsigned dcache_read_req_count;
  int unsigned dcache_read_rsp_count;
  int unsigned dcache_read_rsp_last_count;
  int unsigned dcache_write_addr_count;
  int unsigned dcache_write_data_count;
  int unsigned dcache_write_rsp_count;

  int instr_pending_count;
  int load_pending_count;
  int icache_read_pending_count;
  int dcache_read_pending_count;
  int dcache_write_addr_pending_count;

  int unsigned strict_error_count;
  int unsigned scoreboard_warning_count;

  // Byte-level Architectural Reference Memory
  byte_t architectural_mem[addr_t];

  int unsigned ram_beat_capture_count;
  int unsigned load_data_compare_count;
  int unsigned load_data_compare_skipped_count;
  int unsigned data_mismatch_count;
  int unsigned domino_fire_observed_count;
  int unsigned domino_pf_req_observed_count;

  // Phase U2 Sideband & Error Counters
  int unsigned ic_instr_err_observed_count;
  int unsigned dc_data_err_observed_count;
  int unsigned ic_flush_ack_observed_count;
  int unsigned axi_r_err_observed_count;
  int unsigned axi_b_err_observed_count;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    sys_export   = new("sys_export", this);
    core_export  = new("core_export", this);
    mem_export   = new("mem_export", this);
    event_export = new("event_export", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cv32_l1_config)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("NO_CFG", "cv32_l1_config not found")
    end
  endfunction

  function void strict_error(string reason);
    strict_error_count++;
    `uvm_error("SB_STRICT", reason)
  endfunction

  function void set_counter_error(string reason);
    saw_counter_error = 1'b1;
    strict_error(reason);
  endfunction

  function void scoreboard_warn(string reason);
    scoreboard_warning_count++;
    `uvm_warning("SB_WARN", reason)
  endfunction

  function automatic addr_t word_addr(input addr_t addr);
    return {addr[31:2], 2'b0};
  endfunction

  function automatic addr_t dw_addr(input addr_t addr);
    return {addr[31:3], 3'b0};
  endfunction

  // Notify scoreboard of external L2 RAM patch (e.g., self-modifying code test SMK-005)
  function void notify_ram_patch(input addr_t addr, input logic [31:0] wdata);
    addr_t base = word_addr(addr);
    for (int unsigned b = 0; b < 4; b++) begin
      architectural_mem[addr_t'(base + b)] = wdata[8*b +: 8];
    end
  endfunction

  // Learn initial 64-bit RAM beat if not already modified by CPU Store
  function void learn_ram_beat(input addr_t addr, input logic [63:0] data);
    addr_t base;
    addr_t byte_addr;
    base = dw_addr(addr);
    for (int unsigned b = 0; b < 8; b++) begin
      byte_addr = addr_t'(base + b);
      if (!architectural_mem.exists(byte_addr)) begin
        architectural_mem[byte_addr] = data[8*b +: 8];
      end
    end
    ram_beat_capture_count++;
  endfunction

  // Update reference memory upon CPU Store acceptance
  function void update_store_reference(input cv32_l1_core_txn txn);
    addr_t base;
    addr_t byte_addr;
    // Do not update cacheable reference on intentional B-channel error injection addresses
    if (txn.err || (cfg.mem_vif.cfg_err_b_en &&
        ((txn.addr & cfg.mem_vif.cfg_err_b_mask) == (cfg.mem_vif.cfg_err_b_addr & cfg.mem_vif.cfg_err_b_mask)))) begin
      return;
    end
    base = word_addr(txn.addr);
    for (int unsigned b = 0; b < 4; b++) begin
      if (txn.be[b]) begin
        byte_addr = addr_t'(base + b);
        architectural_mem[byte_addr] = txn.wdata[8*b +: 8];
      end
    end
  endfunction

  // Compare CPU Load response against byte-level reference memory
  function void compare_load_response(input cv32_l1_core_txn txn);
    addr_t base;
    addr_t byte_addr;
    bit    any_compared;
    bit    mismatch;

    // Skip compare on MMIO uncacheable window or intentional bus error injection
    if (txn.err || txn.uncacheable || (txn.addr >= 32'h1000_0000) ||
        (cfg.mem_vif.cfg_err_r_en &&
         ((txn.addr & cfg.mem_vif.cfg_err_r_mask) == (cfg.mem_vif.cfg_err_r_addr & cfg.mem_vif.cfg_err_r_mask)))) begin
      load_data_compare_skipped_count++;
      return;
    end

    base         = word_addr(txn.addr);
    any_compared = 1'b0;
    mismatch     = 1'b0;

    for (int unsigned b = 0; b < 4; b++) begin
      if (txn.be[b]) begin
        byte_addr = addr_t'(base + b);
        if (architectural_mem.exists(byte_addr)) begin
          any_compared = 1'b1;
          if (txn.rdata[8*b +: 8] !== architectural_mem[byte_addr]) begin
            mismatch = 1'b1;
            data_mismatch_count++;
            strict_error($sformatf(
              "LOAD DATA MISMATCH @ byte_addr=0x%08x (word=0x%08x, lane=%0d): got=0x%02x exp=0x%02x (rdata=0x%08x)",
              byte_addr, base, b, txn.rdata[8*b +: 8], architectural_mem[byte_addr], txn.rdata
            ));
          end
        end
      end
    end

    if (any_compared && !mismatch) begin
      load_data_compare_count++;
    end else if (!any_compared) begin
      load_data_compare_skipped_count++;
    end
  endfunction

  function void write_sys(cv32_l1_sys_txn txn);
    if (txn.event_kind == "RESET_ASSERT") begin
      instr_pending_count             = 0;
      load_pending_count              = 0;
      icache_read_pending_count       = 0;
      dcache_read_pending_count       = 0;
      dcache_write_addr_pending_count = 0;
    end
    if (txn.done)             saw_done        = 1'b1;
    if (txn.pass)             saw_pass        = 1'b1;
    if (txn.timeout_seen)     saw_timeout     = 1'b1;
    if (txn.critical_xz_seen) saw_critical_xz = 1'b1;
  endfunction

  function void write_core(cv32_l1_core_txn txn);
    case (txn.op)
      "IFETCH_ACCEPT": begin
        instr_accept_count++;
        instr_pending_count++;
      end
      "IFETCH_RSP": begin
        instr_rsp_count++;
        if (instr_pending_count > 0) instr_pending_count--;
      end
      "LOAD_ACCEPT": begin
        load_accept_count++;
        load_pending_count++;
      end
      "STORE_ACCEPT": begin
        store_accept_count++;
        update_store_reference(txn);
      end
      "LOAD_RSP": begin
        load_rsp_count++;
        if (load_pending_count > 0) load_pending_count--;
        compare_load_response(txn);
      end
      "STORE_RSP": begin
        store_rsp_count++;
      end
      default: ;
    endcase
  endfunction

  function void write_mem(cv32_l1_mem_txn txn);
    case (txn.channel)
      "ICACHE_READ_REQ": begin
        icache_read_req_count++;
        icache_read_pending_count++;
      end
      "ICACHE_READ_RSP": begin
        icache_read_rsp_count++;
        if (txn.error) axi_r_err_observed_count++;
        if (txn.last) begin
          icache_read_rsp_last_count++;
          if (icache_read_pending_count > 0) icache_read_pending_count--;
        end
      end
      "DCACHE_READ_REQ": begin
        dcache_read_req_count++;
        dcache_read_pending_count++;
      end
      "DCACHE_READ_RSP": begin
        dcache_read_rsp_count++;
        if (txn.error) begin
          axi_r_err_observed_count++;
        end else if ((txn.addr != 32'h0) && (txn.addr < 32'h1000_0000)) begin
          learn_ram_beat(txn.addr, txn.data);
        end
        if (txn.last) begin
          dcache_read_rsp_last_count++;
          if (dcache_read_pending_count > 0) dcache_read_pending_count--;
        end
      end
      "DCACHE_WRITE_ADDR": begin
        dcache_write_addr_count++;
        dcache_write_addr_pending_count++;
      end
      "DCACHE_WRITE_DATA": begin
        dcache_write_data_count++;
      end
      "DCACHE_WRITE_RSP": begin
        dcache_write_rsp_count++;
        if (txn.error) axi_b_err_observed_count++;
        if (dcache_write_addr_pending_count > 0) dcache_write_addr_pending_count--;
      end
      default: ;
    endcase
  endfunction

  function void write_event(cv32_l1_event_txn txn);
    case (txn.event_kind)
      "DOMINO_FIRE":               domino_fire_observed_count++;
      "DOMINO_PORT1_PREFETCH_REQ": domino_pf_req_observed_count++;
      "ICACHE_INSTR_ERR":          ic_instr_err_observed_count++;
      "DCACHE_DATA_ERR":           dc_data_err_observed_count++;
      "ICACHE_FLUSH_ACK":          ic_flush_ack_observed_count++;
      default: ;
    endcase
  endfunction

  function bit scoreboard_passed();
    return saw_done &&
           saw_pass &&
           !saw_timeout &&
           !saw_critical_xz &&
           !saw_counter_error &&
           (strict_error_count == 0) &&
           (data_mismatch_count == 0);
  endfunction

  function void report_final();
    if (final_checks_done) return;
    final_checks_done = 1'b1;

    if (cfg.sys_vif.done)             saw_done        = 1'b1;
    if (cfg.sys_vif.pass)             saw_pass        = 1'b1;
    if (cfg.sys_vif.timeout_seen)     saw_timeout     = 1'b1;
    if (cfg.sys_vif.critical_xz_seen) saw_critical_xz = 1'b1;

    if (!saw_done)        strict_error("Program completion flag (done) was not observed");
    if (!saw_pass)        strict_error($sformatf("Completion/Signature check failed: sig=0x%08x fail=0x%08x mmio_done=0x%08x",
                                                 cfg.sys_vif.mb_signature, cfg.sys_vif.mb_fail_code, cfg.sys_vif.mmio_done_word));
    if (saw_timeout)      strict_error("Simulation watchdog timeout observed");
    if (saw_critical_xz)  strict_error("Critical X/Z observed on system control signals");

    `uvm_info("SCOREBOARD", $sformatf(
      "[UVM][SCOREBOARD][CORE] ifetch_req=%0d ifetch_rsp=%0d load_req=%0d load_rsp=%0d store_req=%0d store_rsp=%0d load_cmp=%0d mismatch=%0d",
      instr_accept_count, instr_rsp_count, load_accept_count, load_rsp_count,
      store_accept_count, store_rsp_count, load_data_compare_count, data_mismatch_count
    ), UVM_LOW)

    `uvm_info("SCOREBOARD", $sformatf(
      "[UVM][SCOREBOARD][MEM] ic_ar=%0d ic_rlast=%0d dc_ar=%0d dc_rlast=%0d dc_aw=%0d dc_w=%0d dc_b=%0d domino_fire=%0d pf_req=%0d r_err=%0d b_err=%0d",
      icache_read_req_count, icache_read_rsp_last_count, dcache_read_req_count, dcache_read_rsp_last_count,
      dcache_write_addr_count, dcache_write_data_count, dcache_write_rsp_count,
      domino_fire_observed_count, domino_pf_req_observed_count,
      axi_r_err_observed_count, axi_b_err_observed_count
    ), UVM_LOW)

    `uvm_info("SCOREBOARD", $sformatf(
      "[UVM][SCOREBOARD][SUMMARY] status=%s strict_errors=%0d warnings=%0d sig=0x%08x",
      scoreboard_passed() ? "PASS" : "FAIL",
      strict_error_count, scoreboard_warning_count, cfg.sys_vif.mb_signature
    ), UVM_LOW)
  endfunction
endclass : cv32_l1_scoreboard
