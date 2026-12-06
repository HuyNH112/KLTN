import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Polygon, Circle

OUT_DIR = r"D:\antigravity\thesis_word\src\main\figures"
os.makedirs(OUT_DIR, exist_ok=True)

BLK   = "#000000"
DARK  = "#222222"
GRAY  = "#666666"
LGRAY = "#EBEBEB"
VLGRY = "#F6F6F6"
WHT   = "#FFFFFF"

plt.rcParams.update({
    "font.family": "serif",
    "font.serif": ["Times New Roman", "DejaVu Serif"],
    "figure.facecolor": WHT,
    "savefig.facecolor": WHT,
})

def setup_ax(w, h):
    fig, ax = plt.subplots(figsize=(w, h), dpi=300)
    ax.set_xlim(0, w)
    ax.set_ylim(0, h)
    ax.axis("off")
    return fig, ax

def rect(ax, x, y, w, h, label="", fc=WHT, ec=BLK, lw=1.1, ls="-",
         fs=9.0, bold=False, clk=False, va="center", ha="center", pad=0.12, rot=0, z=2):
    ax.add_patch(Rectangle((x, y), w, h, facecolor=fc, edgecolor=ec, linewidth=lw, linestyle=ls, zorder=z))
    if clk:
        tri = Polygon(
            [(x + w/2 - 0.09, y), (x + w/2 + 0.09, y), (x + w/2, y + 0.13)],
            closed=True, facecolor=WHT, edgecolor=ec, linewidth=0.95, zorder=z+1
        )
        ax.add_patch(tri)
    if label:
        tx = x + w/2 if ha == "center" else (x + pad if ha == "left" else x + w - pad)
        ty = y + h/2 + (0.04 if clk and va == "center" else 0)
        if va == "top": ty = y + h - pad
        elif va == "bottom": ty = y + pad
        ax.text(tx, ty, label, ha=ha, va=va, fontsize=fs,
                fontweight="bold" if bold else "normal",
                color=BLK, rotation=rot, linespacing=1.20, zorder=z+2)

def wire(ax, pts, arrow="end", ls="-", lw=1.0, color=BLK, label=None,
         lpos=None, lha="center", lva="bottom", lfs=8.0, italic=False, z=4):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    if len(pts) > 2:
        ax.plot(xs[:-1], ys[:-1], color=color, lw=lw, ls=ls, zorder=z)
    p0, p1 = pts[-2], pts[-1]
    if arrow == "end":
        ax.annotate("", xy=p1, xytext=p0,
                    arrowprops=dict(arrowstyle="-|>,head_length=0.46,head_width=0.23",
                                    color=color, lw=lw, ls=ls, shrinkA=0, shrinkB=0), zorder=z+1)
    elif arrow == "both":
        ax.annotate("", xy=p1, xytext=p0,
                    arrowprops=dict(arrowstyle="<|-|>,head_length=0.46,head_width=0.23",
                                    color=color, lw=lw, ls=ls, shrinkA=0, shrinkB=0), zorder=z+1)
    else:
        ax.plot([p0[0], p1[0]], [p0[1], p1[1]], color=color, lw=lw, ls=ls, zorder=z)
    if label and lpos:
        ax.text(lpos[0], lpos[1], label, ha=lha, va=lva, fontsize=lfs,
                fontstyle="italic" if italic else "normal", color=BLK,
                bbox=dict(facecolor=WHT, edgecolor="none", pad=0.5), zorder=z+3)

def dot(ax, x, y, r=0.042, z=6):
    ax.add_patch(Circle((x, y), r, facecolor=BLK, edgecolor=BLK, zorder=z))

def mux_trap(ax, x, y, w, h, label="MUX", fs=8.0, z=4):
    poly = Polygon([(x, y), (x + w, y + 0.16*h), (x + w, y + 0.84*h), (x, y + h)],
                   closed=True, facecolor=WHT, edgecolor=BLK, linewidth=1.1, zorder=z)
    ax.add_patch(poly)
    ax.text(x + w*0.46, y + h/2, label, ha="center", va="center", fontsize=fs, fontweight="bold", color=BLK, zorder=z+1)

def demux_trap(ax, x, y, w, h, label="DEMUX", fs=7.6, z=4):
    poly = Polygon([(x, y + 0.16*h), (x + w, y), (x + w, y + h), (x, y + 0.84*h)],
                   closed=True, facecolor=WHT, edgecolor=BLK, linewidth=1.1, zorder=z)
    ax.add_patch(poly)
    ax.text(x + w*0.54, y + h/2, label, ha="center", va="center", fontsize=fs, fontweight="bold", color=BLK, zorder=z+1)

# =========================================================================
# HÌNH 2.1.2: Giản đồ thời gian OBI tách pha AP0/AP1 & RP0/RP1 (phỏng theo [6] Fig. 4)
# =========================================================================
def draw_2_1_2():
    fig, ax = setup_ax(9.6, 4.1)
    rect(ax, 0.20, 0.20, 9.20, 3.70, fc=WHT, ec=BLK, lw=1.1, z=1)

    # 9 clock cycles: cycle 1..9 mapped to x0 + (c-1)*dx
    x0, dx = 1.45, 0.84
    n_cyc = 9
    # Vertical grid lines at rising edges (start of each cycle)
    for c in range(n_cyc):
        tx = x0 + c * dx
        ax.plot([tx, tx], [0.34, 3.68], color="#BBBBBB", lw=0.65, ls=":", zorder=2)
        ax.text(tx + dx*0.5, 3.74, f"T{c+1}", ha="center", va="bottom", fontsize=8.4, fontweight="bold", color=BLK)

    # Light shading for handshake completion cycles:
    # AP0 completes at rising edge T3 (cycle 2), AP1 at T6 (cycle 5), RP0 at T5 (cycle 4), RP1 at T9 (cycle 8)
    for c_idx in (1, 4):  # T2 (AP0 handshake), T5 (AP1 handshake)
        ax.add_patch(Rectangle((x0 + c_idx*dx, 2.02), dx, 1.62, facecolor="#F0F0F0", edgecolor="none", zorder=1))
    for c_idx in (3, 7):  # T4 (RP0 handshake), T8 (RP1 handshake)
        ax.add_patch(Rectangle((x0 + c_idx*dx, 0.36), dx, 1.56, facecolor="#F0F0F0", edgecolor="none", zorder=1))

    # Signal rows (top to bottom)
    rows = [
        ("clk",    3.30),
        ("req",    2.82),
        ("gnt",    2.42),
        ("addr",   2.02),
        ("rvalid", 1.44),
        ("rready", 1.04),
        ("rdata",  0.54),
    ]
    for sname, sy in rows:
        ax.text(1.26, sy + 0.11, sname, ha="right", va="center", fontsize=9.0, fontweight="bold", color=BLK, zorder=4)

    # Subtle separator between Address Channel (A) and Response Channel (R)
    ax.plot([0.36, 9.22], [1.90, 1.90], color="#888888", lw=0.75, ls="--", zorder=2)
    ax.text(0.40, 1.94, "Kênh A", ha="left", va="bottom", fontsize=7.6, fontstyle="italic", color=DARK)
    ax.text(0.40, 1.84, "Kênh R", ha="left", va="top", fontsize=7.6, fontstyle="italic", color=DARK)

    h = 0.22
    # 1. clk square wave
    cy = 3.30
    cx_pts, cy_pts = [x0], [cy]
    for c in range(n_cyc):
        t = x0 + c * dx
        cx_pts += [t, t + dx*0.5, t + dx*0.5, t + dx]
        cy_pts += [cy+h, cy+h, cy, cy]
    ax.plot(cx_pts, cy_pts, color=BLK, lw=1.05, zorder=4)

    # 2. req: 0 on T1, 1 on T2..T5, 0 on T6..T9
    ry = 2.82
    ax.plot([x0, x0+1*dx, x0+1*dx, x0+5*dx, x0+5*dx, x0+9*dx],
            [ry, ry, ry+h, ry+h, ry, ry], color=BLK, lw=1.15, zorder=4)

    # 3. gnt: 1 on T1..T2, 0 on T3..T4 (wait), 1 on T5, 0 on T6..T9
    gy = 2.42
    ax.plot([x0, x0+2*dx, x0+2*dx, x0+4*dx, x0+4*dx, x0+5*dx, x0+5*dx, x0+9*dx],
            [gy+h, gy+h, gy, gy, gy+h, gy+h, gy, gy], color=BLK, lw=1.15, zorder=4)

    # Helper for bus hexagon segments
    def bus_box(xa, xb, y_base, bh, txt, fc=WHT):
        ym = y_base + bh/2
        sl = 0.06
        pts = [(xa, ym), (xa+sl, y_base+bh), (xb-sl, y_base+bh), (xb, ym), (xb-sl, y_base), (xa+sl, y_base)]
        ax.add_patch(Polygon(pts, closed=True, facecolor=fc, edgecolor=BLK, lw=0.95, zorder=4))
        ax.text((xa+xb)/2, ym, txt, ha="center", va="center", fontsize=8.0, fontweight="bold" if txt != "X" else "normal", color=BLK if txt != "X" else GRAY, zorder=5)

    # 4. addr: X (T1), A0 (T2), A1 (T3..T5), X (T6..T9)
    ay = 2.02
    bus_box(x0, x0+1*dx, ay, 0.24, "X", VLGRY)
    bus_box(x0+1*dx, x0+2*dx, ay, 0.24, "A0", WHT)
    bus_box(x0+2*dx, x0+5*dx, ay, 0.24, "A1 (Giữ ổn định)", WHT)
    bus_box(x0+5*dx, x0+9*dx, ay, 0.24, "X", VLGRY)

    # Phase brackets AP0 (T2) and AP1 (T3..T5)
    def bracket(xa, xb, y, lbl):
        ax.annotate("", xy=(xb, y), xytext=(xa, y),
                    arrowprops=dict(arrowstyle="<->,head_length=0.35,head_width=0.20", color=BLK, lw=0.9), zorder=5)
        ax.text((xa+xb)/2, y + 0.03, lbl, ha="center", va="bottom", fontsize=7.9, fontweight="bold",
                bbox=dict(facecolor=WHT, edgecolor="none", pad=0.4), zorder=6)

    bracket(x0+1*dx+0.02, x0+2*dx-0.02, 3.09, "AP0")
    bracket(x0+2*dx+0.02, x0+5*dx-0.02, 3.09, "AP1")

    # 5. rvalid: 0 on T1..T3, 1 on T4 (RP0), 0 on T5, 1 on T6..T8 (RP1), 0 on T9
    vy = 1.44
    ax.plot([x0, x0+3*dx, x0+3*dx, x0+4*dx, x0+4*dx, x0+5*dx, x0+5*dx, x0+8*dx, x0+8*dx, x0+9*dx],
            [vy, vy, vy+h, vy+h, vy, vy, vy+h, vy+h, vy, vy], color=BLK, lw=1.15, zorder=4)

    # 6. rready: 1 on T1..T4, 0 on T5..T7 (master wait), 1 on T8..T9
    rry = 1.04
    ax.plot([x0, x0+4*dx, x0+4*dx, x0+7*dx, x0+7*dx, x0+9*dx],
            [rry+h, rry+h, rry, rry, rry+h, rry+h], color=BLK, lw=1.15, zorder=4)

    # 7. rdata: X (T1..T3), RD0 (T4), X (T5), RD1 (T6..T8), X (T9)
    dy = 0.54
    bus_box(x0, x0+3*dx, dy, 0.24, "X", VLGRY)
    bus_box(x0+3*dx, x0+4*dx, dy, 0.24, "RD0", WHT)
    bus_box(x0+4*dx, x0+5*dx, dy, 0.24, "X", VLGRY)
    bus_box(x0+5*dx, x0+8*dx, dy, 0.24, "RD1 (Chờ rready)", WHT)
    bus_box(x0+8*dx, x0+9*dx, dy, 0.24, "X", VLGRY)

    bracket(x0+3*dx+0.02, x0+4*dx-0.02, 1.71, "RP0")
    bracket(x0+5*dx+0.02, x0+8*dx-0.02, 1.71, "RP1")

    p = os.path.join(OUT_DIR, "hinh_2_1_2_obi_timing.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 2.2.1: Phân vùng địa chỉ 32-bit + Tập kết hợp 2 đường + Cây PLRU (Thông Lê style)
# =========================================================================
def draw_2_2_1():
    fig, ax = setup_ax(9.8, 5.1)

    # ---- TOP: 32-bit Address Partitioning Bar ----
    ax.text(4.90, 4.86, "Địa chỉ vật lý 32 bit (Cấu hình L1 8 KB, 2-way, dòng 64 byte)", ha="center", va="center",
            fontsize=9.6, fontweight="bold")
    rect(ax, 1.40, 4.24, 3.80, 0.44, "Tag (20 bit)", fc=WHT, ec=BLK, lw=1.15, fs=9.2, bold=True)
    rect(ax, 5.20, 4.24, 1.65, 0.44, "Index (6 bit)", fc=LGRAY, ec=BLK, lw=1.15, fs=9.0, bold=True)
    rect(ax, 6.85, 4.24, 1.55, 0.44, "Offset (6 bit)", fc=WHT, ec=BLK, lw=1.15, fs=8.8, bold=True)
    # Bit indices under bar
    for bx, bl in [(1.46, "31"), (5.12, "12"), (5.28, "11"), (6.78, "6"), (6.93, "5"), (8.34, "0")]:
        ax.text(bx, 4.18, bl, ha="center", va="top", fontsize=7.6, color=DARK)

    # ---- BOTTOM-LEFT (a): 2-Way Set-Associative Lookup ----
    rect(ax, 0.20, 0.22, 6.20, 3.62, fc=WHT, ec=BLK, lw=1.05, z=1)
    ax.text(3.30, 0.42, "(a) Tổ chức tập kết hợp 2 đường (64 tập x 2 đường)", ha="center", va="center",
            fontsize=9.1, fontweight="bold")

    # Draw Way 0 & Way 1 mini tables
    def draw_way(x, y, title):
        ax.text(x + 1.20, y + 1.38, title, ha="center", va="bottom", fontsize=8.8, fontweight="bold")
        cols = [("V", 0.34), ("Tag", 0.86), ("Data (64 B)", 1.20)]
        rh = 0.32
        # Header
        cx = x
        for cn, cw in cols:
            rect(ax, cx, y + 3*rh, cw, rh, cn, fc=LGRAY, lw=0.9, fs=8.0, bold=True)
            cx += cw
        # 3 rows (row 1 highlighted as selected set)
        for ri, is_sel in [(2, False), (1, True), (0, False)]:
            cx = x
            for ci, (_, cw) in enumerate(cols):
                lbl = "1" if (is_sel and ci == 0) else ("..." if ri == 0 else "")
                fc = VLGRY if is_sel else WHT
                rect(ax, cx, y + ri*rh, cw, rh, lbl, fc=fc, lw=0.85, fs=7.8)
                cx += cw

    draw_way(0.62, 2.08, "Way 0")
    draw_way(3.62, 2.08, "Way 1")

    # Index selection arrow into both ways
    wire(ax, [(0.32, 2.56), (0.62, 2.56)], arrow="end")
    ax.text(0.45, 2.66, "Set", ha="center", va="bottom", fontsize=7.6, fontstyle="italic")
    wire(ax, [(3.02, 2.56), (3.62, 2.56)], arrow="end", ls=":")

    # Two equality comparators (circle '=')
    for cx_c in (1.38, 4.38):
        ax.add_patch(Circle((cx_c, 1.50), 0.20, facecolor=WHT, edgecolor=BLK, lw=1.1, zorder=4))
        ax.text(cx_c, 1.50, "=", ha="center", va="center", fontsize=11.0, fontweight="bold", zorder=5)
        wire(ax, [(cx_c, 2.08), (cx_c, 1.70)], arrow="end")

    # Tag input wire to both comparators
    wire(ax, [(3.30, 4.24), (3.30, 1.50)], arrow="none")
    dot(ax, 3.30, 1.50)
    wire(ax, [(3.30, 1.50), (1.58, 1.50)], arrow="end", label="Tag", lpos=(2.42, 1.54), lfs=7.6, italic=True)
    wire(ax, [(3.30, 1.50), (4.18, 1.50)], arrow="end")

    # Hit/Way & Data MUX (cleanly wired: Way0 & Way1 Data -> MUX left, Hit/Way -> MUX bottom select)
    rect(ax, 0.85, 0.74, 1.25, 0.42, "Hit / Way", fc=LGRAY, lw=1.0, fs=8.2, bold=True)
    mux_trap(ax, 3.05, 0.68, 0.62, 0.62, "MUX", fs=7.6)
    rect(ax, 4.25, 0.76, 1.65, 0.44, "Data Out (Word)", fc=WHT, lw=1.0, fs=8.2, bold=True)

    wire(ax, [(1.38, 1.30), (1.38, 1.16)], arrow="end")
    wire(ax, [(4.38, 1.30), (4.38, 1.24), (1.85, 1.24), (1.85, 1.16)], arrow="end")
    # Hit/Way -> MUX bottom select
    wire(ax, [(2.10, 0.88), (3.36, 0.88), (3.36, 0.78)], arrow="end")
    # Way 0 Data -> MUX upper-left
    wire(ax, [(2.42, 2.08), (2.42, 1.14), (3.05, 1.14)], arrow="end", ls="--")
    # Way 1 Data -> MUX lower-left (clean path around comparators)
    wire(ax, [(5.42, 2.08), (5.42, 1.86), (2.72, 1.86), (2.72, 0.98), (3.05, 0.98)], arrow="end", ls="--")
    wire(ax, [(3.67, 0.99), (4.25, 0.99)], arrow="end")

    # ---- BOTTOM-RIGHT (b): Binary Tree PLRU (Thông Lê H3-10 style!) ----
    rect(ax, 6.62, 0.22, 2.98, 3.62, fc=WHT, ec=BLK, lw=1.05, z=1)
    ax.text(8.11, 0.42, "(b) Cây nhị phân PLRU", ha="center", va="center",
            fontsize=9.1, fontweight="bold")

    # Top mini 2-way (1 bit): b0 -> W0 / W1
    ax.text(8.11, 3.58, "Trường hợp 2 đường (1 bit):", ha="center", va="center", fontsize=8.0, fontstyle="italic")
    ax.add_patch(Circle((8.11, 3.16), 0.20, facecolor=LGRAY, edgecolor=BLK, lw=1.1, zorder=4))
    ax.text(8.11, 3.16, "b0", ha="center", va="center", fontsize=8.4, fontweight="bold", zorder=5)
    rect(ax, 7.12, 2.40, 0.62, 0.36, "W0", fc=WHT, lw=1.0, fs=8.2, bold=True)
    rect(ax, 8.48, 2.40, 0.62, 0.36, "W1", fc=WHT, lw=1.0, fs=8.2, bold=True)
    wire(ax, [(7.95, 3.04), (7.52, 2.76)], arrow="end", label="0", lpos=(7.60, 2.96), lfs=7.6)
    wire(ax, [(8.27, 3.04), (8.70, 2.76)], arrow="end", label="1", lpos=(8.62, 2.96), lfs=7.6)

    # Divider
    ax.plot([6.82, 9.40], [2.22, 2.22], color="#AAAAAA", lw=0.75, ls=":", zorder=2)

    # Bottom general 4-way (3 bits): b0 -> b1, b2 -> W0..W3
    ax.text(8.11, 2.06, "Tổng quát 4 đường (3 bit):", ha="center", va="center", fontsize=8.0, fontstyle="italic")
    ax.add_patch(Circle((8.11, 1.72), 0.17, facecolor=LGRAY, edgecolor=BLK, lw=1.05, zorder=4))
    ax.text(8.11, 1.72, "b0", ha="center", va="center", fontsize=8.0, fontweight="bold", zorder=5)
    ax.add_patch(Circle((7.42, 1.24), 0.17, facecolor=WHT, edgecolor=BLK, lw=1.05, zorder=4))
    ax.text(7.42, 1.24, "b1", ha="center", va="center", fontsize=8.0, fontweight="bold", zorder=5)
    ax.add_patch(Circle((8.80, 1.24), 0.17, facecolor=WHT, edgecolor=BLK, lw=1.05, zorder=4))
    ax.text(8.80, 1.24, "b2", ha="center", va="center", fontsize=8.0, fontweight="bold", zorder=5)

    wire(ax, [(7.97, 1.62), (7.56, 1.34)], arrow="end")
    wire(ax, [(8.25, 1.62), (8.66, 1.34)], arrow="end")

    leaves = [(6.84, "W0"), (7.48, "W1"), (8.22, "W2"), (8.86, "W3")]
    for lx, ll in leaves:
        rect(ax, lx, 0.66, 0.50, 0.30, ll, fc=WHT, lw=0.95, fs=7.8, bold=True)
    wire(ax, [(7.32, 1.09), (7.12, 0.96)], arrow="end")
    wire(ax, [(7.52, 1.09), (7.70, 0.96)], arrow="end")
    wire(ax, [(8.70, 1.09), (8.50, 0.96)], arrow="end")
    wire(ax, [(8.90, 1.09), (9.08, 0.96)], arrow="end")

    p = os.path.join(OUT_DIR, "hinh_2_2_1_cache_org_plru.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 2.2.3 (UPGRADED): HPDcache Core (3-Stage Pipeline + MSHR, UC Handler, WBUF, RTAB)
# =========================================================================
def draw_2_2_3_upgraded():
    fig, ax = setup_ax(9.8, 5.0)

    rect(ax, 1.48, 0.24, 6.84, 4.52, fc=WHT, ec=BLK, lw=1.35, z=1)
    ax.text(4.90, 4.54, "HPDcache (L1 Data Cache)", ha="center", va="center",
            fontsize=10.5, fontweight="bold", color=BLK, zorder=4)

    # Edge-port strips
    rect(ax, 1.48, 0.24, 0.52, 4.06, "Core Request Ports (P0, P1)", fc=LGRAY, ec=BLK, lw=1.05, fs=8.5, bold=True, rot=90, z=2)
    rect(ax, 7.80, 0.24, 0.52, 4.06, "AXI4 Memory Interface", fc=LGRAY, ec=BLK, lw=1.05, fs=8.5, bold=True, rot=90, z=2)

    # External
    rect(ax, 0.14, 2.95, 0.95, 0.95, "Port 0\n(LSU)", fc=WHT, ec=BLK, lw=1.1, fs=9.0, bold=True)
    rect(ax, 0.14, 1.15, 0.95, 0.95, "Port 1\n(Prefetch)", fc=WHT, ec=BLK, lw=1.1, fs=9.0, bold=True)
    rect(ax, 8.72, 1.48, 0.95, 2.00, "L2\nMemory", fc=WHT, ec=BLK, lw=1.1, fs=9.2, bold=True)

    # Top controller bar (3-stage pipeline)
    rect(ax, 2.22, 3.74, 5.36, 0.52, "HPDcache Controller (3-Stage Pipeline)", fc=VLGRY, ec=BLK, lw=1.1, fs=9.2, bold=True)

    # Col 1: Core Arbiter & RTAB
    rect(ax, 2.22, 2.15, 1.30, 1.20, "Core\nArbiter", fc=WHT, ec=BLK, lw=1.1, fs=9.1, bold=True)
    rect(ax, 2.22, 0.52, 1.30, 1.00, "RTAB", fc=WHT, ec=BLK, lw=1.1, fs=9.1, bold=True, clk=True)

    # Col 2: Tag/PLRU & Data SRAM
    rect(ax, 3.96, 2.15, 1.62, 1.20, "Tag & PLRU\nArray", fc=WHT, ec=BLK, lw=1.1, fs=9.1, bold=True, clk=True)
    rect(ax, 3.96, 0.52, 1.62, 1.12, "Data SRAM\nArray", fc=WHT, ec=BLK, lw=1.1, fs=9.1, bold=True, clk=True)

    # Col 3: 3 parallel handlers (MSHR, UC Handler, WBUF) matching Figure 3.1 [9]
    rect(ax, 6.08, 2.66, 1.50, 0.78, "Miss Handler\n(MSHR)", fc=WHT, ec=BLK, lw=1.1, fs=8.7, bold=True)
    rect(ax, 6.08, 1.60, 1.50, 0.76, "Uncacheable\nHandler (UC)", fc=WHT, ec=BLK, lw=1.1, fs=8.5, bold=True)
    rect(ax, 6.08, 0.52, 1.50, 0.78, "Write Buffer\n(WBUF)", fc=WHT, ec=BLK, lw=1.1, fs=8.7, bold=True)

    # External wires
    wire(ax, [(1.09, 3.42), (1.48, 3.42)], arrow="both")
    wire(ax, [(1.09, 1.62), (1.48, 1.62)], arrow="both")
    wire(ax, [(8.32, 2.95), (8.72, 2.95)], arrow="both", label="Read", lpos=(8.52, 3.03), lfs=8.0)
    wire(ax, [(8.32, 2.02), (8.72, 2.02)], arrow="both", label="Write", lpos=(8.52, 2.10), lfs=8.0)

    # Edge strips to internal
    wire(ax, [(2.00, 2.75), (2.22, 2.75)], arrow="both")
    wire(ax, [(7.58, 3.05), (7.80, 3.05)], arrow="both")
    wire(ax, [(7.58, 1.98), (7.80, 1.98)], arrow="both")
    wire(ax, [(7.58, 0.91), (7.80, 0.91)], arrow="both")

    # Internal interconnections
    wire(ax, [(2.87, 2.15), (2.87, 1.52)], arrow="both", label="Replay", lpos=(3.24, 1.80), lfs=7.8, italic=True)
    wire(ax, [(3.52, 2.82), (3.96, 2.82)], label="Lookup", lpos=(3.74, 2.90), lfs=7.7, italic=True)
    wire(ax, [(3.52, 2.42), (3.72, 2.42), (3.72, 1.08), (3.96, 1.08)])
    wire(ax, [(4.77, 2.15), (4.77, 1.64)], arrow="both", label="Hit/Way", lpos=(5.16, 1.86), lfs=7.7, italic=True)
    wire(ax, [(5.58, 3.05), (6.08, 3.05)], label="Miss", lpos=(5.83, 3.13), lfs=7.7, italic=True)
    wire(ax, [(5.58, 0.91), (6.08, 0.91)], label="Write", lpos=(5.83, 0.99), lfs=7.7, italic=True)
    # UC path from Controller
    wire(ax, [(6.83, 3.74), (6.83, 3.44)], arrow="end", lw=0.85, ls="--")
    wire(ax, [(4.77, 3.74), (4.77, 3.35)], arrow="end", lw=0.85, ls="--")
    wire(ax, [(2.87, 3.74), (2.87, 3.35)], arrow="end", lw=0.85, ls="--")
    # UC bypass wire from Tag/Ctrl bus
    wire(ax, [(5.58, 1.98), (6.08, 1.98)], label="MMIO", lpos=(5.83, 2.08), lfs=7.4, italic=True)
    # Refill arrow from MSHR back to Data SRAM (routed cleanly at x=5.72)
    wire(ax, [(6.08, 2.74), (5.72, 2.74), (5.72, 1.42), (5.58, 1.42)], label="Refill", lpos=(5.90, 2.50), lfs=7.4, italic=True)

    p = os.path.join(OUT_DIR, "hinh_2_2_3_hpdcache_arch.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 3.5.2: Sơ đồ khối bộ phân xử L2 AXI4 Arbiter (ID[4] & R-Interleaving)
# =========================================================================
def draw_3_5_2():
    fig, ax = setup_ax(10.0, 4.7)

    # Outer L2 AXI4 Arbiter frame
    rect(ax, 2.05, 0.24, 5.75, 4.22, fc=VLGRY, ec=BLK, lw=1.3, ls="--", z=1)
    ax.text(2.22, 4.24, "L2 AXI4 Arbiter (ID 5 bit)", ha="left", va="center",
            fontsize=9.5, fontweight="bold", zorder=4)

    # Left: I-Cache & D-Cache Ports
    rect(ax, 0.16, 2.86, 1.46, 1.18, "L1 I-Cache\n(64b Read)", fc=LGRAY, ec=BLK, lw=1.15, fs=8.8, bold=True)
    rect(ax, 0.16, 0.56, 1.46, 1.92, "L1 D-Cache\nHPDcache\n(64b R/W)", fc=LGRAY, ec=BLK, lw=1.15, fs=8.8, bold=True)

    # Right: L2 Memory AXI4 Slave
    rect(ax, 8.32, 0.65, 1.50, 3.32, "AXI4 Full\nL2 Memory\n\n64-bit Data\n5-bit ID", fc=LGRAY, ec=BLK, lw=1.2, fs=8.9, bold=True)

    # Inside Arbiter:
    # 1. Top: AR Arbiter (Round-Robin + Lock) + ID Tagging
    rect(ax, 2.48, 3.04, 2.25, 0.88, "AR Arbiter\n(Round-Robin + Lock)", fc=WHT, ec=BLK, lw=1.15, fs=8.5, bold=True, clk=True)
    rect(ax, 5.26, 3.04, 2.18, 0.88, "ID Tagging\nIC: {1, 0000}\nDC: {0, id[3:0]}", fc=WHT, ec=BLK, lw=1.1, fs=8.2, bold=True)

    # 2. Middle: R Channel Demux (RID[4] Interleaving)
    demux_trap(ax, 4.42, 1.72, 1.18, 0.96, "R Demux\nRID[4]", fs=7.8)
    ax.text(5.01, 1.58, "R-Beat Interleaving", ha="center", va="top", fontsize=7.6, fontstyle="italic", color=DARK)

    # 3. Bottom: Write Pass-Through (AW / W / B)
    rect(ax, 2.82, 0.50, 4.62, 0.78, "Write Pass-Through (AW / W / B)\nAWID = {0, id[3:0]}   |   B Out-of-Order", fc=WHT, ec=BLK, lw=1.1, fs=8.3, bold=True)

    # --- Wires ---
    # I-Cache AR -> AR Arbiter
    wire(ax, [(1.62, 3.64), (2.48, 3.64)], arrow="end", label="IC AR", lpos=(1.83, 3.72), lfs=7.5, italic=True)
    # D-Cache AR -> AR Arbiter
    wire(ax, [(1.62, 2.26), (2.18, 2.26), (2.18, 3.28), (2.48, 3.28)], arrow="end", label="DC AR", lpos=(1.83, 2.34), lfs=7.5, italic=True)
    # AR Arbiter -> ID Tagging -> AXI4 AR
    wire(ax, [(4.73, 3.48), (5.26, 3.48)], arrow="end")
    wire(ax, [(7.44, 3.48), (8.32, 3.48)], arrow="end", label="AR", lpos=(8.06, 3.56), lfs=8.0, italic=True)

    # AXI4 R -> R Demux -> IC R (RID[4]=1) & DC R (RID[4]=0)
    wire(ax, [(8.32, 2.20), (5.60, 2.20)], arrow="end", label="R (RID[4:0])", lpos=(6.98, 2.27), lfs=7.8, italic=True)
    wire(ax, [(4.42, 2.46), (2.34, 2.46), (2.34, 3.06), (1.62, 3.06)], arrow="end", label="RID[4]=1", lpos=(3.36, 2.53), lfs=7.5, italic=True)
    wire(ax, [(4.42, 1.94), (1.62, 1.94)], arrow="end", label="RID[4]=0", lpos=(3.36, 1.72), lfs=7.5, italic=True)

    # D-Cache Write <-> Write Pass-Through <-> AXI4 AW/W/B
    wire(ax, [(1.62, 1.06), (2.82, 1.06)], arrow="end", label="AW / W", lpos=(2.20, 1.13), lfs=7.6, italic=True)
    wire(ax, [(2.82, 0.72), (1.62, 0.72)], arrow="end", label="B", lpos=(2.20, 0.50), lfs=7.6, italic=True)
    wire(ax, [(7.44, 1.06), (8.32, 1.06)], arrow="end", label="AW / W", lpos=(7.95, 1.13), lfs=7.6, italic=True)
    wire(ax, [(8.32, 0.72), (7.44, 0.72)], arrow="end", label="B", lpos=(7.95, 0.50), lfs=7.6, italic=True)

    p = os.path.join(OUT_DIR, "hinh_3_5_2_l2_arbiter.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

if __name__ == "__main__":
    draw_2_1_2()
    draw_2_2_1()
    draw_2_2_3_upgraded()
    draw_3_5_2()
