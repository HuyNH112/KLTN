# Build RV32IM integration firmware and emit 64-bit & 32-bit HEX images for AXI4 Slave RAM
$ErrorActionPreference = "Stop"

$gccBin = "C:\riscv-gcc\bin"
$gcc    = Join-Path $gccBin "riscv-none-elf-gcc.exe"
$objdmp = Join-Path $gccBin "riscv-none-elf-objdump.exe"
$objcpy = Join-Path $gccBin "riscv-none-elf-objcopy.exe"

$progDir = "C:\KLTN\work\tb\integration\programs"
$elf     = Join-Path $progDir "test_int_suite.elf"
$bin     = Join-Path $progDir "test_int_suite.bin"
$dump    = Join-Path $progDir "test_int_suite.dump"
$hex64   = Join-Path $progDir "test_int_suite_64b.hex"

& $gcc `
  -march=rv32i -mabi=ilp32 -O2 -Wall -Wextra -Werror `
  -ffreestanding -nostdlib -nostartfiles `
  "-T$progDir\int_common.ld" `
  "$progDir\crt0_int.S" `
  "$progDir\test_int_suite.c" `
  -o $elf

if ($LASTEXITCODE -ne 0) { throw "GCC compilation failed" }

& $objdmp -d -S $elf | Out-File -FilePath $dump -Encoding utf8
& $objcpy -O binary $elf $bin

# Convert binary (starting at LMA 0x00000000) to full 128 KB (16384 x 64-bit little-endian hex lines)
python -c @"
from pathlib import Path
data = Path(r'$bin').read_bytes()
total_bytes = 128 * 1024
if len(data) > total_bytes:
    raise RuntimeError(f'Binary too large: {len(data)} > {total_bytes}')
padded = data + b'\x00' * (total_bytes - len(data))
lines = []
for i in range(0, total_bytes, 8):
    w = int.from_bytes(padded[i:i+8], 'little')
    lines.append(f'{w:016x}\n')
Path(r'$hex64').write_text(''.join(lines), encoding='ascii')
print(f'Built {len(data)} bytes -> {len(lines)} x 64-bit lines in test_int_suite_64b.hex')
"@
