// =============================================================================
// cv32_l1_ctrl_agent.sv
// Active UVM Control Agent (Sequencer + Driver + Agent) for Sidebands & AXI4 Stress
// Drives cv32_l1_sys_if and cv32_l1_mem_if deterministically without rand
// =============================================================================

typedef uvm_sequencer#(cv32_l1_ctrl_txn) cv32_l1_ctrl_sequencer;

class cv32_l1_ctrl_driver extends uvm_driver#(cv32_l1_ctrl_txn);
  `uvm_component_utils(cv32_l1_ctrl_driver)

  cv32_l1_config cfg;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cv32_l1_config)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("NO_CFG", "cv32_l1_config not found in cv32_l1_ctrl_driver")
    end
  endfunction

  task wait_mmio_cmd(input logic [31:0] exp_cmd, input int unsigned max_wait = 150000);
    int unsigned cyc = 0;
    while (cfg.sys_vif.mmio_cmd_word != exp_cmd) begin
      @(posedge cfg.sys_vif.clk);
      cyc++;
      if (cyc > max_wait) begin
        cfg.sys_vif.timeout_seen = 1'b1;
        `uvm_fatal("CTRL_DRV_TIMEOUT", $sformatf(
          "Timed out waiting for MMIO cmd=0x%08x (current=0x%08x) after %0d cycles",
          exp_cmd, cfg.sys_vif.mmio_cmd_word, cyc
        ))
      end
    end
  endtask

  task set_mmio_ack(input logic [31:0] ack_val);
    cfg.sys_vif.mmio_ack_write_val = ack_val;
    cfg.sys_vif.mmio_ack_write_en  = 1'b1;
    @(posedge cfg.sys_vif.clk);
    cfg.sys_vif.mmio_ack_write_en  = 1'b0;
  endtask

  task flush_wbuf_sync();
    @(posedge cfg.sys_vif.clk);
    cfg.sys_vif.dc_wbuf_flush = 1'b1;
    @(posedge cfg.sys_vif.clk);
    while (!cfg.sys_vif.dc_wbuf_empty || cfg.mem_vif.axi_bvalid) begin
      @(posedge cfg.sys_vif.clk);
    end
    repeat (4) @(posedge cfg.sys_vif.clk);
    cfg.sys_vif.dc_wbuf_flush = 1'b0;
  endtask

  task drive_ctrl_txn(cv32_l1_ctrl_txn req);
    int unsigned cyc;
    `uvm_info("CTRL_DRV", req.convert2string(), UVM_HIGH)

    case (req.op)
      CTRL_NOP: begin
        repeat (req.hold_cycles) @(posedge cfg.sys_vif.clk);
      end

      CTRL_WAIT_MMIO_CMD: begin
        wait_mmio_cmd(req.cmd_val, cfg.max_cycles);
      end

      CTRL_SET_MMIO_ACK: begin
        set_mmio_ack(req.cmd_val);
      end

      CTRL_SET_UNCACHEABLE: begin
        cfg.sys_vif.ext_uncacheable = req.uncacheable;
        @(posedge cfg.sys_vif.clk);
      end

      CTRL_SET_POLICY: begin
        cfg.sys_vif.cfg_prefetch_en = req.prefetch_en;
        cfg.sys_vif.cfg_default_wb  = req.default_wb;
        @(posedge cfg.sys_vif.clk);
      end

      CTRL_WBUF_FLUSH_SYNC: begin
        flush_wbuf_sync();
      end

      CTRL_IC_FLUSH_IDLE: begin
        cyc = 0;
        while (cfg.sys_vif.icache_fsm_state != 3'd0) begin
          @(posedge cfg.sys_vif.clk);
          cyc++;
          if (cyc > 20000) `uvm_fatal("CTRL_DRV", "Timed out waiting for ICache IDLE state")
        end
        cfg.sys_vif.ic_flush_req = 1'b1;
        do @(posedge cfg.sys_vif.clk); while (!cfg.sys_vif.ic_flush_ack);
        cfg.sys_vif.ic_flush_req = 1'b0;
        @(posedge cfg.sys_vif.clk);
      end

      CTRL_IC_FLUSH_MID_REFILL: begin
        cyc = 0;
        while (cfg.sys_vif.icache_fsm_state != 3'd3) begin
          @(posedge cfg.sys_vif.clk);
          cyc++;
          if (cyc > 20000) `uvm_fatal("CTRL_DRV", "Timed out waiting for ICache REFILL state")
        end
        cfg.sys_vif.ic_flush_req = 1'b1;
        do @(posedge cfg.sys_vif.clk); while (!cfg.sys_vif.ic_flush_ack);
        cfg.sys_vif.ic_flush_req = 1'b0;
        @(posedge cfg.sys_vif.clk);
      end

      CTRL_RAM_PATCH_WORD32: begin
        cfg.sys_vif.ram_patch_addr  = req.target_addr;
        cfg.sys_vif.ram_patch_wdata = req.wdata;
        cfg.sys_vif.ram_patch_en    = 1'b1;
        @(posedge cfg.sys_vif.clk);
        cfg.sys_vif.ram_patch_en    = 1'b0;
      end

      CTRL_IRQ_WFI_WAKE: begin
        cyc = 0;
        while (!cfg.sys_vif.core_sleep) begin
          @(posedge cfg.sys_vif.clk);
          cyc++;
          if (cyc > 20000) `uvm_fatal("CTRL_DRV", "Timed out waiting for core_sleep==1")
        end
        repeat (5) begin
          @(posedge cfg.sys_vif.clk);
          if (!cfg.sys_vif.core_sleep)
            `uvm_error("CTRL_DRV", "Spurious core_sleep drop before IRQ assertion")
        end
        cfg.sys_vif.irq[req.irq_line] = 1'b1;
        do @(posedge cfg.sys_vif.clk); while (!cfg.sys_vif.irq_ack);
        if (cfg.sys_vif.irq_id != 5'(req.irq_line)) begin
          `uvm_error("CTRL_DRV", $sformatf("Expected irq_id=%0d, got %0d", req.irq_line, cfg.sys_vif.irq_id))
        end
        cfg.sys_vif.irq = 32'h0;
        repeat (4) @(posedge cfg.sys_vif.clk);
      end

      CTRL_IRQ_ON_DATA_ADDR: begin
        cyc = 0;
        while (!(cfg.core_vif.data_req && (cfg.core_vif.data_addr == req.target_addr))) begin
          @(posedge cfg.sys_vif.clk);
          cyc++;
          if (cyc > 20000) `uvm_fatal("CTRL_DRV", "Timed out waiting for target data_addr before IRQ")
        end
        @(posedge cfg.sys_vif.clk);
        cfg.sys_vif.irq[req.irq_line] = 1'b1;
        do @(posedge cfg.sys_vif.clk); while (!cfg.sys_vif.irq_ack);
        if (cfg.sys_vif.irq_id != 5'(req.irq_line)) begin
          `uvm_error("CTRL_DRV", $sformatf("Expected irq_id=%0d, got %0d", req.irq_line, cfg.sys_vif.irq_id))
        end
        cfg.sys_vif.irq = 32'h0;
      end

      CTRL_DEBUG_HALT_RESUME: begin
        @(posedge cfg.sys_vif.clk);
        cfg.sys_vif.debug_req = 1'b1;
        do @(posedge cfg.sys_vif.clk); while (!cfg.sys_vif.debug_halted);
        if (cfg.sys_vif.debug_running) begin
          `uvm_error("CTRL_DRV", "debug_running remained 1 while debug_halted==1")
        end
        repeat (2) @(posedge cfg.sys_vif.clk);
        cfg.sys_vif.debug_req = 1'b0;
        do @(posedge cfg.sys_vif.clk); while (!(cfg.sys_vif.debug_running && !cfg.sys_vif.debug_halted));
      end

      CTRL_FETCH_ENABLE_GATE: begin
        repeat (2) @(posedge cfg.sys_vif.clk);
        cfg.sys_vif.fetch_enable = 1'b0;
        repeat (req.hold_cycles) @(posedge cfg.sys_vif.clk);
        cfg.sys_vif.fetch_enable = 1'b1;
      end

      CTRL_AXI_DELAY_PROFILE: begin
        cfg.mem_vif.cfg_ar_delay     = req.ar_delay;
        cfg.mem_vif.cfg_r_latency    = req.r_latency;
        cfg.mem_vif.cfg_r_beat_gap   = req.r_beat_gap;
        cfg.mem_vif.cfg_aw_delay     = req.aw_delay;
        cfg.mem_vif.cfg_w_delay      = req.w_delay;
        cfg.mem_vif.cfg_b_latency    = req.b_latency;
        cfg.mem_vif.cfg_interleave_r = req.interleave_r;
        cfg.mem_vif.cfg_b_reorder    = req.b_reorder;
        cfg.mem_vif.cfg_b_id0_extra  = req.b_id0_extra;
      end

      CTRL_AXI_ERR_R_CONFIG: begin
        cfg.mem_vif.cfg_err_r_en   = req.err_en;
        cfg.mem_vif.cfg_err_r_addr = req.err_addr;
        cfg.mem_vif.cfg_err_r_mask = req.err_mask;
        cfg.mem_vif.cfg_err_r_resp = req.err_resp;
      end

      CTRL_AXI_ERR_B_CONFIG: begin
        cfg.mem_vif.cfg_err_b_en   = req.err_en;
        cfg.mem_vif.cfg_err_b_addr = req.err_addr;
        cfg.mem_vif.cfg_err_b_mask = req.err_mask;
        cfg.mem_vif.cfg_err_b_resp = req.err_resp;
      end

      CTRL_MID_FLIGHT_RESET: begin
        cyc = 0;
        while (!(cfg.mem_vif.axi_arvalid || cfg.mem_vif.axi_rvalid)) begin
          @(posedge cfg.sys_vif.clk);
          cyc++;
          if (cyc > 20000) break;
        end
        cfg.sys_vif.rst_n        = 1'b0;
        cfg.sys_vif.fetch_enable = 1'b0;
        repeat (req.hold_cycles) @(posedge cfg.sys_vif.clk);
        cfg.sys_vif.rst_n        = 1'b1;
        repeat (70) @(posedge cfg.sys_vif.clk);
      end

      default: ;
    endcase
  endtask

  task run_phase(uvm_phase phase);
    forever begin
      seq_item_port.get_next_item(req);
      drive_ctrl_txn(req);
      seq_item_port.item_done();
    end
  endtask
endclass : cv32_l1_ctrl_driver

class cv32_l1_ctrl_agent extends uvm_agent;
  `uvm_component_utils(cv32_l1_ctrl_agent)

  cv32_l1_ctrl_sequencer sequencer;
  cv32_l1_ctrl_driver    driver;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    sequencer = cv32_l1_ctrl_sequencer::type_id::create("sequencer", this);
    driver    = cv32_l1_ctrl_driver::type_id::create("driver", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction
endclass : cv32_l1_ctrl_agent
