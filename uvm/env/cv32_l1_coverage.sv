// =============================================================================
// cv32_l1_coverage.sv
// Class-Based Functional Coverage Collector (No covergroup - Questa Starter Safe)
// Phase U3: ~60 bins over Core/Policy/ICache/DCache/Domino/AXI4/Control corners.
// Writes a per-run matrix CSV + summary TXT (mergeable across runs by script).
// =============================================================================

class cv32_l1_coverage extends uvm_component;
  `uvm_component_utils(cv32_l1_coverage)

  cv32_l1_config cfg;
  uvm_analysis_imp_sys#(cv32_l1_sys_txn, cv32_l1_coverage)     sys_export;
  uvm_analysis_imp_core#(cv32_l1_core_txn, cv32_l1_coverage)   core_export;
  uvm_analysis_imp_mem#(cv32_l1_mem_txn, cv32_l1_coverage)     mem_export;
  uvm_analysis_imp_event#(cv32_l1_event_txn, cv32_l1_coverage) event_export;

  // Bin registry (associative-array counters; no covergroup)
  int unsigned cov_hits[string];
  string       cov_cat[string];
  string       bin_order[$];

  // Edge-detect state for sideband sampling
  bit prev_flush_req, prev_irq_ack, prev_sleep, prev_dbg_halted;
  bit prev_ext_unc, prev_wbuf_flush, prev_fetch_gated;
  int prev_b_reorder, prev_aw_lead, prev_w_lead;
  bit seen_first_reset_release;
  bit reports_written;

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
    init_bins();
  endfunction

  function void add_bin(string name, string cat);
    cov_hits[name] = 0;
    cov_cat[name]  = cat;
    bin_order.push_back(name);
  endfunction

  function void init_bins();
    // SYS
    add_bin("SYS_RESET_DEASSERT",        "SYS");
    add_bin("SYS_MID_RESET",             "SYS");
    add_bin("SYS_FETCH_ENABLE",          "SYS");
    add_bin("SYS_DONE_PASS",             "SYS");
    // CORE (OBI)
    add_bin("CORE_IFETCH",               "CORE");
    add_bin("CORE_LOAD_WORD",            "CORE");
    add_bin("CORE_LOAD_HALF",            "CORE");
    add_bin("CORE_LOAD_BYTE",            "CORE");
    add_bin("CORE_LOAD_MISALIGNED_SPLIT","CORE");
    add_bin("CORE_STORE_WORD",           "CORE");
    add_bin("CORE_STORE_HALF",           "CORE");
    add_bin("CORE_STORE_BYTE",           "CORE");
    add_bin("CORE_STORE_MISALIGNED_SPLIT","CORE");
    add_bin("CORE_ACCESS_EVEN_WORD",     "CORE");
    add_bin("CORE_ACCESS_ODD_WORD",      "CORE");
    add_bin("CORE_UNCACHEABLE_LOAD",     "CORE");
    add_bin("CORE_UNCACHEABLE_STORE",    "CORE");
    add_bin("CORE_MMIO_WINDOW_ACCESS",   "CORE");
    // POLICY
    add_bin("POLICY_STORE_WB",           "POLICY");
    add_bin("POLICY_STORE_WT",           "POLICY");
    add_bin("POLICY_RDMISS_PF_ON",       "POLICY");
    add_bin("POLICY_RDMISS_PF_OFF",      "POLICY");
    add_bin("POLICY_EXT_UNCACHEABLE",    "POLICY");
    // ICACHE
    add_bin("ICACHE_HIT",                "ICACHE");
    add_bin("ICACHE_MISS",               "ICACHE");
    add_bin("ICACHE_REFILL_LINE_LEN7",   "ICACHE");
    add_bin("ICACHE_FLUSH_ACK",          "ICACHE");
    add_bin("ICACHE_INSTR_ERR",          "ICACHE");
    // DCACHE
    add_bin("DCACHE_READ_MISS",          "DCACHE");
    add_bin("DCACHE_WRITE_MISS",         "DCACHE");
    add_bin("DCACHE_UNCACHED_REQ",       "DCACHE");
    add_bin("DCACHE_REFILL_LINE_LEN7",   "DCACHE");
    add_bin("DCACHE_UNCACHED_AR_LEN0",   "DCACHE");
    add_bin("DCACHE_WRITEBACK_BURST8",   "DCACHE");
    add_bin("DCACHE_UNCACHED_AW_LEN0",   "DCACHE");
    add_bin("DCACHE_DIRTY_VICTIM",       "DCACHE");
    add_bin("DCACHE_DATA_ERR",           "DCACHE");
    add_bin("DCACHE_MSHR_ALLOC",         "DCACHE");
    add_bin("DCACHE_PLRU_VICTIM_SELECT", "DCACHE");
    // DOMINO
    add_bin("DOMINO_FIRE",               "DOMINO");
    add_bin("DOMINO_PORT1_PREFETCH",     "DOMINO");
    add_bin("DOMINO_MHT1_HIT",           "DOMINO");
    add_bin("DOMINO_MHT2_HIT",           "DOMINO");
    add_bin("DOMINO_MULTI_DEGREE_CHAIN", "DOMINO");
    add_bin("DOMINO_PF_BIT_HIT_TRAIN",   "DOMINO");
    // AXI4
    add_bin("AXI_R_ERR_SLVERR",          "AXI4");
    add_bin("AXI_R_ERR_DECERR",          "AXI4");
    add_bin("AXI_B_ERR_SLVERR",          "AXI4");
    add_bin("AXI_AW_BEFORE_W",           "AXI4");
    add_bin("AXI_W_BEFORE_AW",           "AXI4");
    add_bin("AXI_R_INTERLEAVE",          "AXI4");
    add_bin("AXI_B_REORDER",             "AXI4");
    add_bin("L2_ARB_CONTENTION",         "AXI4");
    // CONTROL corners
    add_bin("CTRL_IC_FLUSH_IDLE",        "CTRL");
    add_bin("CTRL_IC_FLUSH_BUSY",        "CTRL");
    add_bin("CTRL_WBUF_FLUSH",           "CTRL");
    add_bin("CTRL_WFI_SLEEP",            "CTRL");
    add_bin("CTRL_IRQ11_ACK",            "CTRL");
    add_bin("CTRL_IRQ16_ACK",            "CTRL");
    add_bin("CTRL_DEBUG_HALT",           "CTRL");
    add_bin("CTRL_FETCH_GATED",          "CTRL");
  endfunction

  function void sample_bin(string key, string cat = "EXTRA");
    if (!cov_hits.exists(key)) begin
      cov_hits[key] = 0;
      cov_cat[key]  = cat;
      bin_order.push_back(key);
    end
    cov_hits[key]++;
  endfunction

  function string size_of(logic [3:0] be);
    case (be)
      4'b0001, 4'b0010, 4'b0100, 4'b1000: return "BYTE";
      4'b0011, 4'b1100:                   return "HALF";
      4'b1111:                            return "WORD";
      default:                            return "SPLIT";
    endcase
  endfunction

  // ---------------------------------------------------------------------------
  // Analysis write methods
  // ---------------------------------------------------------------------------
  function void write_sys(cv32_l1_sys_txn txn);
    if (txn.event_kind == "RESET_DEASSERT")      sample_bin("SYS_RESET_DEASSERT");
    if (txn.event_kind == "RESET_ASSERT")        sample_bin("SYS_MID_RESET");
    if (txn.event_kind == "FETCH_ENABLE_ASSERT") sample_bin("SYS_FETCH_ENABLE");
    if (txn.event_kind == "PASS_ASSERT")         sample_bin("SYS_DONE_PASS");
  endfunction

  function void write_core(cv32_l1_core_txn txn);
    string sz;
    if (txn.op == "IFETCH_ACCEPT") sample_bin("CORE_IFETCH");

    if (txn.op == "LOAD_ACCEPT" || txn.op == "STORE_ACCEPT") begin
      bit is_load = (txn.op == "LOAD_ACCEPT");
      sz = size_of(txn.be);
      if (is_load) begin
        if      (sz == "WORD")  sample_bin("CORE_LOAD_WORD");
        else if (sz == "HALF")  sample_bin("CORE_LOAD_HALF");
        else if (sz == "BYTE")  sample_bin("CORE_LOAD_BYTE");
        else                    sample_bin("CORE_LOAD_MISALIGNED_SPLIT");
      end else begin
        if      (sz == "WORD")  sample_bin("CORE_STORE_WORD");
        else if (sz == "HALF")  sample_bin("CORE_STORE_HALF");
        else if (sz == "BYTE")  sample_bin("CORE_STORE_BYTE");
        else                    sample_bin("CORE_STORE_MISALIGNED_SPLIT");
        if (cfg.sys_vif.cfg_default_wb) sample_bin("POLICY_STORE_WB");
        else                            sample_bin("POLICY_STORE_WT");
      end
      if (txn.addr[2]) sample_bin("CORE_ACCESS_ODD_WORD");
      else             sample_bin("CORE_ACCESS_EVEN_WORD");
      if (txn.uncacheable) begin
        if (is_load) sample_bin("CORE_UNCACHEABLE_LOAD");
        else         sample_bin("CORE_UNCACHEABLE_STORE");
      end
      if (txn.addr >= 32'h1000_0000) sample_bin("CORE_MMIO_WINDOW_ACCESS");
    end
  endfunction

  function void write_mem(cv32_l1_mem_txn txn);
    case (txn.channel)
      "ICACHE_READ_REQ": begin
        if (txn.len == 8'd7) sample_bin("ICACHE_REFILL_LINE_LEN7");
      end
      "DCACHE_READ_REQ": begin
        if (txn.len == 8'd7) sample_bin("DCACHE_REFILL_LINE_LEN7");
        if (txn.len == 8'd0) sample_bin("DCACHE_UNCACHED_AR_LEN0");
      end
      "ICACHE_READ_RSP", "DCACHE_READ_RSP": begin
        if (txn.resp == 2'b10) sample_bin("AXI_R_ERR_SLVERR");
        if (txn.resp == 2'b11) sample_bin("AXI_R_ERR_DECERR");
      end
      "DCACHE_WRITE_ADDR": begin
        if (txn.len == 8'd7) sample_bin("DCACHE_WRITEBACK_BURST8");
        if (txn.len == 8'd0) sample_bin("DCACHE_UNCACHED_AW_LEN0");
      end
      "DCACHE_WRITE_RSP": begin
        if (txn.resp == 2'b10) sample_bin("AXI_B_ERR_SLVERR");
      end
      default: ;
    endcase
  endfunction

  function void write_event(cv32_l1_event_txn txn);
    case (txn.event_kind)
      "ICACHE_HIT":                sample_bin("ICACHE_HIT");
      "ICACHE_MISS":               sample_bin("ICACHE_MISS");
      "ICACHE_FLUSH_ACK":          sample_bin("ICACHE_FLUSH_ACK");
      "ICACHE_INSTR_ERR":          sample_bin("ICACHE_INSTR_ERR");
      "DCACHE_READ_MISS": begin
        sample_bin("DCACHE_READ_MISS");
        if (cfg.sys_vif.cfg_prefetch_en) sample_bin("POLICY_RDMISS_PF_ON");
        else                             sample_bin("POLICY_RDMISS_PF_OFF");
      end
      "DCACHE_WRITE_MISS":         sample_bin("DCACHE_WRITE_MISS");
      "DCACHE_UNCACHED_REQ":       sample_bin("DCACHE_UNCACHED_REQ");
      "DCACHE_DATA_ERR":           sample_bin("DCACHE_DATA_ERR");
      "DIRTY_VICTIM":              sample_bin("DCACHE_DIRTY_VICTIM");
      "MSHR_ALLOC":                sample_bin("DCACHE_MSHR_ALLOC");
      "PLRU_VICTIM_SELECT":        sample_bin("DCACHE_PLRU_VICTIM_SELECT");
      "DOMINO_FIRE": begin
        sample_bin("DOMINO_FIRE");
        if (txn.value >= 2) sample_bin("DOMINO_MULTI_DEGREE_CHAIN");
      end
      "DOMINO_PORT1_PREFETCH_REQ": sample_bin("DOMINO_PORT1_PREFETCH");
      "DOMINO_MHT1_HIT":           sample_bin("DOMINO_MHT1_HIT");
      "DOMINO_MHT2_HIT":           sample_bin("DOMINO_MHT2_HIT");
      "DOMINO_PF_BIT_HIT_TRAIN":   sample_bin("DOMINO_PF_BIT_HIT_TRAIN");
      "L2_ARB_CONTENTION":         sample_bin("L2_ARB_CONTENTION");
      "L2_R_INTERLEAVE":           sample_bin("AXI_R_INTERLEAVE");
      default: ;
    endcase
  endfunction

  // ---------------------------------------------------------------------------
  // Clocked sideband / SVA-counter sampling (edge detect)
  // ---------------------------------------------------------------------------
  task run_phase(uvm_phase phase);
    bit fetch_gated;
    forever begin
      @(posedge cfg.sys_vif.clk);
      if (!cfg.sys_vif.rst_n) begin
        prev_flush_req = 1'b0; prev_irq_ack = 1'b0; prev_sleep = 1'b0;
        prev_dbg_halted = 1'b0; prev_ext_unc = 1'b0; prev_wbuf_flush = 1'b0;
        prev_fetch_gated = 1'b0;
        prev_b_reorder = 0; prev_aw_lead = 0; prev_w_lead = 0;
        continue;
      end

      if (cfg.sys_vif.ic_flush_req && !prev_flush_req) begin
        if (cfg.sys_vif.icache_fsm_state == 3'd0) sample_bin("CTRL_IC_FLUSH_IDLE");
        else                                      sample_bin("CTRL_IC_FLUSH_BUSY");
      end
      if (cfg.sys_vif.dc_wbuf_flush && !prev_wbuf_flush) sample_bin("CTRL_WBUF_FLUSH");
      if (cfg.sys_vif.core_sleep && !prev_sleep)         sample_bin("CTRL_WFI_SLEEP");
      if (cfg.sys_vif.debug_halted && !prev_dbg_halted)  sample_bin("CTRL_DEBUG_HALT");
      if (cfg.sys_vif.ext_uncacheable && !prev_ext_unc)  sample_bin("POLICY_EXT_UNCACHEABLE");
      if (cfg.sys_vif.irq_ack && !prev_irq_ack) begin
        if      (cfg.sys_vif.irq_id == 5'd11) sample_bin("CTRL_IRQ11_ACK");
        else if (cfg.sys_vif.irq_id == 5'd16) sample_bin("CTRL_IRQ16_ACK");
        else                                  sample_bin("CTRL_IRQ_OTHER_ACK");
      end

      fetch_gated = !cfg.sys_vif.fetch_enable && !cfg.sys_vif.done;
      if (fetch_gated && !prev_fetch_gated && seen_first_reset_release) sample_bin("CTRL_FETCH_GATED");
      seen_first_reset_release = seen_first_reset_release || cfg.sys_vif.fetch_enable;

      if (cfg.mem_vif.stat_b_reorder_cnt > prev_b_reorder) sample_bin("AXI_B_REORDER");
      if (cfg.mem_vif.cov_aw_before_w_cnt > prev_aw_lead)  sample_bin("AXI_AW_BEFORE_W");
      if (cfg.mem_vif.cov_w_before_aw_cnt > prev_w_lead)   sample_bin("AXI_W_BEFORE_AW");

      prev_flush_req   = cfg.sys_vif.ic_flush_req;
      prev_wbuf_flush  = cfg.sys_vif.dc_wbuf_flush;
      prev_sleep       = cfg.sys_vif.core_sleep;
      prev_dbg_halted  = cfg.sys_vif.debug_halted;
      prev_ext_unc     = cfg.sys_vif.ext_uncacheable;
      prev_irq_ack     = cfg.sys_vif.irq_ack;
      prev_fetch_gated = fetch_gated;
      prev_b_reorder   = cfg.mem_vif.stat_b_reorder_cnt;
      prev_aw_lead     = cfg.mem_vif.cov_aw_before_w_cnt;
      prev_w_lead      = cfg.mem_vif.cov_w_before_aw_cnt;
    end
  endtask

  // ---------------------------------------------------------------------------
  // Metrics & reporting
  // ---------------------------------------------------------------------------
  function void get_totals(output int unsigned total, output int unsigned hit);
    total = 0; hit = 0;
    foreach (bin_order[i]) begin
      total++;
      if (cov_hits[bin_order[i]] > 0) hit++;
    end
  endfunction

  function real coverage_pct();
    int unsigned total, hit;
    get_totals(total, hit);
    if (total == 0) return 0.0;
    return 100.0 * $itor(hit) / $itor(total);
  endfunction

  function void write_reports();
    int fd;
    int unsigned total, hit;
    string cats[$];
    int unsigned cat_total[string];
    int unsigned cat_hit[string];
    string c;

    get_totals(total, hit);

    fd = $fopen(cfg.phase4_coverage_csv_file, "w");
    if (fd == 0) begin
      `uvm_warning("COVERAGE", $sformatf("Cannot open coverage CSV: %s", cfg.phase4_coverage_csv_file))
    end else begin
      $fwrite(fd, "bin,category,hits,covered\n");
      foreach (bin_order[i]) begin
        $fwrite(fd, "%s,%s,%0d,%0d\n", bin_order[i], cov_cat[bin_order[i]],
                cov_hits[bin_order[i]], (cov_hits[bin_order[i]] > 0) ? 1 : 0);
      end
      $fclose(fd);
    end

    foreach (bin_order[i]) begin
      c = cov_cat[bin_order[i]];
      if (!cat_total.exists(c)) begin
        cat_total[c] = 0; cat_hit[c] = 0; cats.push_back(c);
      end
      cat_total[c]++;
      if (cov_hits[bin_order[i]] > 0) cat_hit[c]++;
    end

    fd = $fopen(cfg.phase4_coverage_summary_file, "w");
    if (fd == 0) begin
      `uvm_warning("COVERAGE", $sformatf("Cannot open coverage summary: %s", cfg.phase4_coverage_summary_file))
    end else begin
      $fwrite(fd, "UVM Functional Coverage Summary (class-counter bins, Questa Starter safe)\n");
      $fwrite(fd, "bench=%s cache_mode=%s prefetch_en=%0b default_wb=%0b\n",
              cfg.bench_name, cfg.cache_mode, cfg.cfg_prefetch_en, cfg.cfg_default_wb);
      $fwrite(fd, "TOTAL: %0d / %0d bins hit (%0.1f%%)\n", hit, total, coverage_pct());
      foreach (cats[i]) begin
        $fwrite(fd, "  %-8s %0d / %0d\n", cats[i], cat_hit[cats[i]], cat_total[cats[i]]);
      end
      $fwrite(fd, "UNHIT BINS:\n");
      foreach (bin_order[i]) begin
        if (cov_hits[bin_order[i]] == 0) $fwrite(fd, "  - %s (%s)\n", bin_order[i], cov_cat[bin_order[i]]);
      end
      $fclose(fd);
    end
    reports_written = 1'b1;
  endfunction

  function void report_phase(uvm_phase phase);
    int unsigned total, hit;
    super.report_phase(phase);
    write_reports();
    get_totals(total, hit);
    `uvm_info("COVERAGE", $sformatf(
      "[UVM][COVERAGE][SUMMARY] bins_hit=%0d/%0d (%0.1f%%) csv=%s",
      hit, total, coverage_pct(), cfg.phase4_coverage_csv_file), UVM_LOW)
  endfunction

  // Backward-compatible hook used by U1/U2 tests
  function void note_phase1_skeleton_only();
    int unsigned total, hit;
    get_totals(total, hit);
    `uvm_info("COVERAGE", $sformatf(
      "[UVM][COVERAGE] Class-counter functional bins hit: %0d / %0d (Questa Starter compatible)",
      hit, total), UVM_LOW)
  endfunction
endclass : cv32_l1_coverage
