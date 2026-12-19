import os

hex_in = r'C:\KLTN\work\tb\integration\programs\test_int_suite_64b.hex'
out_dir = r'C:\KLTN\work\fpga\soc_de10'
os.makedirs(out_dir, exist_ok=True)

with open(hex_in, 'r', encoding='utf-8') as f:
    words = [ln.strip() for ln in f if ln.strip()]

depth = len(words)
assert depth == 16384, f'Expected 16384 64-bit words (128 KB), got {depth}'

# 1. Generate 64-bit combined MIF (for reference)
mif64 = os.path.join(out_dir, 'test_int_suite_64b.mif')
with open(mif64, 'w', encoding='utf-8', newline='\n') as f:
    f.write(f'DEPTH = {depth};\nWIDTH = 64;\nADDRESS_RADIX = HEX;\nDATA_RADIX = HEX;\nCONTENT\nBEGIN\n')
    for addr, w in enumerate(words):
        if w != '0000000000000000':
            f.write(f'  {addr:04X} : {w.upper()};\n')
    f.write('END;\n')

# 2. Generate 8 byte-lane MIF files + 8 byte-lane HEX files (for both Quartus M10K & QuestaSim)
for b in range(8):
    mif_b = os.path.join(out_dir, f'test_int_suite_b{b}.mif')
    hex_b = os.path.join(out_dir, f'test_int_suite_b{b}.hex')
    with open(mif_b, 'w', encoding='utf-8', newline='\n') as fm, \
         open(hex_b, 'w', encoding='utf-8', newline='\n') as fh:
        fm.write(f'DEPTH = {depth};\nWIDTH = 8;\nADDRESS_RADIX = HEX;\nDATA_RADIX = HEX;\nCONTENT\nBEGIN\n')
        fm.write(f'  [0000..{depth-1:04X}] : 00;\n')
        for addr, w in enumerate(words):
            w_pad = w.zfill(16).upper()
            # little-endian byte b: chars [14-2*b : 16-2*b]
            byte_hex = w_pad[14 - 2*b : 16 - 2*b]
            fh.write(byte_hex + '\n')
            if byte_hex != '00':
                fm.write(f'  {addr:04X} : {byte_hex};\n')
        fm.write('END;\n')

print(f'Generated 64-bit MIF + 8 byte-lane MIF/HEX files in {out_dir} (DEPTH={depth}, 128 KB)')
