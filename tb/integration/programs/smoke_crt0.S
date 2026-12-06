/* Startup, Vectored MTVEC (0x200), Debug Halt Stub (0x300) & Refill Targets */
.option norvc

.section .vectors, "ax"
.globl _default_trap
_default_trap:
    li    t0, 0x10000F00
    li    t1, 0xDEADBAD1
    sw    t1, 8(t0)
    li    t1, 0xDEADFFFF
    sw    t1, 12(t0)
_default_wait:
    wfi
    jal   zero, _default_wait

.section .text.init, "ax"
.globl _start
_start:
    li   x1,  0
    li   x2,  0x00003FF0
    li   x3,  0
    li   x4,  0
    li   x5,  0
    li   x6,  0
    li   x7,  0
    li   x8,  0
    li   x9,  0
    li   x10, 0
    li   x11, 0
    li   x12, 0
    li   x13, 0
    li   x14, 0
    li   x15, 0
    li   x16, 0
    li   x17, 0
    li   x18, 0
    li   x19, 0
    li   x20, 0
    li   x21, 0
    li   x22, 0
    li   x23, 0
    li   x24, 0
    li   x25, 0
    li   x26, 0
    li   x27, 0
    li   x28, 0
    li   x29, 0
    li   x30, 0
    li   x31, 0

    la   t0, __bss_start
    la   t1, __bss_end
    bgeu t0, t1, _smk_bss_done
_smk_bss_loop:
    sw   zero, 0(t0)
    addi t0, t0, 4
    bltu t0, t1, _smk_bss_loop
_smk_bss_done:

    jal  ra, main

    li   t0, 0x10000F00
    li   t1, 0xACED0002
    sw   t1, 12(t0)
    wfi
_smk_park:
    jal  zero, _smk_park

/* ========================================================================= */
/* 0x0000_0200: Vectored Trap Table (mtvec_addr_i = 0x0000_0200)             */
/*   Slot 0 (0x200): Exceptions -> _smk_exc_handler                          */
/*   Slots 1..31 (0x204..0x27C): Interrupts -> _smk_irq_handler              */
/* ========================================================================= */
.section .smk_mtvec, "ax"
.globl _smk_mtvec_table
_smk_mtvec_table:
    j _smk_exc_handler
    .rept 31
    j _smk_irq_handler
    .endr

_smk_exc_handler:
    addi sp, sp, -16
    sw   t0, 0(sp)
    sw   t1, 4(sp)
    lui  t1, 0x10000
    csrr t0, mcause
    sw   t0, 0x124(t1)       /* Log MMIO_EXC_MCAUSE */
    lw   t0, 0x120(t1)       /* Check MMIO_EXPECT_IC_ERR */
    beqz t0, _unexpected_exc
    sw   zero, 0x120(t1)     /* Clear MMIO_EXPECT_IC_ERR */
    li   t0, 1
    sw   t0, 0x128(t1)       /* Set MMIO_IC_ERR_TRAPPED = 1 */
    csrw mepc, ra            /* Skip failed _smk_ic_err_fn call cleanly */
    lw   t0, 0(sp)
    lw   t1, 4(sp)
    addi sp, sp, 16
    mret

_unexpected_exc:
    li   t1, 0x10000F00
    li   t0, 0xDEADBAD2
    sw   t0, 8(t1)
    li   t0, 0xDEADFFFF
    sw   t0, 12(t1)
_exc_spin:
    jal  zero, _exc_spin

_smk_irq_handler:
    addi sp, sp, -16
    sw   t0, 0(sp)
    sw   t1, 4(sp)
    csrr t0, mcause
    lui  t1, 0x10000
    sw   t0, 0x110(t1)       /* MMIO_IRQ_MCAUSE */
    lw   t0, 0x114(t1)       /* MMIO_IRQ_CNT++ */
    addi t0, t0, 1
    sw   t0, 0x114(t1)
    lw   t0, 0(sp)
    lw   t1, 4(sp)
    addi sp, sp, 16
    mret

/* ========================================================================= */
/* 0x0000_0300: Debug Mode Halt Stub (dm_halt_addr_i = 0x0000_0300)          */
/* ========================================================================= */
.section .smk_dm_halt, "ax"
.globl _smk_dm_halt
_smk_dm_halt:
    csrw 0x7b2, t0           /* dscratch0 */
    csrw 0x7b3, t1           /* dscratch1 */
    lui  t0, 0x10000
    li   t1, 0xD8600001
    sw   t1, 0x100(t0)       /* MMIO_DBG_SEEN = 0xD8600001 */
    li   t1, 40
_dbg_wait:
    addi t1, t1, -1
    bnez t1, _dbg_wait
    csrr t0, 0x7b2
    csrr t1, 0x7b3
    .word 0x7b200073         /* dret */

/* ========================================================================= */
/* 0x0000_0400: Self-modifying / Flushable ICache Target Line                */
/* ========================================================================= */
.section .ic_patch, "ax"
.globl _smk_ic_patch_fn
_smk_ic_patch_fn:
    addi a0, zero, 0x111
    ret

/* ========================================================================= */
/* 0x0000_0480: Isolated Cacheline for AXI ICache SLVERR Injection           */
/* ========================================================================= */
.section .ic_err_line, "ax"
.globl _smk_ic_err_fn
_smk_ic_err_fn:
    addi a0, zero, 0x5A
    ret
