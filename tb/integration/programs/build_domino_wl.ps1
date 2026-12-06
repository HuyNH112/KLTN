# Build Domino Prefetcher Evaluation Firmware (WL-1 .. WL-4)
$ErrorActionPreference = "Stop"

$gccBin = "C:\riscv-gcc\bin"
$gcc    = Join-Path $gccBin "riscv-none-elf-gcc.exe"
$objdmp = Join-Path $gccBin "riscv-none-elf-objdump.exe"
$objcpy = Join-Path $gccBin "riscv-none-elf-objcopy.exe"

$progDir = "C:\KLTN\work\tb\integration\programs"
$elf     = Join-Path $progDir "test_domino_wl.elf"
$bin     = Join-Path $progDir "test_domino_wl.bin"
$dump    = Join-Path $progDir "test_domino_wl.dump"
$hex64   = Join-Path $progDir "test_domino_wl_64b.hex"

& $gcc `
  -march=rv32i_zicsr -mabi=ilp32 -O2 -Wall -Wextra -Werror `
  -ffreestanding -nostdlib -nostartfiles `
  "-T$progDir\smoke_common.ld" `
  "$progDir\smoke_crt0.S" `
  "$progDir\test_domino_wl.c" `
  -o $elf

if ($LASTEXITCODE -ne 0) { throw "GCC compilation failed" }

& $objdmp -d -S $elf | Out-File -FilePath $dump -Encoding utf8
& $objcpy -O binary $elf $bin

python -c @"
from pathlib import Path
data = Path(r'$bin').read_bytes()
total_bytes = 128 * 1024
if len(data) > total_bytes:
    raise RuntimeError(f'Binary too large: {len(data)} > {total_bytes}')
padded = data + b'\x00' * (total_bytes - len(data))
lines = [f'{int.from_bytes(padded[i:i+8], \"little\"):016x}\n' for i in range(0, total_bytes, 8)]
Path(r'$hex64').write_text(''.join(lines), encoding='ascii')
print(f'Built {len(data)} bytes -> {len(lines)} x 64-bit lines in test_domino_wl_64b.hex')
"@
