// =============================================================================
// cv32e40p_cache_pkg.sv
// RTL Configuration and Typedef Package for CV32E40P + L1 DCache (HPDcache)
// Matches verified 8 KB / 2-way / 64 B-line / 64-bit bus parameters
// validated across DC-R02..DC-R14 and DC-001..DC-008.
// =============================================================================

`include "hpdcache_typedef.svh"

package cv32e40p_cache_pkg;
    import hpdcache_pkg::*;

    // -------------------------------------------------------------------------
    // 1. Hardware Cache Geometry & Microarchitectural Parameters (FROZEN)
    // -------------------------------------------------------------------------
    localparam hpdcache_user_cfg_t CV32E40P_HPDCACHE_USER_CFG = '{
        nRequesters              : 2,                     // Port 0: CPU LSU, Port 1: Reserved (Prefetch)
        paWidth                  : 32,                    // 32-bit physical address
        wordWidth                : 64,                    // 64-bit internal cache word
        sets                     : 64,                    // 64 sets (index bits [11:6])
        ways                     : 2,                     // 2-way set-associative
        clWords                  : 8,                     // 8 x 64-bit words = 64 B cacheline
        reqWords                 : 1,                     // 1 x 64-bit word per core request
        reqTransIdWidth          : 2,                     // 2-bit transaction ID
        reqSrcIdWidth            : 1,                     // 1-bit source ID (Port 0/1)
        victimSel                : HPDCACHE_VICTIM_PLRU,  // 2-way PLRU replacement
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
        memDataWidth             : 64,                    // 64-bit L2 refill/writeback bus (8 beats/line)
        wtEn                     : 1'b1,
        wbEn                     : 1'b1,
        lowLatency               : 1'b1,
        eccEn                    : 1'b0,
        eccScrubberEn            : 1'b0
    };

    localparam hpdcache_cfg_t Cfg = hpdcacheBuildConfig(CV32E40P_HPDCACHE_USER_CFG);

    // -------------------------------------------------------------------------
    // 2. Derived Typedefs Required by Native HPDcache Instantiation
    // -------------------------------------------------------------------------
    typedef logic [Cfg.u.wbufTimecntWidth-1:0] wbuf_timecnt_t;
    typedef logic [Cfg.nlineWidth-1:0]         hpdcache_nline_t;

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

    `HPDCACHE_TYPEDEF_REQ_T(
        hpdcache_req_t,
        hpdcache_req_offset_t,
        hpdcache_req_data_t,
        hpdcache_req_be_t,
        hpdcache_req_sid_t,
        hpdcache_req_tid_t,
        hpdcache_tag_t
    );

    `HPDCACHE_TYPEDEF_RSP_T(
        hpdcache_rsp_t,
        hpdcache_req_data_t,
        hpdcache_req_sid_t,
        hpdcache_req_tid_t
    );

    `HPDCACHE_TYPEDEF_MEM_ATTR_T(
        hpdcache_mem_addr_t,
        hpdcache_mem_id_t,
        hpdcache_mem_data_t,
        hpdcache_mem_be_t,
        Cfg
    );

    `HPDCACHE_TYPEDEF_MEM_REQ_T(
        hpdcache_mem_req_t,
        hpdcache_mem_addr_t,
        hpdcache_mem_id_t
    );

    `HPDCACHE_TYPEDEF_MEM_REQ_W_T(
        hpdcache_mem_req_w_t,
        hpdcache_mem_data_t,
        hpdcache_mem_be_t
    );

    `HPDCACHE_TYPEDEF_MEM_RESP_R_T(
        hpdcache_mem_resp_r_t,
        hpdcache_mem_id_t,
        hpdcache_mem_data_t
    );

    `HPDCACHE_TYPEDEF_MEM_RESP_W_T(
        hpdcache_mem_resp_w_t,
        hpdcache_mem_id_t
    );

    // -------------------------------------------------------------------------
    // 3. Port Indices & Runtime Defaults
    // -------------------------------------------------------------------------
    localparam int unsigned DCACHE_PORT_DEMAND   = 0;
    localparam int unsigned DCACHE_PORT_PREFETCH = 1;
    localparam wbuf_timecnt_t DEFAULT_WBUF_THRESHOLD = 8'd4;

endpackage
