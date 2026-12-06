import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Polygon, Circle, FancyArrowPatch

OUT_DIR = r"D:\antigravity\thesis_word\src\main\figures"
os.makedirs(OUT_DIR, exist_ok=True)

# Strict Monochrome Palette (matching Thông Lê, Bùi Hồng Hà, Trần Xuân Thảo)
BLK   = "#000000"
DARK  = "#222222"
GRAY  = "#555555"
LGRAY = "#EBEBEB"   # subtle header / grouping fill
VLGRY = "#F7F7F7"   # very faint container fill
WHT   = "#FFFFFF"

plt.rcParams.update({
    "font.family": "serif",
    "font.serif": ["Times New Roman", "DejaVu Serif"],
    "figure.facecolor": WHT,
    "savefig.facecolor": WHT,
    "mathtext.fontset": "stix",
})

def setup_ax(w, h):
    fig, ax = plt.subplots(figsize=(w, h), dpi=300)
    ax.set_xlim(0, w)
    ax.set_ylim(0, h)
    ax.axis("off")
    return fig, ax

def rect(ax, x, y, w, h, label="", fc=WHT, ec=BLK, lw=1.1, ls="-",
         fs=9.5, bold=False, clk=False, va="center", ha="center",
         pad=0.14, rot=0, z=2):
    r = Rectangle((x, y), w, h, facecolor=fc, edgecolor=ec, linewidth=lw, linestyle=ls, zorder=z)
    ax.add_patch(r)
    if clk:
        tri = Polygon(
            [(x + w/2 - 0.10, y), (x + w/2 + 0.10, y), (x + w/2, y + 0.14)],
            closed=True, facecolor=WHT, edgecolor=ec, linewidth=0.95, zorder=z+1
        )
        ax.add_patch(tri)
    if label:
        tx = x + w/2 if ha == "center" else (x + pad if ha == "left" else x + w - pad)
        ty = y + h/2 + (0.04 if clk and va == "center" else 0)
        if va == "top":
            ty = y + h - pad
        elif va == "bottom":
            ty = y + pad
        ax.text(tx, ty, label, ha=ha, va=va, fontsize=fs,
                fontweight="bold" if bold else "normal",
                color=BLK, rotation=rot, linespacing=1.22, zorder=z+2)

def wire(ax, pts, arrow="end", ls="-", lw=1.0, color=BLK, label=None,
         lpos=None, lha="center", lva="bottom", lfs=8.5, italic=False, z=4):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    if len(pts) > 2:
        ax.plot(xs[:-1], ys[:-1], color=color, lw=lw, ls=ls, zorder=z)
    p0, p1 = pts[-2], pts[-1]
    if arrow == "end":
        ax.annotate("", xy=p1, xytext=p0,
                    arrowprops=dict(arrowstyle="-|>,head_length=0.50,head_width=0.25",
                                    color=color, lw=lw, ls=ls, shrinkA=0, shrinkB=0), zorder=z+1)
    elif arrow == "both":
        ax.annotate("", xy=p1, xytext=p0,
                    arrowprops=dict(arrowstyle="<|-|>,head_length=0.50,head_width=0.25",
                                    color=color, lw=lw, ls=ls, shrinkA=0, shrinkB=0), zorder=z+1)
    else:
        ax.plot([p0[0], p1[0]], [p0[1], p1[1]], color=color, lw=lw, ls=ls, zorder=z)
    if label and lpos:
        ax.text(lpos[0], lpos[1], label, ha=lha, va=lva, fontsize=lfs,
                fontstyle="italic" if italic else "normal", color=BLK,
                bbox=dict(facecolor=WHT, edgecolor="none", pad=0.6), zorder=z+3)

def dot(ax, x, y, r=0.045, z=6):
    ax.add_patch(Circle((x, y), r, facecolor=BLK, edgecolor=BLK, zorder=z))

def xor_gate(ax, cx, cy, r=0.22, z=4):
    ax.add_patch(Circle((cx, cy), r, facecolor=WHT, edgecolor=BLK, linewidth=1.15, zorder=z))
    ax.plot([cx - r*0.72, cx + r*0.72], [cy, cy], color=BLK, lw=1.05, zorder=z+1)
    ax.plot([cx, cx], [cy - r*0.72, cy + r*0.72], color=BLK, lw=1.05, zorder=z+1)

def mux_trap(ax, x, y, w, h, label="MUX", fs=8.5, z=4):
    poly = Polygon(
        [(x, y), (x + w, y + 0.16*h), (x + w, y + 0.84*h), (x, y + h)],
        closed=True, facecolor=WHT, edgecolor=BLK, linewidth=1.15, zorder=z
    )
    ax.add_patch(poly)
    ax.text(x + w*0.46, y + h/2, label, ha="center", va="center",
            fontsize=fs, fontweight="bold", color=BLK, zorder=z+1)

def block_arrow(ax, x1, x2, y, h=0.34, head_w=0.30, label="", fs=8.8, fc=WHT, z=3):
    """Wide monochrome block arrow from x1 to x2 centered at y."""
    hh = h / 2.0
    if x2 > x1:
        pts = [
            (x1, y - hh*0.62), (x2 - head_w, y - hh*0.62), (x2 - head_w, y - hh),
            (x2, y), (x2 - head_w, y + hh), (x2 - head_w, y + hh*0.62), (x1, y + hh*0.62)
        ]
        tx = (x1 + x2 - head_w) / 2.0
    else:
        pts = [
            (x1, y - hh*0.62), (x2 + head_w, y - hh*0.62), (x2 + head_w, y - hh),
            (x2, y), (x2 + head_w, y + hh), (x2 + head_w, y + hh*0.62), (x1, y + hh*0.62)
        ]
        tx = (x1 + x2 + head_w) / 2.0
    ax.add_patch(Polygon(pts, closed=True, facecolor=fc, edgecolor=BLK, linewidth=1.05, zorder=z))
    if label:
        ax.text(tx, y, label, ha="center", va="center", fontsize=fs, fontweight="bold", color=BLK, zorder=z+1)

def stacked_cards(ax, x, y, w, h, label="Sequence", fs=9.0, z=3):
    """Stacked card icon like Thông Lê Hình 3-11 for UVM Sequence."""
    for dx, dy in [(0.14, 0.14), (0.07, 0.07)]:
        ax.add_patch(Rectangle((x + dx, y + dy), w, h, facecolor=WHT, edgecolor=BLK, linewidth=1.0, zorder=z))
    ax.add_patch(Rectangle((x, y), w, h, facecolor=WHT, edgecolor=BLK, linewidth=1.15, zorder=z+1))
    ax.text(x + w/2, y + h/2, label, ha="center", va="center", fontsize=fs, fontweight="bold", color=BLK, zorder=z+2)

def table_grid(ax, x, y, w, h, title, cols, rows=3, fs=8.3, z=3):
    """Draw a monochrome memory table grid with shaded header and ellipsis row."""
    # Outer title bar above table
    ax.text(x + w/2, y + h + 0.10, title, ha="center", va="bottom",
            fontsize=9.3, fontweight="bold", color=BLK, zorder=z+2)
    n_tot = rows + 1
    rh = h / n_tot
    col_ws = [w * c[1] for c in cols]
    # Header row
    cx = x
    for cname, cw_frac in cols:
        cw = w * cw_frac
        ax.add_patch(Rectangle((cx, y + h - rh), cw, rh, facecolor=LGRAY, edgecolor=BLK, linewidth=0.95, zorder=z))
        ax.text(cx + cw/2, y + h - rh/2, cname, ha="center", va="center",
                fontsize=fs, fontweight="bold", color=BLK, zorder=z+1)
        cx += cw
    # Data rows
    for r_i in range(rows):
        ry = y + h - (r_i + 2) * rh
        cx = x
        for c_i, (_, cw_frac) in enumerate(cols):
            cw = w * cw_frac
            ax.add_patch(Rectangle((cx, ry), cw, rh, facecolor=WHT, edgecolor=BLK, linewidth=0.85, zorder=z))
            if r_i == rows - 1:
                ax.text(cx + cw/2, ry + rh/2, "...", ha="center", va="center", fontsize=fs, color=GRAY, zorder=z+1)
            elif r_i == 0 and c_i == 0:
                ax.text(cx + cw/2, ry + rh/2, "1", ha="center", va="center", fontsize=fs-0.3, color=BLK, zorder=z+1)
            cx += cw

# =========================================================================
# HÌNH 2.2.3: Kiến trúc khối điều khiển HPDcache (Edge-Port Style - Thông Lê H3-2)
# =========================================================================
def draw_2_2_3():
    fig, ax = setup_ax(9.6, 4.8)

    # Outer HPDcache sharp container
    rect(ax, 1.50, 0.25, 6.60, 4.30, fc=WHT, ec=BLK, lw=1.35, z=1)
    ax.text(4.80, 4.33, "HPDcache (L1 Data Cache)", ha="center", va="center",
            fontsize=10.5, fontweight="bold", color=BLK, zorder=4)

    # Left & Right rotated edge-interface strips (Thông Lê Hình 3-2 signature)
    rect(ax, 1.50, 0.25, 0.52, 3.85, "Core Request Ports (P0, P1)", fc=LGRAY, ec=BLK, lw=1.05, fs=8.6, bold=True, rot=90, z=2)
    rect(ax, 7.58, 0.25, 0.52, 3.85, "AXI4 Memory Interface", fc=LGRAY, ec=BLK, lw=1.05, fs=8.6, bold=True, rot=90, z=2)

    # External requesters / memory
    rect(ax, 0.15, 2.75, 0.95, 0.95, "Port 0\n(LSU)", fc=WHT, ec=BLK, lw=1.1, fs=9.0, bold=True)
    rect(ax, 0.15, 1.05, 0.95, 0.95, "Port 1\n(Prefetch)", fc=WHT, ec=BLK, lw=1.1, fs=9.0, bold=True)
    rect(ax, 8.50, 1.45, 0.95, 1.85, "L2\nMemory", fc=WHT, ec=BLK, lw=1.1, fs=9.2, bold=True)

    # Top controller strip inside HPDcache
    rect(ax, 2.24, 3.52, 5.12, 0.52, "HPDcache Controller", fc=VLGRY, ec=BLK, lw=1.1, fs=9.3, bold=True)

    # Internal core blocks (3 columns, crisp sharp rectangles, minimalist labels)
    # Col 1: Arbiter & RTAB
    rect(ax, 2.24, 2.02, 1.32, 1.15, "Core\nArbiter", fc=WHT, ec=BLK, lw=1.1, fs=9.2, bold=True)
    rect(ax, 2.24, 0.55, 1.32, 0.95, "RTAB", fc=WHT, ec=BLK, lw=1.1, fs=9.2, bold=True, clk=True)

    # Col 2: Tag/PLRU & Data SRAM
    rect(ax, 4.00, 2.02, 1.62, 1.15, "Tag & PLRU\nArray", fc=WHT, ec=BLK, lw=1.1, fs=9.2, bold=True, clk=True)
    rect(ax, 4.00, 0.55, 1.62, 1.05, "Data SRAM\nArray", fc=WHT, ec=BLK, lw=1.1, fs=9.2, bold=True, clk=True)

    # Col 3: MSHR & WBUF
    rect(ax, 6.06, 2.12, 1.30, 1.05, "MSHR", fc=WHT, ec=BLK, lw=1.1, fs=9.3, bold=True, clk=True)
    rect(ax, 6.06, 0.55, 1.30, 1.05, "WBUF", fc=WHT, ec=BLK, lw=1.1, fs=9.3, bold=True, clk=True)

    # External connections
    wire(ax, [(1.10, 3.22), (1.50, 3.22)], arrow="both")
    wire(ax, [(1.10, 1.52), (1.50, 1.52)], arrow="both")
    wire(ax, [(8.10, 2.70), (8.50, 2.70)], arrow="both", label="Read", lpos=(8.30, 2.78), lfs=8.0)
    wire(ax, [(8.10, 1.95), (8.50, 1.95)], arrow="both", label="Write", lpos=(8.30, 2.03), lfs=8.0)

    # Edge strips to internal blocks
    wire(ax, [(2.02, 2.60), (2.24, 2.60)], arrow="both")
    wire(ax, [(7.36, 2.64), (7.58, 2.64)], arrow="both")
    wire(ax, [(7.36, 1.08), (7.58, 1.08)], arrow="both")

    # Internal interconnections
    wire(ax, [(2.90, 2.02), (2.90, 1.50)], arrow="both", label="Replay", lpos=(3.26, 1.72), lfs=7.8, italic=True)
    wire(ax, [(3.56, 2.68), (4.00, 2.68)], label="Lookup", lpos=(3.78, 2.76), lfs=7.8, italic=True)
    wire(ax, [(3.56, 2.30), (3.76, 2.30), (3.76, 1.08), (4.00, 1.08)])
    wire(ax, [(4.81, 2.02), (4.81, 1.60)], arrow="both", label="Hit/Way", lpos=(5.20, 1.77), lfs=7.8, italic=True)
    wire(ax, [(5.62, 2.72), (6.06, 2.72)], label="Miss", lpos=(5.84, 2.80), lfs=7.8, italic=True)
    wire(ax, [(5.62, 1.08), (6.06, 1.08)], label="Write", lpos=(5.84, 1.16), lfs=7.8, italic=True)
    # Refill arrow from MSHR back to Data SRAM
    wire(ax, [(6.71, 2.12), (6.71, 1.85), (5.84, 1.85), (5.84, 1.36), (5.62, 1.36)],
         label="Refill", lpos=(6.28, 1.89), lfs=7.8, italic=True)
    # Controller drops
    for cx in (2.90, 4.81, 6.71):
        wire(ax, [(cx, 3.52), (cx, 3.17)], arrow="end", lw=0.85, ls="--")

    p = os.path.join(OUT_DIR, "hinh_2_2_3_hpdcache_arch.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 2.3.2: Cấu trúc bảng lưới MHT-1, MHT-2 & cổng XOR (Domino)
# =========================================================================
def draw_2_3_2():
    fig, ax = setup_ax(9.8, 4.7)

    # Top Trigger Address Bit-Field Bar (Thông Lê Hình 2-3 style)
    rect(ax, 0.25, 3.92, 1.25, 0.42, "Tag", fc=WHT, ec=BLK, lw=1.0, fs=8.8, bold=True)
    rect(ax, 1.50, 3.92, 0.78, 0.42, "Index", fc=LGRAY, ec=BLK, lw=1.0, fs=8.8, bold=True)
    rect(ax, 2.28, 3.92, 0.62, 0.42, "Offset", fc=WHT, ec=BLK, lw=1.0, fs=8.5)
    ax.text(1.57, 4.42, "Trigger Address (A)", ha="center", va="bottom", fontsize=9.2, fontweight="bold")

    # History Registers (DFF style with clock triangles)
    rect(ax, 0.55, 2.42, 1.45, 0.68, "PreMiss", fc=WHT, ec=BLK, lw=1.1, fs=9.2, bold=True, clk=True)
    rect(ax, 0.55, 1.15, 1.45, 0.68, "Pre2Miss", fc=WHT, ec=BLK, lw=1.1, fs=9.2, bold=True, clk=True)

    # Genuine IEEE XOR Gate (circle with +)
    xor_gate(ax, 3.05, 1.15, r=0.23)
    ax.text(3.05, 0.76, "XOR Hash", ha="center", va="top", fontsize=8.3, fontstyle="italic")

    # Two Memory Table Grids: MHT-1 & MHT-2
    table_grid(ax, 4.10, 2.58, 3.15, 1.42, "MHT-1 (Order-1, 2-way)",
               [("V", 0.14), ("Tag(A)", 0.40), ("Pred Addr", 0.46)], rows=3, fs=8.3)
    table_grid(ax, 4.10, 0.42, 3.15, 1.48, "MHT-2 (Order-2, Direct)",
               [("V", 0.12), ("Tag1", 0.26), ("Tag2", 0.26), ("Pred Addr", 0.36)], rows=3, fs=8.2)

    # Priority Trapezoid MUX
    mux_trap(ax, 7.82, 1.62, 0.64, 1.38, "MUX\n2>1", fs=8.2)

    # Output block
    rect(ax, 8.88, 1.96, 0.80, 0.70, "Prefetch\nAddr", fc=LGRAY, ec=BLK, lw=1.1, fs=8.5, bold=True)

    # Routing wires (clean orthogonal, no crossings over labels)
    # Trigger A down to PreMiss, MHT-1, and XOR
    wire(ax, [(1.28, 3.92), (1.28, 3.10)], arrow="end")
    dot(ax, 1.28, 3.52)
    wire(ax, [(1.28, 3.52), (4.10, 3.52)], arrow="end", label="A (Lookup)", lpos=(2.85, 3.58), lfs=8.2, italic=True)
    dot(ax, 2.52, 3.52)
    wire(ax, [(2.52, 3.52), (2.52, 1.15), (2.82, 1.15)], arrow="end")

    # PreMiss -> Pre2Miss and XOR
    wire(ax, [(1.28, 2.42), (1.28, 1.83)], arrow="end", label="Shift", lpos=(1.60, 2.08), lfs=7.8, italic=True)
    wire(ax, [(2.00, 2.76), (3.05, 2.76), (3.05, 1.38)], arrow="end", label="PreMiss", lpos=(3.48, 2.38), lfs=8.0, italic=True)

    # Pre2Miss dashed recording path to MHT-2
    wire(ax, [(2.00, 1.49), (2.32, 1.49), (2.32, 1.68), (4.10, 1.68)], arrow="end", ls="--",
         label="Record", lpos=(3.55, 1.74), lfs=7.8, italic=True)

    # XOR output -> MHT-2
    wire(ax, [(3.28, 1.15), (4.10, 1.15)], arrow="end", label="Idx", lpos=(3.68, 1.21), lfs=8.0, italic=True)

    # Tables -> MUX
    wire(ax, [(7.25, 3.25), (7.54, 3.25), (7.54, 2.66), (7.82, 2.66)], arrow="end", label="Hit1", lpos=(7.52, 3.31), lfs=7.8, italic=True)
    wire(ax, [(7.25, 1.15), (7.54, 1.15), (7.54, 1.96), (7.82, 1.96)], arrow="end", label="Hit2", lpos=(7.52, 0.96), lfs=7.8, italic=True)

    # MUX -> Output
    wire(ax, [(8.46, 2.31), (8.88, 2.31)], arrow="end")

    p = os.path.join(OUT_DIR, "hinh_2_3_2_domino_mht.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 2.4.2: Kiến trúc 5 kênh AXI4 + Giản đồ thời gian bắt tay (Thông Lê + Thảo)
# =========================================================================
def draw_2_4_2():
    fig, ax = setup_ax(9.6, 5.4)

    # ---- PART (a): 5 Independent Channels with wide monochrome block arrows ----
    ax.text(4.80, 5.18, "(a) Năm kênh giao dịch độc lập", ha="center", va="center",
            fontsize=9.8, fontweight="bold")
    rect(ax, 0.35, 2.70, 1.85, 2.25, "AXI4\nMaster", fc=LGRAY, ec=BLK, lw=1.2, fs=10.2, bold=True)
    rect(ax, 7.40, 2.70, 1.85, 2.25, "AXI4\nSlave",  fc=LGRAY, ec=BLK, lw=1.2, fs=10.2, bold=True)

    ch_specs = [
        (4.68, 2.20, 7.40, "AR (Read Address)",  WHT),
        (4.24, 7.40, 2.20, "R (Read Data)",      VLGRY),
        (3.80, 2.20, 7.40, "AW (Write Address)", WHT),
        (3.36, 2.20, 7.40, "W (Write Data)",     WHT),
        (2.92, 7.40, 2.20, "B (Write Response)", VLGRY),
    ]
    for cy, x1, x2, lbl, fc in ch_specs:
        block_arrow(ax, x1, x2, cy, h=0.33, head_w=0.34, label=lbl, fs=8.6, fc=fc)

    # ---- PART (b): Monochrome Handshake Timing Diagram (Trần Xuân Thảo H4.6 style) ----
    ax.text(4.80, 2.38, "(b) Giản đồ thời gian bắt tay VALID / READY (truyền cụm)", ha="center", va="center",
            fontsize=9.8, fontweight="bold")
    rect(ax, 0.35, 0.16, 8.90, 2.04, fc=WHT, ec=BLK, lw=1.0, z=1)

    # Time grid: 6 clock cycles (T0..T5) from x=1.75 to x=8.95 (dx=1.20)
    x0, dx = 1.75, 1.20
    for i in range(7):
        tx = x0 + i * dx
        ax.plot([tx, tx], [0.24, 2.12], color="#BBBBBB", lw=0.65, ls=":", zorder=2)

    # Shade active handshake rising edges at T2, T4, T5
    for beat_i, b_lbl in [(2, "Beat 0"), (4, "Beat 1"), (5, "Beat N")]:
        bx = x0 + beat_i * dx
        ax.add_patch(Rectangle((bx - dx, 0.24), dx, 1.88, facecolor="#F0F0F0", edgecolor="none", zorder=1))
        ax.text(bx - dx/2, 2.07, b_lbl, ha="center", va="top", fontsize=7.6, fontstyle="italic", color=DARK, zorder=4)

    # Signal labels on left
    sigs = [("ACLK", 1.72), ("VALID", 1.32), ("READY", 0.92), ("DATA", 0.52)]
    for sname, sy in sigs:
        ax.text(1.58, sy + 0.09, sname, ha="right", va="center", fontsize=8.8, fontweight="bold", color=BLK, zorder=4)

    # 1) ACLK square wave
    cy = 1.68; ch = 0.22
    clk_x, clk_y = [x0], [cy]
    for i in range(6):
        t = x0 + i * dx
        clk_x += [t, t + dx*0.5, t + dx*0.5, t + dx]
        clk_y += [cy + ch, cy + ch, cy, cy]
    ax.plot(clk_x, clk_y, color=BLK, lw=1.05, zorder=4)

    # 2) VALID: 0 on T0, 1 on T1..T5
    vy = 1.28; vh = 0.22
    ax.plot([x0, x0+dx, x0+dx, x0+5.6*dx, x0+5.6*dx, x0+6*dx],
            [vy, vy, vy+vh, vy+vh, vy, vy], color=BLK, lw=1.1, zorder=4)

    # 3) READY: 0 on T0..T1, 1 on T1..T2, 0 on T2..T3 (wait), 1 on T3..T5
    ry = 0.88; rh = 0.22
    ax.plot([x0, x0+dx, x0+dx, x0+2*dx, x0+2*dx, x0+3*dx, x0+3*dx, x0+5.6*dx, x0+5.6*dx, x0+6*dx],
            [ry, ry, ry+rh, ry+rh, ry, ry, ry+rh, ry+rh, ry, ry], color=BLK, lw=1.1, zorder=4)

    # 4) DATA bus hexagons (D0 during T1..T2, D1 during T2..T4, DN + LAST during T4..T5)
    dy_lo, dy_hi = 0.42, 0.68
    dy_m = (dy_lo + dy_hi) / 2.0
    def bus_seg(xa, xb, txt):
        sl = 0.08
        pts = [(xa, dy_m), (xa+sl, dy_hi), (xb-sl, dy_hi), (xb, dy_m), (xb-sl, dy_lo), (xa+sl, dy_lo)]
        ax.add_patch(Polygon(pts, closed=True, facecolor=WHT, edgecolor=BLK, lw=1.0, zorder=4))
        ax.text((xa+xb)/2, dy_m, txt, ha="center", va="center", fontsize=8.0, fontweight="bold", color=BLK, zorder=5)

    ax.plot([x0, x0+dx], [dy_m, dy_m], color=BLK, lw=0.9, zorder=4)
    bus_seg(x0+dx, x0+2*dx, "D0")
    bus_seg(x0+2*dx, x0+4*dx, "D1 (Wait)")
    bus_seg(x0+4*dx, x0+5.6*dx, "DN (LAST)")
    ax.plot([x0+5.6*dx, x0+6*dx], [dy_m, dy_m], color=BLK, lw=0.9, zorder=4)

    p = os.path.join(OUT_DIR, "hinh_2_4_2_axi4_5ch.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 2.5.1: Kiến trúc phân tầng UVM 1.1d chuẩn (Thông Lê Hình 3-11 style)
# =========================================================================
def draw_2_5_1():
    fig, ax = setup_ax(9.6, 5.0)

    # Outer Testbench frame
    rect(ax, 0.25, 0.20, 9.10, 4.62, fc=WHT, ec=BLK, lw=1.35, z=1)
    ax.text(0.42, 4.62, "Testbench (uvm_test)", ha="left", va="center", fontsize=10.0, fontweight="bold")

    # uvm_env nested frame
    rect(ax, 0.48, 1.38, 8.64, 3.04, fc=VLGRY, ec=BLK, lw=1.1, ls="--", z=1)
    ax.text(0.64, 4.24, "uvm_env", ha="left", va="center", fontsize=9.6, fontweight="bold")

    # Stacked Sequence cards at top-left inside env
    stacked_cards(ax, 0.72, 3.36, 1.65, 0.56, "uvm_sequence", fs=8.8, z=3)

    # Active Agent frame
    rect(ax, 0.72, 1.56, 3.55, 1.56, fc=WHT, ec=BLK, lw=1.1, z=2)
    ax.text(4.12, 2.94, "Active Agent", ha="right", va="center", fontsize=9.0, fontweight="bold", zorder=4)
    rect(ax, 0.90, 2.26, 1.48, 0.50, "uvm_sequencer", fc=WHT, ec=BLK, lw=1.0, fs=8.5, z=3)
    rect(ax, 0.90, 1.66, 1.48, 0.46, "uvm_driver",    fc=WHT, ec=BLK, lw=1.0, fs=8.7, z=3)
    rect(ax, 2.62, 1.66, 1.48, 0.58, "uvm_monitor",   fc=WHT, ec=BLK, lw=1.0, fs=8.7, z=3)

    # Passive Agent frame
    rect(ax, 4.52, 1.56, 1.75, 1.56, fc=WHT, ec=BLK, lw=1.1, z=2)
    ax.text(4.66, 2.94, "Passive Agent", ha="left", va="center", fontsize=9.0, fontweight="bold", zorder=4)
    rect(ax, 4.70, 1.66, 1.40, 0.58, "uvm_monitor",   fc=WHT, ec=BLK, lw=1.0, fs=8.7, z=3)

    # Right Analysis boxes
    rect(ax, 6.72, 3.08, 2.16, 0.84, "uvm_scoreboard", fc=WHT, ec=BLK, lw=1.15, fs=9.2, bold=True, z=3)
    rect(ax, 6.72, 1.74, 2.16, 0.84, "Coverage &\nCollector", fc=WHT, ec=BLK, lw=1.15, fs=9.0, bold=True, z=3)

    # Bottom DUT & SVA
    rect(ax, 0.72, 0.42, 5.55, 0.64, "Virtual Interface (vif)  &  DUT", fc=LGRAY, ec=BLK, lw=1.25, fs=9.6, bold=True, z=3)
    rect(ax, 6.72, 0.42, 2.16, 0.64, "SVA Checker", fc=WHT, ec=BLK, lw=1.15, fs=9.2, bold=True, z=3)

    # Connections
    wire(ax, [(1.54, 3.36), (1.54, 2.76)], arrow="end", label="Item", lpos=(1.86, 3.16), lfs=7.8, italic=True)
    wire(ax, [(1.64, 2.26), (1.64, 2.12)], arrow="end")
    wire(ax, [(1.64, 1.66), (1.64, 1.06)], arrow="end", label="Drive", lpos=(1.32, 1.18), lfs=8.0, italic=True)
    wire(ax, [(3.36, 1.06), (3.36, 1.66)], arrow="end", label="Sample", lpos=(3.72, 1.18), lfs=8.0, italic=True)
    wire(ax, [(5.40, 1.06), (5.40, 1.66)], arrow="end", label="Sample", lpos=(5.76, 1.18), lfs=8.0, italic=True)

    # TLM analysis bus
    wire(ax, [(3.36, 2.24), (3.36, 2.58), (6.46, 2.58), (6.46, 3.50), (6.72, 3.50)], arrow="end",
         label="TLM Analysis", lpos=(5.38, 2.65), lfs=8.0, italic=True)
    wire(ax, [(5.40, 2.24), (5.40, 2.58)], arrow="none")
    dot(ax, 5.40, 2.58)
    dot(ax, 6.46, 2.58)
    wire(ax, [(6.46, 2.58), (6.46, 2.16), (6.72, 2.16)], arrow="end")

    # DUT -> SVA bind
    wire(ax, [(6.27, 0.74), (6.72, 0.74)], arrow="end", ls="--", label="bind", lpos=(6.49, 0.80), lfs=7.8, italic=True)

    p = os.path.join(OUT_DIR, "hinh_2_5_1_uvm_arch.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

if __name__ == "__main__":
    draw_2_2_3()
    draw_2_3_2()
    draw_2_4_2()
    draw_2_5_1()
