/* Linker script for CV32E40P + ICache + HPDcache Pre-UVM Protocol Smoke Suite */
ENTRY(_start)

MEMORY
{
  RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 128K
}

SECTIONS
{
  .vectors 0x00000000 :
  {
    KEEP(*(.vectors))
  } > RAM

  .text.init 0x00000100 :
  {
    KEEP(*(.text.init))
  } > RAM
  . = ASSERT(. <= 0x00000200, "ERROR: .text.init overlaps .smk_mtvec (0x200)");

  .smk_mtvec 0x00000200 :
  {
    KEEP(*(.smk_mtvec))
  } > RAM
  . = ASSERT(. <= 0x00000380, "ERROR: .smk_mtvec overlaps .smk_dm_halt (0x380)");

  .smk_dm_halt 0x00000380 :
  {
    KEEP(*(.smk_dm_halt))
  } > RAM
  . = ASSERT(. <= 0x00000400, "ERROR: .smk_dm_halt overlaps .ic_patch (0x400)");

  .ic_patch 0x00000400 :
  {
    KEEP(*(.ic_patch))
  } > RAM

  .ic_err_line 0x00000480 :
  {
    KEEP(*(.ic_err_line))
  } > RAM

  .text 0x00000500 :
  {
    *(.text .text.*)
    . = ALIGN(8);
  } > RAM
  . = ASSERT(. <= 0x00003000, "ERROR: .text overlaps stack (0x3000)");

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
  . = ASSERT(__bss_end <= 0x00005000, "ERROR: data/bss overlaps test RAM arena (0x5000)");
}
