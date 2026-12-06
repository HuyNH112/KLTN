// =============================================================================
// cv32_l1_perf_collector.sv
// Phase U3: Hit/Miss Rate, measured + analytic AMAT, refill latency and
// Domino Prefetcher Accuracy / Timeliness collector. Writes P5 summary CSV and
// AMAT.log automatically in report_phase.
//
// Definitions (cycles):
//  - Measured data latency  = OBI grant -> data_rvalid, in-order paired.
//  - Measured AMAT_data     = average load latency (includes prefetch benefit).
//  - Analytic AMAT          = 1 (assumed hit time) + miss_rate x avg refill latency.
//  - Domino pred accuracy   = predicted lines later demanded / unique predicted lines.
//  - Domino fetch accuracy  = (timely + late) / predicted lines that got an AXI AR.
//  - Timely: refill completed before demand; Late: AR issued but refill unfinished
//            at demand; Filtered: demanded but no AXI AR before demand
//            (already resident / dropped by bridge filter).
// =============================================================================

class cv32_l1_perf_collector extends uvm_component;
  `uvm_component_utils(cv32_l1_perf_collector)

  typedef logic [31:0] addr_t;

  cv32_l1_config cfg;
  uvm_analysis_imp_sys#(cv32_l1_sys_txn, cv32_l1_perf_collector)     sys_export;
  uvm_analysis_imp_core#(cv32_l1_core_txn, cv32_l1_perf_collector)   core_export;
  uvm_analysis_imp_mem#(cv32_l1_mem_txn, cv32_l1_perf_collector)     mem_export;
  uvm_analysis_imp_event#(cv32_l1_event_txn, cv32_l1_perf_collector) event_export;

  // Raw observed counters
  int unsigned observed_core_ifetch, observed_core_load, observed_core_store;
  int unsigned observed_mem_ic_ar, observed_mem_dc_ar, observed_mem_dc_aw;
  int unsigned observed_domino_fire, observed_domino_pf_req;
  int unsigned p5_start_cycle;

  // Execution window
  bit          fetch_seen, done_seen;
  int unsigned fetch_cycle, done_cycle;

  // In-order OBI latency pairing
  int unsigned if_acc_q[$];
  int unsigned dat_acc_q[$];
  bit          dat_is_store_q[$];

  longint unsigned if_lat_sum, ld_lat_sum, st_lat_sum;
  int unsigned     if_lat_cnt, ld_lat_cnt, st_lat_cnt;
  int unsigned     if_lat_max, ld_lat_max, st_lat_max;

  // AXI refill latency (per-ID outstanding queues)
  int unsigned ar_cycle_q[32][$];
  addr_t       ar_line_q [32][$];
  longint unsigned ic_ref_sum, dc_ref_sum;
  int unsigned     ic_ref_cnt, dc_ref_cnt, ic_ref_max, dc_ref_max;

  // Domino prediction tracker (keyed by 64B line index = addr >> 6)
  bit          pf_pending  [addr_t];
  bit          pf_ar_seen  [addr_t];
  bit          pf_fill_done[addr_t];
  int unsigned pf_ar_cycle [addr_t];
  int unsigned pf_fill_cycle[addr_t];
  int unsigned pf_issued, pf_duplicate, pf_fetched;
  int unsigned pf_timely, pf_late, pf_filtered_used;

  // Derived metrics
  real ic_hit_rate, dc_hit_rate, ic_miss_rate, dc_miss_rate;
  real if_lat_avg, ld_lat_avg, st_lat_avg, ic_ref_avg, dc_ref_avg;
  real amat_instr_meas, amat_data_meas, amat_instr_model, amat_data_model;
  real pf_pred_accuracy, pf_fetch_accuracy, pf_timely_ratio;
  int unsigned exec_cycles, pf_unused_pending;
  bit metrics_valid;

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

  function automatic real ratio(longint unsigned n, longint unsigned d);
    if (d == 0) return 0.0;
    return $itor(n) / $itor(d);
  endfunction

  // ---------------------------------------------------------------------------
  // write_sys: execution window & reset handling
  // ---------------------------------------------------------------------------
  function void write_sys(cv32_l1_sys_txn txn);
    if (txn.event_kind == "RESET_ASSERT") begin
      fetch_seen = 1'b0; done_seen = 1'b0;
      if_acc_q.delete(); dat_acc_q.delete(); dat_is_store_q.delete();
      for (int i = 0; i < 32; i++) begin
        ar_cycle_q[i].delete();
        ar_line_q[i].delete();
      end
    end
    if (txn.event_kind == "FETCH_ENABLE_ASSERT" && !fetch_seen) begin
      fetch_seen  = 1'b1;
      fetch_cycle = txn.cycle;
    end
    if (txn.event_kind == "DONE_ASSERT") begin
      done_seen  = 1'b1;
      done_cycle = txn.cycle;
    end
  endfunction

  // ---------------------------------------------------------------------------
  // Domino demand classification
  // ---------------------------------------------------------------------------
  function void classify_demand(addr_t addr, int unsigned cyc);
    addr_t line = addr >> 6;
    if (!pf_pending.exists(line)) return;

    if (pf_fill_done.exists(line) && pf_fill_done[line] && (pf_fill_cycle[line] <= cyc)) begin
      pf_timely++;
    end else if (pf_ar_seen.exists(line) && pf_ar_seen[line] && (pf_ar_cycle[line] < cyc)) begin
      pf_late++;
    end else begin
      pf_filtered_used++;
    end
    pf_pending.delete(line);
    pf_ar_seen.delete(line);
    pf_fill_done.delete(line);
    pf_ar_cycle.delete(line);
    pf_fill_cycle.delete(line);
  endfunction

  function void write_core(cv32_l1_core_txn txn);
    int unsigned lat;
    case (txn.op)
      "IFETCH_ACCEPT": begin
        observed_core_ifetch++;
        if_acc_q.push_back(txn.cycle);
      end
      "IFETCH_RSP": begin
        if (if_acc_q.size() > 0) begin
          lat = txn.cycle - if_acc_q.pop_front();
          if_lat_sum += lat; if_lat_cnt++;
          if (lat > if_lat_max) if_lat_max = lat;
        end
      end
      "LOAD_ACCEPT": begin
        observed_core_load++;
        dat_acc_q.push_back(txn.cycle);
        dat_is_store_q.push_back(1'b0);
        classify_demand(txn.addr, txn.cycle);
      end
      "STORE_ACCEPT": begin
        observed_core_store++;
        dat_acc_q.push_back(txn.cycle);
        dat_is_store_q.push_back(1'b1);
        classify_demand(txn.addr, txn.cycle);
      end
      "LOAD_RSP", "STORE_RSP": begin
        if (dat_acc_q.size() > 0) begin
          bit is_st = dat_is_store_q.pop_front();
          lat = txn.cycle - dat_acc_q.pop_front();
          if (is_st) begin
            st_lat_sum += lat; st_lat_cnt++;
            if (lat > st_lat_max) st_lat_max = lat;
          end else begin
            ld_lat_sum += lat; ld_lat_cnt++;
            if (lat > ld_lat_max) ld_lat_max = lat;
          end
        end
      end
      default: ;
    endcase
  endfunction

  function void write_mem(cv32_l1_mem_txn txn);
    int unsigned idx;
    int unsigned lat;
    addr_t       line;
    idx = txn.id;

    case (txn.channel)
      "ICACHE_READ_REQ": begin
        observed_mem_ic_ar++;
        ar_cycle_q[idx].push_back(txn.cycle);
        ar_line_q[idx].push_back(txn.addr >> 6);
      end
      "DCACHE_READ_REQ": begin
        observed_mem_dc_ar++;
        line = txn.addr >> 6;
        ar_cycle_q[idx].push_back(txn.cycle);
        ar_line_q[idx].push_back(line);
        if (pf_pending.exists(line) && !pf_ar_seen[line]) begin
          pf_ar_seen[line]  = 1'b1;
          pf_ar_cycle[line] = txn.cycle;
          pf_fetched++;
        end
      end
      "ICACHE_READ_RSP": begin
        if (txn.last && ar_cycle_q[idx].size() > 0) begin
          lat = txn.cycle - ar_cycle_q[idx].pop_front();
          void'(ar_line_q[idx].pop_front());
          ic_ref_sum += lat; ic_ref_cnt++;
          if (lat > ic_ref_max) ic_ref_max = lat;
        end
      end
      "DCACHE_READ_RSP": begin
        if (txn.last && ar_cycle_q[idx].size() > 0) begin
          lat  = txn.cycle - ar_cycle_q[idx].pop_front();
          line = ar_line_q[idx].pop_front();
          dc_ref_sum += lat; dc_ref_cnt++;
          if (lat > dc_ref_max) dc_ref_max = lat;
          if (pf_pending.exists(line) && pf_ar_seen.exists(line) && pf_ar_seen[line] &&
              !(pf_fill_done.exists(line) && pf_fill_done[line])) begin
            pf_fill_done[line]  = 1'b1;
            pf_fill_cycle[line] = txn.cycle;
          end
        end
      end
      "DCACHE_WRITE_ADDR": observed_mem_dc_aw++;
      default: ;
    endcase
  endfunction

  function void write_event(cv32_l1_event_txn txn);
    addr_t line;
    if (txn.event_kind == "DOMINO_FIRE") begin
      observed_domino_fire++;
      if (txn.addr != 32'h0) begin
        line = txn.addr >> 6;
        if (pf_pending.exists(line)) begin
          pf_duplicate++;
        end else begin
          pf_pending[line]   = 1'b1;
          pf_ar_seen[line]   = 1'b0;
          pf_fill_done[line] = 1'b0;
          pf_issued++;
        end
      end
    end
    if (txn.event_kind == "DOMINO_PORT1_PREFETCH_REQ") observed_domino_pf_req++;
  endfunction

  function void p5_start_measurement(string tag = "");
    p5_start_cycle = cfg.perf_vif.cycle_count;
    `uvm_info("PERFCOL", $sformatf("Started performance measurement (%s) at cycle=%0d", tag, p5_start_cycle), UVM_LOW)
  endfunction

  // ---------------------------------------------------------------------------
  // Metric computation (idempotent)
  // ---------------------------------------------------------------------------
  function void compute_metrics();
    longint unsigned ic_acc, dc_acc, dc_miss, pf_used;

    ic_acc  = cfg.perf_vif.icache_hit_count + cfg.perf_vif.icache_miss_count;
    dc_acc  = cfg.perf_vif.core_load_count + cfg.perf_vif.core_store_count;
    dc_miss = cfg.perf_vif.read_miss_count + cfg.perf_vif.write_miss_count;
    if (dc_miss > dc_acc) dc_miss = dc_acc;

    ic_hit_rate  = ratio(cfg.perf_vif.icache_hit_count, ic_acc);
    ic_miss_rate = (ic_acc == 0) ? 0.0 : 1.0 - ic_hit_rate;
    dc_miss_rate = ratio(dc_miss, dc_acc);
    dc_hit_rate  = (dc_acc == 0) ? 0.0 : 1.0 - dc_miss_rate;

    if_lat_avg = ratio(if_lat_sum, if_lat_cnt);
    ld_lat_avg = ratio(ld_lat_sum, ld_lat_cnt);
    st_lat_avg = ratio(st_lat_sum, st_lat_cnt);
    ic_ref_avg = ratio(ic_ref_sum, ic_ref_cnt);
    dc_ref_avg = ratio(dc_ref_sum, dc_ref_cnt);

    amat_instr_meas  = if_lat_avg;
    amat_data_meas   = ld_lat_avg;
    amat_instr_model = 1.0 + ic_miss_rate * ic_ref_avg;
    amat_data_model  = 1.0 + dc_miss_rate * dc_ref_avg;

    pf_unused_pending = pf_pending.num();
    pf_used           = pf_timely + pf_late + pf_filtered_used;
    pf_pred_accuracy  = ratio(pf_used, pf_issued);
    pf_fetch_accuracy = ratio(pf_timely + pf_late, pf_fetched);
    pf_timely_ratio   = ratio(pf_timely, pf_timely + pf_late);

    if (done_seen && fetch_seen && done_cycle >= fetch_cycle) exec_cycles = done_cycle - fetch_cycle;
    else                                                      exec_cycles = cfg.perf_vif.cycle_count;
    metrics_valid = 1'b1;
  endfunction

  // ---------------------------------------------------------------------------
  // Reports
  // ---------------------------------------------------------------------------
  function void write_phase1_csv(string test_name, string status);
    int fd;
    fd = $fopen(cfg.perf_csv_file, "w");
    if (fd == 0) begin
      `uvm_warning("PERFCOL", $sformatf("Could not open perf CSV file: %s", cfg.perf_csv_file))
      return;
    end
    $fwrite(fd, "test_name,status,cycles,instr_req,ic_hit,ic_miss,load_req,store_req,dc_rd_miss,dc_wr_miss,domino_fire,dc_pf_req,axi_ar_ic,axi_ar_dc,axi_aw_wb8,signature\n");
    $fwrite(fd, "%s,%s,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,0x%08x\n",
            test_name, status,
            cfg.perf_vif.cycle_count,
            cfg.perf_vif.instr_access_count,
            cfg.perf_vif.icache_hit_count,
            cfg.perf_vif.icache_miss_count,
            cfg.perf_vif.core_load_count,
            cfg.perf_vif.core_store_count,
            cfg.perf_vif.read_miss_count,
            cfg.perf_vif.write_miss_count,
            cfg.perf_vif.domino_fire_count,
            cfg.perf_vif.dcache_prefetch_req_count,
            cfg.perf_vif.axi_ar_ic_count,
            cfg.perf_vif.axi_ar_dc_count,
            cfg.perf_vif.axi_aw_wb8_count,
            cfg.sys_vif.mb_signature);
    $fclose(fd);
  endfunction

  function void write_transaction_csv(
    string       test_name,
    string       status,
    int unsigned strict_errors,
    int unsigned warnings
  );
    int fd;
    fd = $fopen(cfg.transaction_csv_file, "w");
    if (fd == 0) begin
      `uvm_warning("PERFCOL", $sformatf("Could not open transaction CSV file: %s", cfg.transaction_csv_file))
      return;
    end
    $fwrite(fd, "test_name,status,strict_errors,warnings,obs_ifetch,obs_load,obs_store,obs_ic_ar,obs_dc_ar,obs_dc_aw,obs_domino_fire,obs_domino_pf_req\n");
    $fwrite(fd, "%s,%s,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d\n",
            test_name, status, strict_errors, warnings,
            observed_core_ifetch, observed_core_load, observed_core_store,
            observed_mem_ic_ar, observed_mem_dc_ar, observed_mem_dc_aw,
            observed_domino_fire, observed_domino_pf_req);
    $fclose(fd);
  endfunction

  function void write_p5_summary_csv();
    int fd;
    fd = $fopen(cfg.p5_summary_csv_file, "w");
    if (fd == 0) begin
      `uvm_warning("PERFCOL", $sformatf("Cannot open P5 summary CSV: %s", cfg.p5_summary_csv_file))
      return;
    end
    $fwrite(fd, "bench,prefetch_en,default_wb,exec_cycles,ifetch,ic_hit,ic_miss,ic_hit_rate,loads,stores,dc_rd_miss,dc_wr_miss,dc_hit_rate,");
    $fwrite(fd, "if_lat_avg,ld_lat_avg,st_lat_avg,ic_refill_lat_avg,dc_refill_lat_avg,amat_instr_meas,amat_data_meas,amat_instr_model,amat_data_model,");
    $fwrite(fd, "domino_fire,port1_pf_req,pf_issued,pf_duplicate,pf_fetched,pf_timely,pf_late,pf_filtered_used,pf_unused_pending,pf_pred_accuracy,pf_fetch_accuracy,pf_timely_ratio,");
    $fwrite(fd, "axi_ar_ic,axi_ar_dc,axi_aw_wb8,r_beats,l2_arb_contention\n");
    $fwrite(fd, "%s,%0d,%0d,%0d,%0d,%0d,%0d,%0.4f,%0d,%0d,%0d,%0d,%0.4f,",
            cfg.bench_name, cfg.cfg_prefetch_en, cfg.cfg_default_wb, exec_cycles,
            cfg.perf_vif.instr_access_count,
            cfg.perf_vif.icache_hit_count, cfg.perf_vif.icache_miss_count, ic_hit_rate,
            cfg.perf_vif.core_load_count, cfg.perf_vif.core_store_count,
            cfg.perf_vif.read_miss_count, cfg.perf_vif.write_miss_count, dc_hit_rate);
    $fwrite(fd, "%0.3f,%0.3f,%0.3f,%0.3f,%0.3f,%0.3f,%0.3f,%0.3f,%0.3f,",
            if_lat_avg, ld_lat_avg, st_lat_avg, ic_ref_avg, dc_ref_avg,
            amat_instr_meas, amat_data_meas, amat_instr_model, amat_data_model);
    $fwrite(fd, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0.4f,%0.4f,%0.4f,",
            cfg.perf_vif.domino_fire_count, cfg.perf_vif.dcache_prefetch_req_count,
            pf_issued, pf_duplicate, pf_fetched, pf_timely, pf_late, pf_filtered_used,
            pf_unused_pending, pf_pred_accuracy, pf_fetch_accuracy, pf_timely_ratio);
    $fwrite(fd, "%0d,%0d,%0d,%0d,%0d\n",
            cfg.perf_vif.axi_ar_ic_count, cfg.perf_vif.axi_ar_dc_count,
            cfg.perf_vif.axi_aw_wb8_count, cfg.perf_vif.axi_r_beat_count,
            cfg.perf_vif.l2_arb_contention_count);
    $fclose(fd);
  endfunction

  function void write_amat_log();
    int fd;
    fd = $fopen(cfg.amat_log_file, "w");
    if (fd == 0) begin
      `uvm_warning("PERFCOL", $sformatf("Cannot open AMAT log: %s", cfg.amat_log_file))
      return;
    end
    $fwrite(fd, "AMAT / Performance Report  bench=%s prefetch_en=%0b default_wb=%0b\n",
            cfg.bench_name, cfg.cfg_prefetch_en, cfg.cfg_default_wb);
    $fwrite(fd, "Execution window: fetch_cycle=%0d done_cycle=%0d exec_cycles=%0d\n",
            fetch_cycle, done_cycle, exec_cycles);
    $fwrite(fd, "[ICache] hit=%0d miss=%0d hit_rate=%0.2f%% avg_refill_lat=%0.2f max=%0d\n",
            cfg.perf_vif.icache_hit_count, cfg.perf_vif.icache_miss_count,
            100.0*ic_hit_rate, ic_ref_avg, ic_ref_max);
    $fwrite(fd, "[DCache] loads=%0d stores=%0d rd_miss=%0d wr_miss=%0d hit_rate=%0.2f%% avg_refill_lat=%0.2f max=%0d\n",
            cfg.perf_vif.core_load_count, cfg.perf_vif.core_store_count,
            cfg.perf_vif.read_miss_count, cfg.perf_vif.write_miss_count,
            100.0*dc_hit_rate, dc_ref_avg, dc_ref_max);
    $fwrite(fd, "[Latency OBI grant->rvalid] ifetch_avg=%0.3f (max %0d) load_avg=%0.3f (max %0d) store_avg=%0.3f (max %0d)\n",
            if_lat_avg, if_lat_max, ld_lat_avg, ld_lat_max, st_lat_avg, st_lat_max);
    $fwrite(fd, "[AMAT measured] instr=%0.3f cycles data(load)=%0.3f cycles\n", amat_instr_meas, amat_data_meas);
    $fwrite(fd, "[AMAT analytic] instr=%0.3f data=%0.3f cycles (hit_time=1 + miss_rate x avg_refill_lat)\n",
            amat_instr_model, amat_data_model);
    $fwrite(fd, "[Domino] fire=%0d port1_req=%0d predicted_lines=%0d duplicate=%0d fetched=%0d timely=%0d late=%0d filtered_used=%0d unused_pending=%0d\n",
            cfg.perf_vif.domino_fire_count, cfg.perf_vif.dcache_prefetch_req_count,
            pf_issued, pf_duplicate, pf_fetched, pf_timely, pf_late, pf_filtered_used, pf_unused_pending);
    $fwrite(fd, "[Domino] pred_accuracy=%0.2f%% fetch_accuracy=%0.2f%% timely_ratio=%0.2f%%\n",
            100.0*pf_pred_accuracy, 100.0*pf_fetch_accuracy, 100.0*pf_timely_ratio);
    $fclose(fd);
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    compute_metrics();
    write_p5_summary_csv();
    write_amat_log();
    `uvm_info("PERFCOL", $sformatf(
      "[UVM][PERF][SUMMARY] exec_cycles=%0d ic_hit=%0.2f%% dc_hit=%0.2f%% amat_data_meas=%0.3f amat_data_model=%0.3f pf_pred_acc=%0.2f%% pf_timely=%0d pf_late=%0d pf_filtered=%0d",
      exec_cycles, 100.0*ic_hit_rate, 100.0*dc_hit_rate, amat_data_meas, amat_data_model,
      100.0*pf_pred_accuracy, pf_timely, pf_late, pf_filtered_used), UVM_LOW)
  endfunction
endclass : cv32_l1_perf_collector
