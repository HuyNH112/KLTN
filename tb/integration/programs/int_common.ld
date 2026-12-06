/* Linker script for CV32E40P + ICache + HPDcache Full-System Integration TB */
/* Unified 128 KB RAM: 0x0000_0000 - 0x0001_FFFF */

ENTRY(_start)

MEMORY
{
  RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 128K
}

SECTIONS
{
  /* 0x0000_0000 - 0x0000_00FF: Trap vector handler */
  .vectors 0x00000000 :
  {
    KEEP(*(.vectors))
  } > RAM

  /* 0x0000_0100 - 0x0000_03FF: Cold boot entry (BOOT_ADDR = 0x100) */
  .text.init 0x00000100 :
  {
    KEEP(*(.text.init))
  } > RAM

  /* 0x0000_0400: ICache Set-16 Way A test target */
  .ic_way0 0x00000400 :
  {
    KEEP(*(.ic_way0))
  } > RAM

  /* 0x0000_0500 - 0x0000_13FF: Main test firmware code */
  .text 0x00000500 :
  {
    *(.text .text.*)
    . = ALIGN(8);
  } > RAM

  /* Must fit before .ic_way1 at 0x1400 */
  . = ASSERT(. <= 0x00001400, "ERROR: .text overlaps .ic_way1 (0x1400)");

  /* 0x0000_1400: ICache Set-16 Way B test target (4 KB stride) */
  .ic_way1 0x00001400 :
  {
    KEEP(*(.ic_way1))
  } > RAM

  /* 0x0000_2400: ICache Set-16 Way C eviction target (8 KB stride) */
  .ic_way2 0x00002400 :
  {
    KEEP(*(.ic_way2))
  } > RAM

  /* 0x0000_4000: Read-only & initialized data arrays preloaded in L2 AXI RAM */
  .rodata 0x00004000 :
  {
    *(.rodata .rodata.*)
    *(.srodata .srodata.*)
    . = ALIGN(8);
  } > RAM

  .data ALIGN(8) :
  {
    *(.data .data.*)
    *(.sdata .sdata.*)
    . = ALIGN(8);
  } > RAM

  .bss ALIGN(8) (NOLOAD) :
  {
    __bss_start = .;
    *(.bss .bss.*)
    *(.sbss .sbss.*)
    *(COMMON)
    . = ALIGN(8);
    __bss_end = .;
  } > RAM

  . = ASSERT(__bss_end <= 0x00005000, "ERROR: data/bss overlaps DCache arena (0x5000)");
}
