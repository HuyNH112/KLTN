// =============================================================================
// cv32_l1_mem_monitor.sv
// 64-bit AXI4 Full L2 Bus Monitor (Tracks I$ ID=5'b10000 & D$ ID=5'b0xxxx)
// =============================================================================

class cv32_l1_mem_monitor extends uvm_component;
  `uvm_component_utils(cv32_l1_mem_monitor)

  cv32_l1_config cfg;
  uvm_analysis_port#(cv32_l1_mem_txn) mem_ap;

  // Per-ID beat address tracking for 64-bit AXI4 bursts
  logic [31:0] ar_base_addr_q[32][$];
  int unsigned ar_beat_idx_q[32][$];
  logic [31:0] aw_base_addr_q[$];
  int unsigned aw_beat_idx;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    mem_ap = new("mem_ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cv32_l1_config)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("NO_CFG", "cv32_l1_config not found")
    end
  endfunction

  function void emit_mem_txn(
    string       channel,
    logic [31:0] addr,
    logic [63:0] data,
    logic [7:0]  be,
    logic [4:0]  id,
    logic [7:0]  len,
    logic [1:0]  resp,
    bit          last,
    bit          error
  );
    cv32_l1_mem_txn txn;
    txn         = cv32_l1_mem_txn::type_id::create("txn");
    txn.cycle   = cfg.perf_vif.cycle_count;
    txn.channel = channel;
    txn.addr    = addr;
    txn.data    = data;
    txn.be      = be;
    txn.id      = id;
    txn.len     = len;
    txn.size    = 3'b011;
    txn.burst   = 2'b01;
    txn.cache   = 4'b0;
    txn.prot    = 3'b0;
    txn.resp    = resp;
    txn.last    = last;
    txn.error   = error;
    mem_ap.write(txn);
    `uvm_info("MEMMON", txn.convert2string(), UVM_DEBUG)
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(posedge cfg.sys_vif.clk);
      if (!cfg.sys_vif.rst_n) begin
        for (int i = 0; i < 32; i++) begin
          ar_base_addr_q[i].delete();
          ar_beat_idx_q[i].delete();
        end
        aw_base_addr_q.delete();
        aw_beat_idx = 0;
        continue;
      end

      // 1. AXI4 Read Address Handshake (AR)
      if (cfg.mem_vif.axi_arvalid && cfg.mem_vif.axi_arready) begin
        logic [4:0] id;
        id = cfg.mem_vif.axi_arid;
        ar_base_addr_q[id].push_back(cfg.mem_vif.axi_araddr);
        ar_beat_idx_q[id].push_back(0);

        if (id[4]) begin
          emit_mem_txn("ICACHE_READ_REQ", cfg.mem_vif.axi_araddr, '0, '0,
                       id, cfg.mem_vif.axi_arlen, 2'b00, 1'b0, 1'b0);
        end else begin
          emit_mem_txn("DCACHE_READ_REQ", cfg.mem_vif.axi_araddr, '0, '0,
                       id, cfg.mem_vif.axi_arlen, 2'b00, 1'b0, 1'b0);
        end
      end

      // 2. AXI4 Read Data Handshake (R)
      if (cfg.mem_vif.axi_rvalid && cfg.mem_vif.axi_rready) begin
        logic [4:0]  id;
        logic [31:0] beat_addr;
        id = cfg.mem_vif.axi_rid;
        if (ar_base_addr_q[id].size() > 0) begin
          beat_addr = ar_base_addr_q[id][0] + (ar_beat_idx_q[id][0] * 8);
          ar_beat_idx_q[id][0]++;
          if (cfg.mem_vif.axi_rlast) begin
            void'(ar_base_addr_q[id].pop_front());
            void'(ar_beat_idx_q[id].pop_front());
          end
        end else begin
          beat_addr = '0;
        end

        if (id[4]) begin
          emit_mem_txn("ICACHE_READ_RSP", beat_addr, cfg.mem_vif.axi_rdata, 8'hFF,
                       id, 8'd0, cfg.mem_vif.axi_rresp, cfg.mem_vif.axi_rlast,
                       cfg.mem_vif.axi_rresp[1]);
        end else begin
          emit_mem_txn("DCACHE_READ_RSP", beat_addr, cfg.mem_vif.axi_rdata, 8'hFF,
                       id, 8'd0, cfg.mem_vif.axi_rresp, cfg.mem_vif.axi_rlast,
                       cfg.mem_vif.axi_rresp[1]);
        end
      end

      // 3. AXI4 Write Address Handshake (AW)
      if (cfg.mem_vif.axi_awvalid && cfg.mem_vif.axi_awready) begin
        aw_base_addr_q.push_back(cfg.mem_vif.axi_awaddr);
        emit_mem_txn("DCACHE_WRITE_ADDR", cfg.mem_vif.axi_awaddr, '0, '0,
                     cfg.mem_vif.axi_awid, cfg.mem_vif.axi_awlen, 2'b00, 1'b0, 1'b0);
      end

      // 4. AXI4 Write Data Handshake (W)
      if (cfg.mem_vif.axi_wvalid && cfg.mem_vif.axi_wready) begin
        logic [31:0] w_addr;
        if (aw_base_addr_q.size() > 0) begin
          w_addr = aw_base_addr_q[0] + (aw_beat_idx * 8);
        end else begin
          w_addr = cfg.mem_vif.axi_awaddr + (aw_beat_idx * 8);
        end
        emit_mem_txn("DCACHE_WRITE_DATA", w_addr, cfg.mem_vif.axi_wdata, cfg.mem_vif.axi_wstrb,
                     5'd0, 8'd0, 2'b00, cfg.mem_vif.axi_wlast, 1'b0);
        if (cfg.mem_vif.axi_wlast) begin
          aw_beat_idx = 0;
          if (aw_base_addr_q.size() > 0) begin
            void'(aw_base_addr_q.pop_front());
          end
        end else begin
          aw_beat_idx++;
        end
      end

      // 5. AXI4 Write Response Handshake (B)
      if (cfg.mem_vif.axi_bvalid && cfg.mem_vif.axi_bready) begin
        emit_mem_txn("DCACHE_WRITE_RSP", '0, '0, '0,
                     cfg.mem_vif.axi_bid, 8'd0, cfg.mem_vif.axi_bresp,
                     1'b1, cfg.mem_vif.axi_bresp[1]);
      end
    end
  endtask
endclass : cv32_l1_mem_monitor
