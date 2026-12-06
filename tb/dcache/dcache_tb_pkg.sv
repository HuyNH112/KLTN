// =============================================================================
// DC-R02: Single Source of Configuration and Typedefs for Native 8 KB HPDcache
// =============================================================================
// Target Architecture (specs.md Section 3.1 & DC-R02..DC-R06):
//   - Capacity      : 64 sets x 2 ways x 64 B/line = 8,192 B (8 KB)
//   - Replacement   : PLRU (HPDCACHE_VICTIM_PLRU)
//   - Address width : 32-bit physical address (tag=20b, set=6b, offset=6b)
//   - Word/Access   : wordWidth=64b, clWords=8, reqWords=1, accessWords=1
//   - Memory IF     : memAddrWidth=32b, memDataWidth=64b (8 beats/line), memIdWidth=4b
//   - Requesters    : nRequesters=2 (Port 0: CPU demand, Port 1: Domino PF)
//   - MSHR          : 2 sets x 2 ways = 4 entries (2^4 - 1 = 15 >= 4)
//   - Write Buffer  : 4 dir entries, 4 data entries, wbufWords=1 (2^3 = 8 >= 4, 64b <= 64b)
//   - Flush         : 2 entries, FIFO depth=4 (2^3 = 8 >= 2 + 1 = 3)
//   - Write Policy  : wtEn=1, wbEn=1 (selected at runtime via cfg_default_wb_i / PMA)
//   - ECC           : eccEn=0, eccScrubberEn=0 (baseline)
// =============================================================================

`include "hpdcache_typedef.svh"

package dcache_tb_pkg;
    import hpdcache_pkg::*;

    // -------------------------------------------------------------------------
    // 1. User Configuration (hpdcache_user_cfg_t)
    // -------------------------------------------------------------------------
    localparam hpdcache_user_cfg_t HPDcacheUserCfg = '{
        nRequesters              : 2,
        paWidth                  : 32,
        wordWidth                : 64,
        sets                     : 64,
        ways                     : 2,
        clWords                  : 8,
        reqWords                 : 1,
        reqTransIdWidth          : 2,
        reqSrcIdWidth            : 1,
        victimSel                : HPDCACHE_VICTIM_PLRU,
        dataWaysPerRamWord       : 2,
        dataSetsPerRam           : 64,
        dataRamByteEnable        : 1'b1,
        accessWords              : 1,
        mshrSets                 : 2,
        mshrWays                 : 2,
        mshrWaysPerRamWord       : 2,
        mshrSetsPerRam           : 2,
        mshrRamByteEnable        : 1'b1,
        mshrUseRegbank           : 1'b0,
        cbufEntries              : 4,
        refillCoreRspFeedthrough : 1'b1,
        refillFifoDepth          : 8,
        wbufDirEntries           : 4,
        wbufDataEntries          : 4,
        wbufWords                : 1,
        wbufTimecntWidth         : 8,
        rtabEntries              : 4,
        flushEntries             : 2,
        flushFifoDepth           : 4,
        memAddrWidth             : 32,
        memIdWidth               : 4,
        memDataWidth             : 64,
        wtEn                     : 1'b1,
        wbEn                     : 1'b1,
        lowLatency               : 1'b1,
        eccEn                    : 1'b0,
        eccScrubberEn            : 1'b0
    };

    // -------------------------------------------------------------------------
    // 2. Built Configuration (hpdcache_cfg_t)
    //    Named `Cfg` to match dcache_native_dut.svh directly.
    // -------------------------------------------------------------------------
    localparam hpdcache_cfg_t Cfg = hpdcacheBuildConfig(HPDcacheUserCfg);

    // -------------------------------------------------------------------------
    // 3. Architectural & Harness Constants
    // -------------------------------------------------------------------------
    localparam int unsigned DCACHE_LINE_BYTES     = Cfg.clWidth / 8;
    localparam int unsigned DCACHE_CAPACITY_BYTES = Cfg.u.sets * Cfg.u.ways * DCACHE_LINE_BYTES;
    localparam int unsigned DCACHE_REFILL_BEATS   = Cfg.clWidth / Cfg.u.memDataWidth;

    localparam int unsigned REQ_PORT_DEMAND       = 0;
    localparam int unsigned REQ_PORT_PREFETCH     = 1;

    // -------------------------------------------------------------------------
    // 4. Required Typedefs for hpdcache and dcache_native_dut.svh
    //    (19 type parameters of hpdcache + hpdcache_nline_t)
    // -------------------------------------------------------------------------
    typedef logic [Cfg.u.wbufTimecntWidth-1:0] wbuf_timecnt_t;
    typedef logic [Cfg.nlineWidth-1:0]         hpdcache_nline_t;

    // Declares:
    //   hpdcache_req_offset_t, hpdcache_data_word_t, hpdcache_data_be_t,
    //   hpdcache_req_data_t, hpdcache_req_be_t, hpdcache_req_sid_t,
    //   hpdcache_req_tid_t, hpdcache_tag_t
    `HPDCACHE_TYPEDEF_REQ_ATTR_T(
        hpdcache_req_offset_t,
        hpdcache_data_word_t,
        hpdcache_data_be_t,
        hpdcache_req_data_t,
        hpdcache_req_be_t,
        hpdcache_req_sid_t,
        hpdcache_req_tid_t,
        hpdcache_tag_t,
        Cfg
    );

    // Declares: hpdcache_req_t
    `HPDCACHE_TYPEDEF_REQ_T(
        hpdcache_req_t,
        hpdcache_req_offset_t,
        hpdcache_req_data_t,
        hpdcache_req_be_t,
        hpdcache_req_sid_t,
        hpdcache_req_tid_t,
        hpdcache_tag_t
    );

    // Declares: hpdcache_rsp_t
    `HPDCACHE_TYPEDEF_RSP_T(
        hpdcache_rsp_t,
        hpdcache_req_data_t,
        hpdcache_req_sid_t,
        hpdcache_req_tid_t
    );

    // Declares:
    //   hpdcache_mem_addr_t, hpdcache_mem_id_t,
    //   hpdcache_mem_data_t, hpdcache_mem_be_t
    `HPDCACHE_TYPEDEF_MEM_ATTR_T(
        hpdcache_mem_addr_t,
        hpdcache_mem_id_t,
        hpdcache_mem_data_t,
        hpdcache_mem_be_t,
        Cfg
    );

    // Declares: hpdcache_mem_req_t
    `HPDCACHE_TYPEDEF_MEM_REQ_T(
        hpdcache_mem_req_t,
        hpdcache_mem_addr_t,
        hpdcache_mem_id_t
    );

    // Declares: hpdcache_mem_req_w_t
    `HPDCACHE_TYPEDEF_MEM_REQ_W_T(
        hpdcache_mem_req_w_t,
        hpdcache_mem_data_t,
        hpdcache_mem_be_t
    );

    // Declares: hpdcache_mem_resp_r_t
    `HPDCACHE_TYPEDEF_MEM_RESP_R_T(
        hpdcache_mem_resp_r_t,
        hpdcache_mem_id_t,
        hpdcache_mem_data_t
    );

    // Declares: hpdcache_mem_resp_w_t
    `HPDCACHE_TYPEDEF_MEM_RESP_W_T(
        hpdcache_mem_resp_w_t,
        hpdcache_mem_id_t
    );

    // -------------------------------------------------------------------------
    // 5. Address Decomposition Helpers (PA32: tag[31:12], set[11:6], offset[5:0])
    // -------------------------------------------------------------------------
    function automatic hpdcache_tag_t addr_to_tag(input logic [Cfg.u.paWidth-1:0] addr);
        return addr[Cfg.reqOffsetWidth +: Cfg.tagWidth];
    endfunction

    function automatic hpdcache_req_offset_t addr_to_req_offset(input logic [Cfg.u.paWidth-1:0] addr);
        return addr[0 +: Cfg.reqOffsetWidth];
    endfunction

    function automatic hpdcache_nline_t addr_to_nline(input logic [Cfg.u.paWidth-1:0] addr);
        return addr[Cfg.clOffsetWidth +: Cfg.nlineWidth];
    endfunction

endpackage
