/*
 * test_int_suite.c
 * Full-system RV32I integration test suite for cv32e40p_with_cache:
 *   INT-001: Cold boot, ICache refill, DCache read miss/hit, basic Store/Load
 *   INT-002: 32b<->64b addr[2] steering, SB/SH/LB/LBU/LH/LHU & misaligned LW/SW/LH/SH
 *   INT-003: DCache 2-way PLRU capacity eviction & dirty WB coherence to AXI4 RAM
 *   INT-004: Simultaneous ICache (>8KB set conflict) + DCache miss/WB L2 contention
 *   INT-005: Back-to-back RAW / Load-Use / WBUF ordering hazards
 */

#include <stdint.h>

#define MAILBOX_TEST_ID   (*(volatile uint32_t *)0x0000F000u)
#define MAILBOX_SIG       (*(volatile uint32_t *)0x0000F004u)
#define MAILBOX_FAIL      (*(volatile uint32_t *)0x0000F008u)

#define ARENA_BASE        0x00005000u

/* Preloaded read-only dataset in L2 AXI4 RAM (.rodata at 0x4000+) */
static const int32_t ro_array[16] = {
    10,  20,  30,  40,  50,  60,  70,  80,
   -15,  25, -35,  45, -55,  65, -75,  85
};

static uint32_t sig_accum = 0x13572468u;
static uint32_t fail_code = 0u;

static inline void mix_sig(uint32_t val) {
    sig_accum = ((sig_accum << 5) | (sig_accum >> 27)) ^ val ^ 0x9E3779B9u;
}

static inline void record_fail(uint32_t code) {
    if (fail_code == 0u) {
        fail_code = code;
        MAILBOX_FAIL = code;
    }
}

/* Inline asm helpers guaranteeing exact single RV32I instructions without compiler splitting */
static inline void asm_sw(uint32_t addr, uint32_t val) {
    __asm__ volatile ("sw %1, 0(%0)" :: "r"(addr), "r"(val) : "memory");
}
static inline uint32_t asm_lw(uint32_t addr) {
    uint32_t res;
    __asm__ volatile ("lw %0, 0(%1)" : "=r"(res) : "r"(addr) : "memory");
    return res;
}
static inline void asm_sh(uint32_t addr, uint16_t val) {
    __asm__ volatile ("sh %1, 0(%0)" :: "r"(addr), "r"(val) : "memory");
}
static inline uint16_t asm_lhu(uint32_t addr) {
    uint32_t res;
    __asm__ volatile ("lhu %0, 0(%1)" : "=r"(res) : "r"(addr) : "memory");
    return (uint16_t)res;
}
static inline int32_t asm_lh(uint32_t addr) {
    int32_t res;
    __asm__ volatile ("lh %0, 0(%1)" : "=r"(res) : "r"(addr) : "memory");
    return res;
}
static inline void asm_sb(uint32_t addr, uint8_t val) {
    __asm__ volatile ("sb %1, 0(%0)" :: "r"(addr), "r"(val) : "memory");
}
static inline int32_t asm_lb(uint32_t addr) {
    int32_t res;
    __asm__ volatile ("lb %0, 0(%1)" : "=r"(res) : "r"(addr) : "memory");
    return res;
}
static inline uint32_t asm_lbu(uint32_t addr) {
    uint32_t res;
    __asm__ volatile ("lbu %0, 0(%1)" : "=r"(res) : "r"(addr) : "memory");
    return res;
}

/* -------------------------------------------------------------------------- */
/* INT-004 ICache Set-16 Conflict Trampolines (4 KB apart: 0x0400/0x1400/0x2400) */
/* -------------------------------------------------------------------------- */
__attribute__((section(".ic_way0"), noinline))
uint32_t fn_ic_way0(uint32_t x, volatile uint32_t *ptr) {
    uint32_t v = *ptr;
    *ptr = v + x + 0x111u;
    return v + 0x11u;
}

__attribute__((section(".ic_way1"), noinline))
uint32_t fn_ic_way1(uint32_t x, volatile uint32_t *ptr) {
    uint32_t v = *ptr;
    *ptr = v ^ (x + 0x222u);
    return v + 0x22u;
}

__attribute__((section(".ic_way2"), noinline))
uint32_t fn_ic_way2(uint32_t x, volatile uint32_t *ptr) {
    uint32_t v = *ptr;
    *ptr = v + (x << 1) + 0x333u;
    return v + 0x33u;
}

/* -------------------------------------------------------------------------- */
/* INT-001: Basic Cold Boot, ICache Refill, DCache Load/Store                 */
/* -------------------------------------------------------------------------- */
static void run_int001(void) {
    MAILBOX_TEST_ID = 0x0001u;

    int32_t sum = 0;
    for (int i = 0; i < 16; ++i) {
        sum += ro_array[i];
    }
    /* Expected: (10+..+80=360) + (-15+25-35+45-55+65-75+85 = 40) = 400 */
    if (sum != 400) {
        record_fail(0x0101u);
    }

    /* Store to lower & upper half of cacheline and verify reload */
    asm_sw(0x00005080u, (uint32_t)sum);
    asm_sw(0x00005084u, 0xCAFEBABEu);
    if (asm_lw(0x00005080u) != 400u) record_fail(0x0102u);
    if (asm_lw(0x00005084u) != 0xCAFEBABEu) record_fail(0x0103u);

    mix_sig((uint32_t)sum);
}

/* -------------------------------------------------------------------------- */
/* INT-002: Sub-word & Upper/Lower 64b Word Steering + Misaligned Access      */
/* -------------------------------------------------------------------------- */
static void run_int002(void) {
    MAILBOX_TEST_ID = 0x0002u;

    const uint32_t base = 0x00005100u; /* 64-bit aligned (addr[2]=0) */

    /* 1. Word steering on addr[2]=0 vs addr[2]=1 without cross-half clobber */
    asm_sw(base + 0u, 0xA1B2C3D4u);
    asm_sw(base + 4u, 0x55667788u);
    if (asm_lw(base + 0u) != 0xA1B2C3D4u) record_fail(0x0201u);
    if (asm_lw(base + 4u) != 0x55667788u) record_fail(0x0202u);

    /* Modify upper half only -> lower half must stay intact */
    asm_sw(base + 4u, 0x11223344u);
    if (asm_lw(base + 0u) != 0xA1B2C3D4u) record_fail(0x0203u);
    if (asm_lw(base + 4u) != 0x11223344u) record_fail(0x0204u);

    /* 2. Byte writes & signed/unsigned reads across all 8 byte lanes of 64-bit word */
    static const uint8_t bpat[8] = {0x80u, 0x7Fu, 0xFFu, 0x01u, 0xAAu, 0x55u, 0x90u, 0x12u};
    for (uint32_t i = 0; i < 8u; ++i) {
        asm_sb(base + i, bpat[i]);
    }
    for (uint32_t i = 0; i < 8u; ++i) {
        uint32_t u = asm_lbu(base + i);
        int32_t  s = asm_lb(base + i);
        int32_t  exp_s = (int32_t)(int8_t)bpat[i];
        if (u != (uint32_t)bpat[i] || s != exp_s) {
            record_fail(0x0210u + i);
        }
    }
    if (asm_lw(base + 0u) != 0x01FF7F80u) record_fail(0x0218u);
    if (asm_lw(base + 4u) != 0x129055AAu) record_fail(0x0219u);

    /* 3. Aligned Half-word writes & signed/unsigned reads at offsets 0,2,4,6 */
    asm_sh(base + 0u, 0x8001u);
    asm_sh(base + 2u, 0x7FFEu);
    asm_sh(base + 4u, 0xBEEFu);
    asm_sh(base + 6u, 0x1234u);
    if (asm_lh(base + 0u)  != (int32_t)(int16_t)0x8001u) record_fail(0x0220u);
    if (asm_lhu(base + 0u) != 0x8001u)                   record_fail(0x0221u);
    if (asm_lh(base + 2u)  != (int32_t)(int16_t)0x7FFEu) record_fail(0x0222u);
    if (asm_lh(base + 4u)  != (int32_t)(int16_t)0xBEEFu) record_fail(0x0223u);
    if (asm_lhu(base + 6u) != 0x1234u)                   record_fail(0x0224u);

    /* 4. Misaligned Halfword (offset +1, +3) and Misaligned Word (offset +1,+2,+3) */
    const uint32_t mis = 0x00005180u;
    asm_sw(mis + 0u, 0x00000000u);
    asm_sw(mis + 4u, 0x00000000u);

    /* Misaligned SH at +1 -> writes bytes 1,2 */
    asm_sh(mis + 1u, 0xABCDu);
    if (asm_lbu(mis + 0u) != 0x00u || asm_lbu(mis + 1u) != 0xCDu ||
        asm_lbu(mis + 2u) != 0xABu || asm_lbu(mis + 3u) != 0x00u) {
        record_fail(0x0230u);
    }
    if (asm_lhu(mis + 1u) != 0xABCDu || asm_lh(mis + 1u) != (int32_t)(int16_t)0xABCDu) {
        record_fail(0x0231u);
    }

    /* Misaligned SH crossing 32-bit boundary at +3 -> writes byte 3 and byte 4 (lower->upper half!) */
    asm_sh(mis + 3u, 0x9E71u);
    if (asm_lbu(mis + 3u) != 0x71u || asm_lbu(mis + 4u) != 0x9Eu) record_fail(0x0232u);
    if (asm_lhu(mis + 3u) != 0x9E71u) record_fail(0x0233u);

    /* Misaligned SW at +1, +2, +3 (crossing 32-bit and 64-bit word boundary at +5!) */
    asm_sw(mis + 0u, 0x11223344u);
    asm_sw(mis + 4u, 0x55667788u);
    asm_sw(mis + 8u, 0x99AABBCCu);

    asm_sw(mis + 1u, 0xDEADBEEFu);
    if (asm_lw(mis + 1u) != 0xDEADBEEFu) record_fail(0x0234u);
    if (asm_lbu(mis + 0u) != 0x44u)      record_fail(0x0235u); /* byte 0 untouched */

    asm_sw(mis + 5u, 0xCAFE1234u); /* spans +5,+6,+7 (upper half DW0) and +8 (lower half DW1) */
    if (asm_lw(mis + 5u) != 0xCAFE1234u) record_fail(0x0236u);
    if (asm_lbu(mis + 8u) != 0xCAu || asm_lbu(mis + 9u) != 0xBBu || asm_lbu(mis + 10u) != 0xAAu) record_fail(0x0237u);

    mix_sig(asm_lw(mis + 1u) ^ asm_lw(mis + 5u));
}

/* -------------------------------------------------------------------------- */
/* INT-003: DCache Capacity Eviction, PLRU Ordering & Dirty AXI4 Write-Back   */
/* -------------------------------------------------------------------------- */
static void run_int003(void) {
    MAILBOX_TEST_ID = 0x0003u;

    /*
     * HPDcache config: 64 sets (bits [11:6]), 2 ways, 64B line.
     * Addresses differing by 0x1000 map to the exact SAME Set with different Tags!
     * Final post-eviction values kept in AXI4 RAM for TB golden RAM check:
     *   Set 0  (0x5000, 0x6000) -> 0xA0005000, 0xB0006000
     *   Set 1  (0x5040, 0x6040) -> 0xA0015040, 0xB0016040
     *   Set 17 (0x5440, 0x6440) -> 0xA0115440, 0xB0116440
     *   Set 63 (0x5FC0, 0x6FC0) -> 0xA03F5FC0, 0xB03F6FC0
     */
    static const uint32_t set_offsets[4] = {0x0000u, 0x0040u, 0x0440u, 0x0FC0u};
    static const uint32_t set_ids[4]     = {0u, 1u, 17u, 63u};

    for (uint32_t s = 0; s < 4u; ++s) {
        uint32_t off = set_offsets[s];
        uint32_t sid = set_ids[s];
        uint32_t a0 = 0x00005000u + off;
        uint32_t a1 = 0x00006000u + off;
        uint32_t a2 = 0x00007000u + off;
        uint32_t a3 = 0x00008000u + off;

        uint32_t v0_lo = 0xA0000000u | (sid << 16) | (a0 & 0xFFFFu);
        uint32_t v0_hi = ~v0_lo;
        uint32_t v1_lo = 0xB0000000u | (sid << 16) | (a1 & 0xFFFFu);
        uint32_t v1_hi = v1_lo ^ 0x5555AAAAu;
        uint32_t v2_lo = 0xC0000000u | (sid << 16) | (a2 & 0xFFFFu);
        uint32_t v3_lo = 0xD0000000u | (sid << 16) | (a3 & 0xFFFFu);

        /* Step 1: Fill Way 0 and Way 1 with dirty data */
        asm_sw(a0 + 0u, v0_lo);
        asm_sw(a0 + 4u, v0_hi);
        asm_sw(a1 + 0u, v1_lo);
        asm_sw(a1 + 4u, v1_hi);

        /* Step 2: Touch a0 again (Hit) -> PLRU flips victim toward Way 1 (a1) */
        if (asm_lw(a0 + 0u) != v0_lo) record_fail(0x0300u + s);

        /* Step 3: Write a2 -> misses and must evict Way 1 (a1) cleanly via AXI AW/W/B */
        asm_sw(a2 + 0u, v2_lo);

        /* Step 4: Write a3 -> misses and evicts a0 cleanly via AXI AW/W/B */
        asm_sw(a3 + 0u, v3_lo);

        /*
         * Now a0 and a1 are BOTH evicted from DCache into L2 AXI4 Slave RAM,
         * and a2, a3 occupy the 2 ways! Read back a0 and a1 -> forces refill from L2 RAM!
         * Then write 0x9000+off & 0xA000+off to ensure a0, a1 are again flushed to RAM!
         */
        if (asm_lw(a0 + 0u) != v0_lo || asm_lw(a0 + 4u) != v0_hi) record_fail(0x0310u + s);
        if (asm_lw(a1 + 0u) != v1_lo || asm_lw(a1 + 4u) != v1_hi) record_fail(0x0320u + s);

        /* Also verify a2 & a3 survive once evicted & refilled */
        if (asm_lw(a2 + 0u) != v2_lo) record_fail(0x0330u + s);
        if (asm_lw(a3 + 0u) != v3_lo) record_fail(0x0340u + s);

        /* Flush a0, a1, a2, a3 out to L2 AXI RAM cleanly using clean probes at 0x9000 & 0xA000 */
        (void)asm_lw(0x00009000u + off);
        (void)asm_lw(0x0000A000u + off);

        mix_sig(v0_lo ^ v1_lo ^ v2_lo ^ v3_lo);
    }
}

/* -------------------------------------------------------------------------- */
/* INT-004: Simultaneous ICache & DCache Conflict / L2 AXI Arbiter Stress     */
/* -------------------------------------------------------------------------- */
static void run_int004(void) {
    MAILBOX_TEST_ID = 0x0004u;

    volatile uint32_t *d0 = (volatile uint32_t *)0x00005200u;
    volatile uint32_t *d1 = (volatile uint32_t *)0x00006200u;
    volatile uint32_t *d2 = (volatile uint32_t *)0x00007200u;
    volatile uint32_t *d3 = (volatile uint32_t *)0x00008200u;

    *d0 = 0x1000u;
    *d1 = 0x2000u;
    *d2 = 0x3000u;
    *d3 = 0x4000u;

    uint32_t acc = 0u;
    for (uint32_t k = 0; k < 6u; ++k) {
        acc += fn_ic_way0(k, d0);
        acc += fn_ic_way1(k, d1);
        acc += fn_ic_way2(k, d2);
        acc += fn_ic_way0(k + 1u, d3);
        acc += fn_ic_way2(k + 2u, d0);
    }

    /* Independently compute expected final values */
    uint32_t e0 = 0x1000u, e1 = 0x2000u, e2 = 0x3000u, e3 = 0x4000u;
    uint32_t exp_acc = 0u;
    for (uint32_t k = 0; k < 6u; ++k) {
        exp_acc += e0 + 0x11u; e0 = e0 + k + 0x111u;
        exp_acc += e1 + 0x22u; e1 = e1 ^ (k + 0x222u);
        exp_acc += e2 + 0x33u; e2 = e2 + (k << 1) + 0x333u;
        exp_acc += e3 + 0x11u; e3 = e3 + (k + 1u) + 0x111u;
        exp_acc += e0 + 0x33u; e0 = e0 + ((k + 2u) << 1) + 0x333u;
    }

    if (acc != exp_acc || *d0 != e0 || *d1 != e1 || *d2 != e2 || *d3 != e3) {
        record_fail(0x0401u);
    }
    mix_sig(acc ^ e0 ^ e1 ^ e2 ^ e3);
}

/* -------------------------------------------------------------------------- */
/* INT-005: Back-to-Back RAW / Load-Use / WBUF Ordering Hazards               */
/* -------------------------------------------------------------------------- */
static void run_int005(void) {
    MAILBOX_TEST_ID = 0x0005u;

    uint32_t target = 0x00005300u;
    uint32_t out_w = 0u, out_b = 0u, out_h = 0u;

    /* 1. Tight asm SW -> immediately LW -> immediately SB -> immediately LW -> SH -> LH */
    __asm__ volatile (
        "li   t0, 0x12345678    \n"
        "sw   t0, 0(%[addr])    \n"
        "lw   %[ow], 0(%[addr]) \n" /* Load-use right after SW on same word */
        "li   t1, 0xAA          \n"
        "sb   t1, 1(%[addr])    \n" /* Partial byte overwrite */
        "lw   %[ob], 0(%[addr]) \n" /* Should be 0x1234AA78 */
        "li   t2, 0xBEEF        \n"
        "sh   t2, 2(%[addr])    \n"
        "lh   %[oh], 2(%[addr]) \n" /* Should sign-extend 0xBEEF -> 0xFFFFBEEF */
        : [ow] "=&r"(out_w), [ob] "=&r"(out_b), [oh] "=&r"(out_h)
        : [addr] "r"(target)
        : "t0", "t1", "t2", "memory"
    );
    if (out_w != 0x12345678u) record_fail(0x0501u);
    if (out_b != 0x1234AA78u) record_fail(0x0502u);
    if (out_h != 0xFFFFBEEFu) record_fail(0x0503u);

    /* 2. Burst 8 writes across 8 cold sets (hits WBUF/MSHR) then immediately read back */
    for (uint32_t s = 0; s < 8u; ++s) {
        asm_sw(0x00005500u + (s << 6), 0xF00D0000u + s);
    }
    for (uint32_t s = 0; s < 8u; ++s) {
        uint32_t got = asm_lw(0x00005500u + (s << 6));
        if (got != (0xF00D0000u + s)) {
            record_fail(0x0510u + s);
        }
    }

    mix_sig(out_w ^ out_b ^ out_h);
}

int main(void) {
    MAILBOX_FAIL = 0u;

    run_int001();
    run_int002();
    run_int003();
    run_int004();
    run_int005();

    MAILBOX_SIG = (fail_code == 0u) ? sig_accum : (sig_accum ^ 0xDEAD0000u);
    return (int)sig_accum;
}
