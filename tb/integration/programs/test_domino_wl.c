/* ==========================================================================
 * test_domino_wl.c
 * RISC-V Evaluation Suite for Domino Temporal Prefetcher (WL-1 .. WL-4)
 * Reference: Bakhshalipour et al., "An Efficient Temporal Data Prefetcher
 *            for L1 Caches", IEEE Computer Architecture Letters, 2017.
 * ========================================================================== */

#include <stdint.h>

/* Uncacheable MMIO Control & Telemetry Mailbox (0x1000_0000 .. 0x1000_0FFF) */
#define MMIO_WL1_SIG    (*(volatile uint32_t *)0x10000E10u)
#define MMIO_WL2_SIG    (*(volatile uint32_t *)0x10000E14u)
#define MMIO_WL3_SIG    (*(volatile uint32_t *)0x10000E18u)
#define MMIO_WL4_SIG    (*(volatile uint32_t *)0x10000E1Cu)

#define MMIO_CMD_REQ    (*(volatile uint32_t *)0x10000F00u)
#define MMIO_SYNC_ACK   (*(volatile uint32_t *)0x10000F04u)
#define MMIO_FAIL_CODE  (*(volatile uint32_t *)0x10000F08u)
#define MMIO_DONE_MAGIC (*(volatile uint32_t *)0x10000F0Cu)

/* Handshake Commands between CPU and tb_domino_workloads */
#define CMD_WL1_TRAIN     0x81000001u
#define CMD_WL1_EVICT     0x81000002u
#define CMD_WL1_START     0x81000003u
#define CMD_WL1_END       0x81000004u

#define CMD_WL2_TRAIN     0x82000001u
#define CMD_WL2_EVICT_MID 0x82000011u
#define CMD_WL2_TRAIN_B   0x82000012u
#define CMD_WL2_EVICT     0x82000002u
#define CMD_WL2_START     0x82000003u
#define CMD_WL2_END       0x82000004u

#define CMD_WL3_EVICT     0x83000002u
#define CMD_WL3_START     0x83000003u
#define CMD_WL3_END       0x83000004u

#define CMD_WL4_START     0x84000001u
#define CMD_WL4_END       0x84000002u

static inline void wl_sync(uint32_t cmd) {
    MMIO_CMD_REQ = cmd;
    while (MMIO_SYNC_ACK != cmd) {
        __asm__ volatile ("nop");
    }
}

static inline void compute_work_reg(uint32_t loops) {
    uint32_t cnt = loops;
    __asm__ volatile (
        "1:\n\t"
        "addi %0, %0, -1\n\t"
        "bnez %0, 1b\n\t"
        : "+r"(cnt)
        :
        : "cc"
    );
}

/* Guaranteed 2-Way eviction: uses a unique pair of 4KB-aligned tags per call
 * inside [0x0000_5000 .. 0x0000_FFFF] so both conflict loads are 100% cold misses
 * and deterministically replace both Way 0 and Way 1 of every target set. */
static uint32_t g_evict_epoch = 0u;

static void evict_dcache_sets(const uint32_t *offs, uint32_t count) {
    uint32_t tag_base_0 = 0x00005000u + ((g_evict_epoch * 2u)      * 0x00001000u);
    uint32_t tag_base_1 = 0x00005000u + (((g_evict_epoch * 2u) + 1u) * 0x00001000u);
    g_evict_epoch = (g_evict_epoch >= 4u) ? 0u : (g_evict_epoch + 1u);

    register uint32_t sink = 0u;
    for (uint32_t i = 0u; i < count; i++) {
        uint32_t set_off = offs[i] & 0x0FFCu;
        sink += *(volatile uint32_t *)(tag_base_0 + set_off);
        sink += *(volatile uint32_t *)(tag_base_1 + set_off);
    }
    __asm__ volatile ("" : "+r"(sink));
}

/* ==========================================================================
 * WL-1: Irregular Pointer-Chasing (16 Non-Linear Linked-List Nodes)
 *       Base 0x0001_0000, disjoint sets 4..34
 * ========================================================================== */
static const uint32_t wl1_offs[16] = {
    0x0100u, 0x0380u, 0x0180u, 0x0500u,
    0x0200u, 0x0680u, 0x0280u, 0x0780u,
    0x0300u, 0x0880u, 0x0400u, 0x0600u,
    0x0480u, 0x0700u, 0x0580u, 0x0800u
};

static void run_wl1(void) {
    const uint32_t base = 0x00010000u;

    /* Initialize pointer-chasing linked list in memory (before training) */
    for (uint32_t i = 0u; i < 16u; i++) {
        uint32_t curr = base + wl1_offs[i];
        uint32_t next = (i < 15u) ? (base + wl1_offs[i + 1u]) : 0u;
        *(volatile uint32_t *)(curr + 0u) = next;
        *(volatile uint32_t *)(curr + 4u) = 0x11010000u + (i * 0x101u);
    }
    evict_dcache_sets(wl1_offs, 16u);

    /* Pass 1: Train Domino MHT-1 & MHT-2 on pointer-chasing sequence */
    wl_sync(CMD_WL1_TRAIN);
    {
        register uint32_t p   = base + wl1_offs[0];
        register uint32_t acc = 0u;
        while (p != 0u) {
            uint32_t next_p = *(volatile uint32_t *)(p + 0u);
            uint32_t val    = *(volatile uint32_t *)(p + 4u);
            acc ^= val;
            compute_work_reg(14u);
            p = next_p;
        }
        __asm__ volatile ("" : "+r"(acc));
    }

    /* Evict working set while Domino training is paused */
    wl_sync(CMD_WL1_EVICT);
    evict_dcache_sets(wl1_offs, 16u);

    /* Pass 2 (MEASURED): Traverse pointer-chasing linked list */
    wl_sync(CMD_WL1_START);
    register uint32_t ptr = base + wl1_offs[0];
    register uint32_t sig = 0x5A5A0001u;
    while (ptr != 0u) {
        uint32_t next_p = *(volatile uint32_t *)(ptr + 0u);
        uint32_t val    = *(volatile uint32_t *)(ptr + 4u);
        sig = ((sig << 5) | (sig >> 27)) ^ val;
        compute_work_reg(20u);
        ptr = next_p;
    }
    wl_sync(CMD_WL1_END);
    MMIO_WL1_SIG = sig;
}

/* ==========================================================================
 * WL-2: Divergent Temporal Streams (Proving MHT-2 > MHT-1)
 *   Stream A: A0 -> A1 -> B(shared) -> C1 -> C2 -> C3 -> C4
 *   Stream B: X0 -> A2 -> B(shared) -> D1 -> D2 -> D3 -> D4
 * ========================================================================== */
static const uint32_t wl2_all_offs[13] = {
    0x0140u, /* 0: A0 */
    0x01C0u, /* 1: A1 */
    0x0240u, /* 2: B (SHARED PIVOT) */
    0x02C0u, /* 3: C1 */
    0x0340u, /* 4: C2 */
    0x03C0u, /* 5: C3 */
    0x0440u, /* 6: C4 */
    0x04C0u, /* 7: X0 */
    0x0540u, /* 8: A2 */
    0x05C0u, /* 9: D1 */
    0x0640u, /* 10: D2 */
    0x06C0u, /* 11: D3 */
    0x0740u  /* 12: D4 */
};

static const uint8_t wl2_seq_a[7] = {0, 1, 2, 3, 4, 5, 6};
static const uint8_t wl2_seq_b[7] = {7, 8, 2, 9, 10, 11, 12};

static void run_wl2(void) {
    const uint32_t base = 0x00011000u;

    for (uint32_t i = 0u; i < 13u; i++) {
        uint32_t addr = base + wl2_all_offs[i];
        *(volatile uint32_t *)addr = 0x22020000u + (i * 0x337u);
    }
    evict_dcache_sets(wl2_all_offs, 13u);

    /* Pass 1: Train Stream B then Stream A (so MHT-1[B] points to C1,
     *         while MHT-2 preserves BOTH (A1,B)->C1 and (A2,B)->D1!) */
    wl_sync(CMD_WL2_TRAIN);
    {
        register uint32_t sink = 0u;
        for (uint32_t s = 0u; s < 7u; s++) {
            sink ^= *(volatile uint32_t *)(base + wl2_all_offs[wl2_seq_b[s]]);
            compute_work_reg(14u);
        }
        wl_sync(CMD_WL2_EVICT_MID);
        evict_dcache_sets(wl2_all_offs, 13u);
        wl_sync(CMD_WL2_TRAIN_B);
        for (uint32_t s = 0u; s < 7u; s++) {
            sink ^= *(volatile uint32_t *)(base + wl2_all_offs[wl2_seq_a[s]]);
            compute_work_reg(14u);
        }
        __asm__ volatile ("" : "+r"(sink));
    }

    wl_sync(CMD_WL2_EVICT);
    evict_dcache_sets(wl2_all_offs, 13u);

    /* Pass 2 (MEASURED): Replay Stream B first (where MHT-1[B]=C1 is WRONG,
     * so only MHT-2(A2,B)->D1..D4 can predict D1..D4!) followed by Stream A */
    wl_sync(CMD_WL2_START);
    register uint32_t sig = 0xA5A50002u;
    for (uint32_t s = 0u; s < 7u; s++) {
        uint32_t val = *(volatile uint32_t *)(base + wl2_all_offs[wl2_seq_b[s]]);
        sig = ((sig << 3) | (sig >> 29)) + val;
        compute_work_reg(20u);
    }
    for (uint32_t s = 0u; s < 7u; s++) {
        uint32_t val = *(volatile uint32_t *)(base + wl2_all_offs[wl2_seq_a[s]]);
        sig = ((sig << 3) | (sig >> 29)) + val;
        compute_work_reg(20u);
    }
    wl_sync(CMD_WL2_END);
    MMIO_WL2_SIG = sig;
}

/* ==========================================================================
 * WL-3: High-Latency DRAM/AXI Stress (Temporal Graph under L2 Stall Delay)
 * ========================================================================== */
static void run_wl3(void) {
    const uint32_t base = 0x00010000u;

    /* Evict WL-1 nodes so L1-D is 100% cold before high-latency replay */
    wl_sync(CMD_WL3_EVICT);
    evict_dcache_sets(wl1_offs, 16u);

    /* Pass 2 under High AXI Read Latency (configured by TB on CMD_WL3_START) */
    wl_sync(CMD_WL3_START);
    register uint32_t ptr = base + wl1_offs[0];
    register uint32_t sig = 0xC3C30003u;
    while (ptr != 0u) {
        uint32_t next_p = *(volatile uint32_t *)(ptr + 0u);
        uint32_t val    = *(volatile uint32_t *)(ptr + 4u);
        sig = (sig ^ val) + 0x9E3779B9u;
        compute_work_reg(28u);
        ptr = next_p;
    }
    wl_sync(CMD_WL3_END);
    MMIO_WL3_SIG = sig;
}

/* ==========================================================================
 * WL-4: Baseline Control (Mixed Sequential Store/Load + ALU + MMIO)
 * ========================================================================== */
static void run_wl4(void) {
    volatile uint32_t *buf = (volatile uint32_t *)0x00004800u;
    wl_sync(CMD_WL4_START);
    register uint32_t sig = 0xF00D0004u;
    for (uint32_t i = 0u; i < 32u; i++) {
        buf[i * 4u] = 0x44000000u + (i * 17u);
    }
    for (uint32_t i = 0u; i < 32u; i++) {
        sig ^= buf[i * 4u] + i;
    }
    wl_sync(CMD_WL4_END);
    MMIO_WL4_SIG = sig;
}

int main(void) {
    run_wl1();
    run_wl2();
    run_wl3();
    run_wl4();
    return 0;
}
