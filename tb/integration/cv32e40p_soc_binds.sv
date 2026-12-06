// =============================================================================
// cv32e40p_soc_binds.sv
// Non-intrusive protocol assertion & passive verification interface bindings
// encapsulated in a bind module so Questa elaborates them without -mfcu.
// =============================================================================

module cv32e40p_soc_binds;

  bind cv32e40p_with_cache sva_obi_axi_protocol #(
    .AXI_ADDR_WIDTH (AXI_ADDR_WIDTH),
    .AXI_DATA_WIDTH (AXI_DATA_WIDTH),
    .AXI_ID_WIDTH   (AXI_ID_WIDTH)
  ) u_sva_proto (
    .clk_i                 (clk_i),
    .rst_ni                (rst_ni),

    .instr_req_i           (instr_req),
    .instr_gnt_i           (instr_gnt),
    .instr_rvalid_i        (instr_rvalid),
    .instr_addr_i          (instr_addr),
    .instr_rdata_i         (instr_rdata),

    .data_req_i            (data_req),
    .data_gnt_i            (data_gnt),
    .data_rvalid_i         (data_rvalid),
    .data_we_i             (data_we),
    .data_be_i             (data_be),
    .data_addr_i           (data_addr),
    .data_wdata_i          (data_wdata),
    .data_rdata_i          (data_rdata),
    .data_uncacheable_i    (data_uncacheable),

    .ic_flush_req_i        (ic_flush_req_i),
    .ic_flush_ack_i        (ic_flush_ack_o),
    .ic_instr_err_i        (ic_instr_err_o),
    .dc_data_err_i         (dc_data_err_o),
    .dc_wbuf_flush_i       (dc_wbuf_flush_i),
    .dc_wbuf_empty_i       (dc_wbuf_empty_o),
    .cfg_prefetch_en_i     (cfg_prefetch_en_i),
    .pf_req_valid_i        (dc_core_req_valid[1]),
    .pf_req_ready_i        (dc_core_req_ready[1]),
    .evt_dc_prefetch_req_i (evt_dc_prefetch_req_o),
    .evt_domino_fire_i     (evt_domino_fire_o),

    .irq_i                 (irq_i),
    .irq_ack_i             (irq_ack_o),
    .irq_id_i              (irq_id_o),
    .debug_req_i           (debug_req_i),
    .debug_halted_i        (debug_halted_o),
    .debug_running_i       (debug_running_o),
    .core_sleep_i          (core_sleep_o),

    .axi_arvalid_i         (axi_arvalid_o),
    .axi_arready_i         (axi_arready_i),
    .axi_araddr_i          (axi_araddr_o),
    .axi_arlen_i           (axi_arlen_o),
    .axi_arsize_i          (axi_arsize_o),
    .axi_arburst_i         (axi_arburst_o),
    .axi_arlock_i          (axi_arlock_o),
    .axi_arcache_i         (axi_arcache_o),
    .axi_arprot_i          (axi_arprot_o),
    .axi_arqos_i           (axi_arqos_o),
    .axi_arregion_i        (axi_arregion_o),
    .axi_arid_i            (axi_arid_o),

    .axi_rvalid_i          (axi_rvalid_i),
    .axi_rready_i          (axi_rready_o),
    .axi_rdata_i           (axi_rdata_i),
    .axi_rresp_i           (axi_rresp_i),
    .axi_rlast_i           (axi_rlast_i),
    .axi_rid_i             (axi_rid_i),

    .axi_awvalid_i         (axi_awvalid_o),
    .axi_awready_i         (axi_awready_i),
    .axi_awaddr_i          (axi_awaddr_o),
    .axi_awlen_i           (axi_awlen_o),
    .axi_awsize_i          (axi_awsize_o),
    .axi_awburst_i         (axi_awburst_o),
    .axi_awlock_i          (axi_awlock_o),
    .axi_awcache_i         (axi_awcache_o),
    .axi_awprot_i          (axi_awprot_o),
    .axi_awqos_i           (axi_awqos_o),
    .axi_awregion_i        (axi_awregion_o),
    .axi_awid_i            (axi_awid_o),

    .axi_wvalid_i          (axi_wvalid_o),
    .axi_wready_i          (axi_wready_i),
    .axi_wdata_i           (axi_wdata_o),
    .axi_wstrb_i           (axi_wstrb_o),
    .axi_wlast_i           (axi_wlast_o),

    .axi_bvalid_i          (axi_bvalid_i),
    .axi_bready_i          (axi_bready_o),
    .axi_bresp_i           (axi_bresp_i),
    .axi_bid_i             (axi_bid_i)
  );

  bind cv32e40p_with_cache cv32e40p_soc_probe_if u_soc_probe_if (
    .clk_i               (clk_i),
    .rst_ni              (rst_ni),
    .instr_req           (instr_req),
    .instr_gnt           (instr_gnt),
    .instr_rvalid        (instr_rvalid),
    .instr_addr          (instr_addr),
    .instr_rdata         (instr_rdata),
    .data_req            (data_req),
    .data_gnt            (data_gnt),
    .data_rvalid         (data_rvalid),
    .data_we             (data_we),
    .data_be             (data_be),
    .data_addr           (data_addr),
    .data_wdata          (data_wdata),
    .data_rdata          (data_rdata),
    .data_uncacheable    (data_uncacheable),
    .core_pc_if          (u_cv32e40p_core.pc_if),
    .core_pc_id          (u_cv32e40p_core.pc_id),
    .core_id_valid       (u_cv32e40p_core.id_valid),
    .core_wb_valid       (u_cv32e40p_core.wb_valid),
    .core_instr_valid_id (u_cv32e40p_core.instr_valid_id),
    .ic_hit              (evt_ic_hit_o),
    .ic_miss             (evt_ic_miss_o),
    .ic_instr_err        (ic_instr_err_o),
    .ic_flush_ack        (ic_flush_ack_o),
    .dc_data_err         (dc_data_err_o),
    .dc_wbuf_empty       (dc_wbuf_empty_o),
    .dc_evt_read_miss    (dc_evt_read_miss),
    .dc_evt_write_miss   (evt_dc_write_miss_o),
    .dc_evt_uncached_req (evt_dc_uncached_req_o),
    .dc_evt_prefetch_req (evt_dc_prefetch_req_o),
    .domino_fire         (evt_domino_fire_o),
    .irq_ack             (irq_ack_o),
    .irq_id              (irq_id_o),
    .debug_halted        (debug_halted_o),
    .core_sleep          (core_sleep_o)
  );

endmodule : cv32e40p_soc_binds
