/*
 * test_smoke_suite.c
 * Pre-UVM Protocol & Port Smoke Firmware (SMK-002 .. SMK-008)
 */
#include <stdint.h>

#define MMIO_BASE           0x10000000u
#define MMIO_DBG_SEEN       (*(volatile uint32_t *)0x10000100u)
#define MMIO_IRQ_MCAUSE     (*(volatile uint32_t *)0x10000110u)
#define MMIO_IRQ_CNT        (*(volatile uint32_t *)0x10000114u)
#define MMIO_EXPECT_IC_ERR  (*(volatile uint32_t *)0x10000120u)
#define MMIO_EXC_MCAUSE     (*(volatile uint32_t *)0x10000124u)
#define MMIO_IC_ERR_TRAPPED (*(volatile uint32_t *)0x10000128u)

#define MMIO_CMD_REQ        (*(volatile uint32_t *)0x10000F00u)
#define MMIO_SYNC_ACK       (*(volatile uint32_t *)0x10000F04u)
#define MMIO_FAIL           (*(volatile uint32_t *)0x10000F08u)
#define MMIO_DONE           (*(volatile uint32_t *)0x10000F0Cu)

#define CMD_SMK2_EXT_UNC    0x00020001u
#define CMD_SMK2_EXT_CLR    0x00020002u
#define CMD_SMK3_PHASE_A    0x00030001u
#define CMD_SMK3_PHASE_B    0x00030002u
#define CMD_SMK3_DONE       0x00030003u
#define CMD_SMK4_DC_UNC_ERR 0x00040001u
#define CMD_SMK4_DC_CAC_ERR 0x00040002u
#define CMD_SMK4_DC_CLR_ERR 0x00040003u
#define CMD_SMK4_IC_ARM_ERR 0x00040004u
#define CMD_SMK4_IC_CLR_ERR 0x00040005u
#define CMD_SMK4_B_ARM_ERR  0x00040006u
#define CMD_SMK4_B_CLR_ERR  0x00040007u
#define CMD_SMK4_UC_B_ARM   0x00040008u
#define CMD_SMK4_UC_B_CLR   0x00040009u
#define CMD_SMK5_WBUF_WT_ON 0x00050000u
#define CMD_SMK5_WBUF_FLUSH 0x00050001u
#define CMD_SMK5_IC_PATCH   0x00050002u
#define CMD_SMK5_IC_FL_BUSY 0x00050003u
#define CMD_SMK6_WFI_IRQ11  0x00060001u
#define CMD_SMK6_MISS_IRQ16 0x00060002u
#define CMD_SMK6_DONE       0x00060003u
#define CMD_SMK7_DBG_HALT   0x00070001u
#define CMD_SMK7_FETCH_GATE 0x00070002u
#define CMD_SMK8_PF_ENABLE  0x00080001u
#define CMD_SMK8_PF_CHK_EV  0x00080002u
#define CMD_SMK8_PF_PASS2   0x00080003u
#define CMD_SMK8_PF_STRESS  0x00080004u
#define CMD_SMK8_DONE       0x00080005u

extern uint32_t _smk_ic_patch_fn(void);
extern uint32_t _smk_ic_err_fn(void);

static void fail_halt(uint32_t code) {
    MMIO_FAIL = code;
    MMIO_DONE = 0xDEADFFFFu;
    while (1) { __asm__ volatile ("wfi"); }
}

static void smk_sync(uint32_t cmd) {
    MMIO_CMD_REQ = cmd;
    while (MMIO_SYNC_ACK != cmd) {
        for (int i = 0; i < 8; i++) __asm__ volatile ("nop");
    }
}

static inline void asm_sw(uint32_t addr, uint32_t val) {
    __asm__ volatile ("sw %1, 0(%0)" :: "r"(addr), "r"(val) : "memory");
}
static inline uint32_t asm_lw(uint32_t addr) {
    uint32_t r; __asm__ volatile ("lw %0, 0(%1)" : "=r"(r) : "r"(addr) : "memory"); return r;
}
static inline void asm_sh(uint32_t addr, uint16_t val) {
    __asm__ volatile ("sh %1, 0(%0)" :: "r"(addr), "r"(val) : "memory");
}
static inline uint16_t asm_lhu(uint32_t addr) {
    uint32_t r; __asm__ volatile ("lhu %0, 0(%1)" : "=r"(r) : "r"(addr) : "memory"); return (uint16_t)r;
}
static inline int32_t asm_lh(uint32_t addr) {
    int32_t r; __asm__ volatile ("lh %0, 0(%1)" : "=r"(r) : "r"(addr) : "memory"); return r;
}
static inline void asm_sb(uint32_t addr, uint8_t val) {
    __asm__ volatile ("sb %1, 0(%0)" :: "r"(addr), "r"(val) : "memory");
}
static inline uint32_t asm_lbu(uint32_t addr) {
    uint32_t r; __asm__ volatile ("lbu %0, 0(%1)" : "=r"(r) : "r"(addr) : "memory"); return r;
}
static inline int32_t asm_lb(uint32_t addr) {
    int32_t r; __asm__ volatile ("lb %0, 0(%1)" : "=r"(r) : "r"(addr) : "memory"); return r;
}

static inline void delay_nops(int n) {
    for (int i = 0; i < n; i++) __asm__ volatile ("nop");
}

/* -------------------------------------------------------------------------- */
/* SMK-002: Uncacheable/MMIO Window (0x1000_0000+) & ext_uncacheable_i        */
/* -------------------------------------------------------------------------- */
static void run_smk002(void) {
    /* 1. Even (addr[2]=0) and Odd (addr[2]=1) 32-bit MMIO words */
    asm_sw(0x10000000u, 0xCAFEBABEu);
    asm_sw(0x10000004u, 0x12345678u);
    if (asm_lw(0x10000000u) != 0xCAFEBABEu) fail_halt(0x0201u);
    if (asm_lw(0x10000004u) != 0x12345678u) fail_halt(0x0202u);

    /* 2. Sub-word SH/LH/LHU on uncached 64b lanes without adjacent lane clobber */
    asm_sh(0x10000002u, 0x8001u);
    if (asm_lhu(0x10000002u) != 0x8001u) fail_halt(0x0203u);
    if (asm_lh(0x10000002u) != (int32_t)(int16_t)0x8001) fail_halt(0x0204u);
    if (asm_lw(0x10000000u) != 0x8001BABEu) fail_halt(0x0205u);

    asm_sh(0x10000006u, 0xA55Au);
    if (asm_lw(0x10000004u) != 0xA55A5678u) fail_halt(0x0206u);

    /* 3. Byte SB/LB/LBU across even & odd 32-bit lanes */
    asm_sb(0x10000001u, 0x99u);
    asm_sb(0x10000005u, 0xE7u);
    if (asm_lw(0x10000000u) != 0x800199BEu) fail_halt(0x0207u);
    if (asm_lw(0x10000004u) != 0xA55AE778u) fail_halt(0x0208u);
    if (asm_lbu(0x10000005u) != 0xE7u)      fail_halt(0x0209u);
    if (asm_lb(0x10000005u)  != (int32_t)(int8_t)0xE7) fail_halt(0x020Au);

    /* 4. External uncacheable override on normally-cacheable RAM address */
    smk_sync(CMD_SMK2_EXT_UNC);
    asm_sw(0x00006000u, 0x55AA33CCu);
    if (asm_lw(0x00006000u) != 0x55AA33CCu) fail_halt(0x020Bu);
    smk_sync(CMD_SMK2_EXT_CLR);
}

/* -------------------------------------------------------------------------- */
/* SMK-003: Asymmetric AW/W Stalls, R Latency/Interleave & B Reorder          */
/* -------------------------------------------------------------------------- */
static void run_smk003(void) {
    /* Phase A: AW before W (aw_delay=0, w_delay=5) */
    smk_sync(CMD_SMK3_PHASE_A);
    for (uint32_t i = 0; i < 8u; i++) {
        asm_sw(0x00006400u + i * 64u, 0xA3000000u + i);
    }
    /* Force capacity evictions at same sets so WB 8-beat AW/W bursts fire */
    for (uint32_t i = 0; i < 8u; i++) {
        asm_sw(0x00007400u + i * 64u, 0xB3000000u + i);
        asm_sw(0x00008400u + i * 64u, 0xC3000000u + i);
    }
    asm_sw(0x10000010u, 0x33330001u);

    /* Phase B: W before AW (aw_delay=6, w_delay=0) + B reorder */
    smk_sync(CMD_SMK3_PHASE_B);
    for (uint32_t i = 0; i < 8u; i++) {
        if (asm_lw(0x00006400u + i * 64u) != (0xA3000000u + i)) fail_halt(0x0301u);
        if (asm_lw(0x00007400u + i * 64u) != (0xB3000000u + i)) fail_halt(0x0302u);
        asm_sw(0x00009400u + i * 64u, 0xD3000000u + i);
    }
    asm_sw(0x10000014u, 0x33330002u);
    smk_sync(CMD_SMK3_DONE);
}

/* -------------------------------------------------------------------------- */
/* SMK-004: AXI SLVERR/DECERR Injection (Uncached D$, Cache D$, I$, WBUF B)   */
/* -------------------------------------------------------------------------- */
static void run_smk004(void) {
    /* 4a: Uncacheable Load SLVERR at 0x1000_0080 */
    smk_sync(CMD_SMK4_DC_UNC_ERR);
    (void)asm_lw(0x10000080u);

    /* 4b: Cacheable Read DECERR at 0x0000_7000 -> verify clean retry afterwards */
    asm_sw(0x00007000u, 0xFEEDFACEu);
    smk_sync(CMD_SMK5_WBUF_FLUSH); /* ensure 0x7000 is cleanly flushed to L2 first */
    /* Evict 0x7000 from D$ via 2-way conflict at 0x8000 and 0x9000 */
    asm_sw(0x00008000u, 1u);
    asm_sw(0x00009000u, 2u);
    smk_sync(CMD_SMK4_DC_CAC_ERR);
    (void)asm_lw(0x00007000u);
    smk_sync(CMD_SMK4_DC_CLR_ERR);
    /* Re-verify clean read after disarming error */
    delay_nops(4);
    asm_sw(0x00008000u, 3u);
    asm_sw(0x00009000u, 4u);
    if (asm_lw(0x00007000u) != 0xFEEDFACEu) fail_halt(0x0401u);

    /* 4c: ICache Refill SLVERR at 0x0000_0480 (non-poisoned install + trap) */
    MMIO_IC_ERR_TRAPPED = 0u;
    MMIO_EXPECT_IC_ERR  = 1u;
    smk_sync(CMD_SMK4_IC_ARM_ERR);
    uint32_t (*fn_err)(void) = (uint32_t (*)(void))0x00000480u;
    (void)fn_err();
    if (MMIO_IC_ERR_TRAPPED != 1u) fail_halt(0x0402u);
    if ((MMIO_EXC_MCAUSE & 0x8000001Fu) != 2u) fail_halt(0x0403u); /* illegal insn trap */
    smk_sync(CMD_SMK4_IC_CLR_ERR);
    if (fn_err() != 0x5Au) fail_halt(0x0404u); /* Second call must refill cleanly! */

    /* 4d1: Uncacheable Store B-channel SLVERR (propagates to dc_data_err_o) */
    smk_sync(CMD_SMK4_UC_B_ARM);
    asm_sw(0x10000090u, 0xBADD000Du);
    smk_sync(CMD_SMK4_UC_B_CLR);

    /* 4d2: WB Dirty Eviction B-channel SLVERR (evict 0x7800 via 0x8800 & 0x9800) */
    smk_sync(CMD_SMK4_B_ARM_ERR);
    asm_sw(0x00007800u, 0xBADD000Du);
    asm_sw(0x00008800u, 1u);
    asm_sw(0x00009800u, 2u);
    smk_sync(CMD_SMK4_B_CLR_ERR);
}

/* -------------------------------------------------------------------------- */
/* SMK-005: DCache WBUF Flush + Safe ICache Flush (Idle & Mid-Refill)         */
/* -------------------------------------------------------------------------- */
static void run_smk005(void) {
    /* 5a: Switch fresh cold misses to WT/WBUF mode, write 64-bit word pair, then flush WBUF */
    smk_sync(CMD_SMK5_WBUF_WT_ON);
    asm_sw(0x0000A000u, 0x11223344u);
    asm_sw(0x0000A004u, 0x55667788u);
    smk_sync(CMD_SMK5_WBUF_FLUSH);

    /* 5b: ICache safe flush while idle (TB patches 0x400 in L2 RAM) */
    uint32_t (*fn_patch)(void) = (uint32_t (*)(void))0x00000400u;
    if (fn_patch() != 0x111u) fail_halt(0x0501u);
    smk_sync(CMD_SMK5_IC_PATCH); /* TB patches L2[0x400]=0x22200513 BEFORE flush */
    /* Before flush: ICache hit must still execute stale 0x111 */
    if (fn_patch() != 0x111u) fail_halt(0x0502u);
    /* Now trigger idle flush + mid-refill flush inside TB */
    smk_sync(CMD_SMK5_IC_FL_BUSY);
    /* After flush: must miss, refill patched 0x22200513, return 0x222 cleanly */
    if (fn_patch() != 0x222u) fail_halt(0x0503u);
    delay_nops(4);
    if (fn_patch() != 0x222u) fail_halt(0x0504u);
}

/* -------------------------------------------------------------------------- */
/* SMK-006: WFI Sleep, IRQ11 & IRQ16 Mid-Miss, Vectored mtvec=0x200           */
/* -------------------------------------------------------------------------- */
static void run_smk006(void) {
    MMIO_IRQ_CNT    = 0u;
    MMIO_IRQ_MCAUSE = 0u;

    /* Enable mstatus.MIE (bit 3) and mie bits 11 (MEI) & 16 (FAST) */
    __asm__ volatile ("csrsi mstatus, 0x8");
    uint32_t mie_val = (1u << 11) | (1u << 16);
    __asm__ volatile ("csrw mie, %0" :: "r"(mie_val));

    /* 6a: WFI sleep + IRQ 11 wake */
    MMIO_CMD_REQ = CMD_SMK6_WFI_IRQ11;
    __asm__ volatile ("wfi");
    /* Execution continues here after IRQ11 handler MRET */
    while (MMIO_SYNC_ACK != CMD_SMK6_WFI_IRQ11) { delay_nops(4); }
    if (MMIO_IRQ_MCAUSE != 0x8000000Bu) fail_halt(0x0601u);
    if (MMIO_IRQ_CNT    != 1u)          fail_halt(0x0602u);

    /* 6b: IRQ 16 during slow uncacheable read */
    smk_sync(CMD_SMK6_MISS_IRQ16);
    if (asm_lw(0x10000090u) != 0u) {} /* triggers slow AR/R while TB fires IRQ 16 */
    while (MMIO_IRQ_CNT < 2u) { delay_nops(4); }
    if (MMIO_IRQ_MCAUSE != 0x80000010u) fail_halt(0x0603u);

    __asm__ volatile ("csrci mstatus, 0x8");
    smk_sync(CMD_SMK6_DONE);
}

/* -------------------------------------------------------------------------- */
/* SMK-007: Debug Mode Halt/Resume (dm_halt_addr=0x300) & fetch_enable_i       */
/* -------------------------------------------------------------------------- */
static void run_smk007(void) {
    MMIO_DBG_SEEN = 0u;
    MMIO_CMD_REQ  = CMD_SMK7_DBG_HALT;
    /* Wait while TB asserts debug_req_i -> CPU jumps to 0x300 & sets MMIO_DBG_SEEN */
    while (MMIO_DBG_SEEN != 0xD8600001u) { delay_nops(4); }
    while (MMIO_SYNC_ACK != CMD_SMK7_DBG_HALT) { delay_nops(4); }

    /* Verify fetch_enable_i gating pauses cleanly without errors */
    smk_sync(CMD_SMK7_FETCH_GATE);
    delay_nops(20);
}

/* -------------------------------------------------------------------------- */
/* SMK-008: Domino Hardware Prefetcher Port 1 End-to-End                      */
/* -------------------------------------------------------------------------- */
static void run_smk008(void) {
    /* Non-linear 64B cacheline offsets in 0x0001_0000 region:
     * Sets (bits [11:6]): 2, 4, 12, 8, 20, 16, 28, 24 (disjoint from set 0 & stack sets 60..63) */
    static const uint32_t offs[8] = {
        0x0080u, 0x0100u, 0x0300u, 0x0200u,
        0x0500u, 0x0400u, 0x0700u, 0x0600u
    };
    volatile uint32_t accum = 0u;

    /* Pass 1: Train Domino (L0->L1->L2->...->L7) */
    smk_sync(CMD_SMK8_PF_ENABLE);
    for (int i = 0; i < 8; i++) {
        accum += asm_lw(0x00010000u + offs[i]);
    }
    smk_sync(CMD_SMK8_PF_CHK_EV); /* TB evicts L0..L7 directly via test check or SW conflict */

    /* Evict D$ ways cleanly using +4KB (0x11000) & +8KB (0x12000) in non-overlapping block */
    for (int i = 0; i < 8; i++) {
        accum += asm_lw(0x00011000u + offs[i]);
        accum += asm_lw(0x00012000u + offs[i]);
    }

    /* Pass 2: Access paired anchors L0 -> wait(50 cycles for Port1 prefetch L1) -> read L1 */
    smk_sync(CMD_SMK8_PF_PASS2);
    for (int i = 0; i < 8; i += 2) {
        accum += asm_lw(0x00010000u + offs[i]);
        delay_nops(50);
        accum += asm_lw(0x00010000u + offs[i + 1]);
        delay_nops(20);
    }

    /* Pass 3: Stress Domino under slow interleaved AXI (MSHR/Port1 backpressure) */
    smk_sync(CMD_SMK8_PF_STRESS);
    for (int i = 0; i < 8; i++) {
        accum += asm_lw(0x00011000u + offs[i]);
        accum += asm_lw(0x00012000u + offs[i]);
    }
    for (int i = 0; i < 8; i++) {
        accum += asm_lw(0x00010000u + offs[i]);
    }
    asm_sw(0x10000020u, accum);
    smk_sync(CMD_SMK8_DONE);
}

int main(void) {
    run_smk002();
    run_smk003();
    run_smk004();
    run_smk005();
    run_smk006();
    run_smk007();
    run_smk008();
    return 0;
}
