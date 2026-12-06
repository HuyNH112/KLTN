// =============================================================================
// dcache_cfg_driver.svh: Runtime Configuration and Reset Driver for HPDcache
// Task-based driver for DC-R10 compliance.
// Include inside testbench module after dcache_native_dut.svh.
// =============================================================================

`ifndef DCACHE_CFG_DRIVER_SVH_
`define DCACHE_CFG_DRIVER_SVH_

// Default Runtime Configuration Structure
typedef struct {
    logic                  enable;
    wbuf_timecnt_t         wbuf_threshold;
    logic                  wbuf_reset_timecnt_on_write;
    logic                  wbuf_sequential_waw;
    logic                  wbuf_inhibit_write_coalescing;
    logic                  prefetch_updt_plru;
    logic                  error_on_cacheable_amo;
    logic                  rtab_single_entry;
    logic                  default_wb;
    logic                  scrub_enable;
    logic unsigned [5:0]   scrub_period;
    logic                  scrub_restart;
} dcache_runtime_cfg_t;

const dcache_runtime_cfg_t DEFAULT_DCACHE_CFG = '{
    enable                         : 1'b1,  // Enable cache (0 forces uncacheable)
    wbuf_threshold                 : 8'd4,  // Flush threshold for write buffer
    wbuf_reset_timecnt_on_write    : 1'b1,  // Reset timer on new coalesced write
    wbuf_sequential_waw            : 1'b0,  // Allow WAW reordering
    wbuf_inhibit_write_coalescing  : 1'b0,  // Enable write coalescing
    prefetch_updt_plru             : 1'b0,  // Baseline: prefetches do not update PLRU
    error_on_cacheable_amo         : 1'b1,  // AMOs on cacheable lines flag error
    rtab_single_entry              : 1'b0,  // Allow multi-entry replay table
    default_wb                     : 1'b1,  // Default policy: Write-Back
    scrub_enable                   : 1'b0,  // Baseline: ECC scrubber off
    scrub_period                   : 6'd0,
    scrub_restart                  : 1'b0
};

// -----------------------------------------------------------------------------
// Drive runtime configuration inputs (DC-R10)
// Guarantees all cfg_* pins have deterministic non-X/Z values.
// -----------------------------------------------------------------------------
task automatic drive_runtime_cfg(input dcache_runtime_cfg_t cfg = DEFAULT_DCACHE_CFG);
    cfg_enable_i                         = cfg.enable;
    cfg_wbuf_threshold_i                 = cfg.wbuf_threshold;
    cfg_wbuf_reset_timecnt_on_write_i    = cfg.wbuf_reset_timecnt_on_write;
    cfg_wbuf_sequential_waw_i            = cfg.wbuf_sequential_waw;
    cfg_wbuf_inhibit_write_coalescing_i  = cfg.wbuf_inhibit_write_coalescing;
    cfg_prefetch_updt_plru_i             = cfg.prefetch_updt_plru;
    cfg_error_on_cacheable_amo_i         = cfg.error_on_cacheable_amo;
    cfg_rtab_single_entry_i              = cfg.rtab_single_entry;
    cfg_default_wb_i                     = cfg.default_wb;
    cfg_scrub_enable_i                   = cfg.scrub_enable;
    cfg_scrub_period_i                   = cfg.scrub_period;
    cfg_scrub_restart_i                  = cfg.scrub_restart;
    wbuf_flush_i                         = 1'b0;
endtask

// -----------------------------------------------------------------------------
// Apply asynchronous reset and wait for directory clear to complete (DC-R10)
// HPDcache clears 64 directory sets on reset deassertion (1 set / cycle).
// -----------------------------------------------------------------------------
task automatic apply_reset_and_wait_ready(
    input int unsigned rst_cycles = 16,
    input int unsigned wait_cycles = 80
);
    // 1. Initial drive of all DUT inputs
    drive_runtime_cfg();
    rst_ni = 1'b0;

    // Hold reset low for specified cycles
    repeat (rst_cycles) @(posedge clk_i);

    // Deassert reset synchronously on clock negedge
    @(negedge clk_i);
    rst_ni = 1'b1;

    // Wait for the directory initialization to complete
    repeat (wait_cycles) @(posedge clk_i);

    // Verify DUT internal initialization flag is ready
    if (u_dcache.hpdcache_ctrl_i.hpdcache_init_ready !== 1'b1) begin
        $fatal(1, "[DC-R10 ERROR] Cache directory initialization did not complete within %0d cycles!", wait_cycles);
    end
endtask

`endif // DCACHE_CFG_DRIVER_SVH_
