/* Startup & Trap Stub for CV32E40P Integration Testbench */
.option norvc

.section .vectors, "ax"
.globl _trap_handler
_trap_handler:
    /* Write fatal trap marker to mailbox FAIL_CODE (0xF008) & DONE (0xF00C) */
    lui   t0, 0xF
    li    t1, 0xDEADBAD0
    sw    t1, 0x008(t0)
    li    t1, 0xDEADFFFF
    sw    t1, 0x00C(t0)
_trap_wait:
    wfi
    jal   zero, _trap_wait

.section .text.init, "ax"
.globl _start
_start:
    /* Initialize registers cleanly to eliminate any X-propagation hazard */
    li   x1,  0
    li   x2,  0x00003FF0   /* sp at top of 0x3000..0x3FFF stack region */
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

    /* Clear .bss if present */
    la   t0, __bss_start
    la   t1, __bss_end
    bgeu t0, t1, _bss_done
_bss_loop:
    sw   zero, 0(t0)
    addi t0, t0, 4
    bltu t0, t1, _bss_loop
_bss_done:

    /* Call main(void) -> returns final signature in a0 */
    jal  ra, main

    /* Write DONE marker (0xACED0001) after main stores SIGNATURE */
    lui  t0, 0xF
    li   t1, 0xACED0001
    sw   t1, 0x00C(t0)

    /* Enter clean sleep state so caches/arbs can drain */
    wfi
_park:
    jal  zero, _park
