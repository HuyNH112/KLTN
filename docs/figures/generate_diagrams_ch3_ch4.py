import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle, Polygon, Circle, Ellipse, FancyArrowPatch

OUT_DIR = r"D:\antigravity\thesis_word\src\main\figures"
os.makedirs(OUT_DIR, exist_ok=True)

BLK   = "#000000"
DARK  = "#222222"
GRAY  = "#555555"
LGRAY = "#EBEBEB"
VLGRY = "#F7F7F7"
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
         fs=9.3, bold=False, clk=False, va="center", ha="center",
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
         lpos=None, lha="center", lva="bottom", lfs=8.2, italic=False, z=4):
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    if len(pts) > 2:
        ax.plot(xs[:-1], ys[:-1], color=color, lw=lw, ls=ls, zorder=z)
    p0, p1 = pts[-2], pts[-1]
    if arrow == "end":
        ax.annotate("", xy=p1, xytext=p0,
                    arrowprops=dict(arrowstyle="-|>,head_length=0.48,head_width=0.24",
                                    color=color, lw=lw, ls=ls, shrinkA=0, shrinkB=0), zorder=z+1)
    elif arrow == "both":
        ax.annotate("", xy=p1, xytext=p0,
                    arrowprops=dict(arrowstyle="<|-|>,head_length=0.48,head_width=0.24",
                                    color=color, lw=lw, ls=ls, shrinkA=0, shrinkB=0), zorder=z+1)
    else:
        ax.plot([p0[0], p1[0]], [p0[1], p1[1]], color=color, lw=lw, ls=ls, zorder=z)
    if label and lpos:
        ax.text(lpos[0], lpos[1], label, ha=lha, va=lva, fontsize=lfs,
                fontstyle="italic" if italic else "normal", color=BLK,
                bbox=dict(facecolor=WHT, edgecolor="none", pad=0.5), zorder=z+3)

def dot(ax, x, y, r=0.045, z=6):
    ax.add_patch(Circle((x, y), r, facecolor=BLK, edgecolor=BLK, zorder=z))

def diamond(ax, cx, cy, w, h, label="", fs=8.5, bold=True, z=3):
    pts = [(cx, cy + h/2), (cx + w/2, cy), (cx, cy - h/2), (cx - w/2, cy)]
    ax.add_patch(Polygon(pts, closed=True, facecolor=WHT, edgecolor=BLK, linewidth=1.15, zorder=z))
    ax.text(cx, cy, label, ha="center", va="center", fontsize=fs,
            fontweight="bold" if bold else "normal", color=BLK, zorder=z+1)

def oval_node(ax, cx, cy, w, h, label="", fc=WHT, lw=1.15, fs=8.0, bold=True, z=3):
    ax.add_patch(Ellipse((cx, cy), w, h, facecolor=fc, edgecolor=BLK, linewidth=lw, zorder=z))
    ax.text(cx, cy, label, ha="center", va="center", fontsize=fs,
            fontweight="bold" if bold else "normal", color=BLK, zorder=z+1)

def curved_arrow(ax, p1, p2, rad=0.18, ls="-", lw=1.0, label=None, lpos=None, lfs=7.6, z=4):
    arr = FancyArrowPatch(
        p1, p2,
        connectionstyle=f"arc3,rad={rad}",
        arrowstyle="-|>,head_length=4.5,head_width=2.5",
        linestyle=ls, linewidth=lw, color=BLK, zorder=z
    )
    ax.add_patch(arr)
    if label and lpos:
        ax.text(lpos[0], lpos[1], label, ha="center", va="center", fontsize=lfs,
                fontstyle="italic", color=BLK,
                bbox=dict(facecolor=WHT, edgecolor="none", pad=0.5), zorder=z+2)

def fifo_box(ax, x, y, w, h, cells=4, label="FIFO (8)", fs=8.3, z=3):
    """Draw a segmented hardware FIFO queue symbol."""
    ax.add_patch(Rectangle((x, y), w, h, facecolor=WHT, edgecolor=BLK, lw=1.15, zorder=z))
    cw = w / cells
    for i in range(1, cells):
        ax.plot([x + i*cw, x + i*cw], [y, y + h], color=BLK, lw=0.85, zorder=z+1)
    # Shade rightmost two cells lightly to depict queued entries
    ax.add_patch(Rectangle((x + (cells-2)*cw, y), cw, h, facecolor=LGRAY, edgecolor=BLK, lw=0.85, zorder=z+0.5))
    ax.add_patch(Rectangle((x + (cells-1)*cw, y), cw, h, facecolor=LGRAY, edgecolor=BLK, lw=0.85, zorder=z+0.5))
    ax.text(x + w/2, y + h + 0.10, label, ha="center", va="bottom", fontsize=fs, fontweight="bold", color=BLK, zorder=z+2)

def mux_trap(ax, x, y, w, h, label="MUX", fs=8.3, z=4):
    poly = Polygon(
        [(x, y), (x + w, y + 0.16*h), (x + w, y + 0.84*h), (x, y + h)],
        closed=True, facecolor=WHT, edgecolor=BLK, linewidth=1.15, zorder=z
    )
    ax.add_patch(poly)
    ax.text(x + w*0.46, y + h/2, label, ha="center", va="center",
            fontsize=fs, fontweight="bold", color=BLK, zorder=z+1)

def stacked_cards(ax, x, y, w, h, label="Sequences", fs=8.8, z=3):
    for dx, dy in [(0.14, 0.14), (0.07, 0.07)]:
        ax.add_patch(Rectangle((x + dx, y + dy), w, h, facecolor=WHT, edgecolor=BLK, linewidth=0.95, zorder=z))
    ax.add_patch(Rectangle((x, y), w, h, facecolor=WHT, edgecolor=BLK, linewidth=1.15, zorder=z+1))
    ax.text(x + w/2, y + h/2, label, ha="center", va="center", fontsize=fs, fontweight="bold", color=BLK, zorder=z+2)

# =========================================================================
# HÌNH 3.1.1: Sơ đồ khối kiến trúc tổng thể hệ thống L1 trên CV32E40P
# =========================================================================
def draw_3_1_1():
    fig, ax = setup_ax(10.0, 5.0)

    # Top Control & Telemetry pins
    rect(ax, 1.05, 4.36, 2.35, 0.44, "IRQ / Debug / Flush", fc=WHT, ec=BLK, lw=1.0, fs=8.6)
    rect(ax, 5.45, 4.36, 2.35, 0.44, "Event & Error Signals", fc=WHT, ec=BLK, lw=1.0, fs=8.6)

    # Outer SoC L1 Subsystem Frame
    rect(ax, 0.25, 0.22, 8.05, 3.85, fc=VLGRY, ec=BLK, lw=1.35, z=1)
    ax.text(0.42, 0.36, "L1 Cache Subsystem & CPU Core", ha="left", va="bottom",
            fontsize=9.4, fontweight="bold", color=BLK, zorder=4)

    # CPU Core
    rect(ax, 0.50, 1.08, 1.55, 2.65, "RISC-V\nCV32E40P\n\nIF  |  LSU", fc=WHT, ec=BLK, lw=1.25, fs=9.2, bold=True, clk=True, z=3)

    # Upper Path: L1 I-Cache
    rect(ax, 2.75, 2.78, 3.30, 0.95, "L1 I-Cache\n(8 KB, 2-way, 64B)", fc=WHT, ec=BLK, lw=1.15, fs=9.1, bold=True, clk=True, z=3)

    # Lower Path: OBI Adapter -> L1 D-Cache HPDcache
    rect(ax, 2.62, 1.56, 1.48, 0.96, "OBI\nAdapter", fc=WHT, ec=BLK, lw=1.15, fs=9.0, bold=True, clk=True, z=3)
    rect(ax, 4.52, 1.56, 1.58, 0.96, "L1 D-Cache\nHPDcache\n(8 KB)", fc=WHT, ec=BLK, lw=1.15, fs=8.9, bold=True, clk=False, z=3)

    # Bottom: Domino Prefetcher
    rect(ax, 4.35, 0.45, 1.92, 0.72, "Domino Prefetcher", fc=WHT, ec=BLK, lw=1.15, fs=8.8, bold=True, clk=True, z=3)

    # Right inside SoC: L2 AXI4 Arbiter
    rect(ax, 6.66, 1.08, 1.38, 2.65, "L2 AXI4\nArbiter", fc=LGRAY, ec=BLK, lw=1.2, fs=9.2, bold=True, clk=True, z=3)

    # External L2 Memory
    rect(ax, 8.75, 1.38, 1.08, 2.05, "L2\nMemory\n(64 KB)", fc=WHT, ec=BLK, lw=1.2, fs=9.0, bold=True, z=3)

    # Wires
    wire(ax, [(2.22, 4.36), (2.22, 4.07)], arrow="end")
    wire(ax, [(6.62, 4.07), (6.62, 4.36)], arrow="end")
    wire(ax, [(2.05, 3.25), (2.75, 3.25)], arrow="both", label="OBI 32b", lpos=(2.40, 3.33), lfs=7.8, italic=True)
    wire(ax, [(2.05, 2.04), (2.62, 2.04)], arrow="both", label="OBI 32b", lpos=(2.33, 2.12), lfs=7.8, italic=True)
    wire(ax, [(4.10, 2.04), (4.52, 2.04)], arrow="both", label="P0", lpos=(4.31, 2.12), lfs=7.8, italic=True)
    wire(ax, [(5.31, 1.56), (5.31, 1.17)], arrow="both", label="Port 1", lpos=(5.66, 1.31), lfs=7.8, italic=True)
    wire(ax, [(6.05, 3.25), (6.66, 3.25)], arrow="both", label="64b", lpos=(6.35, 3.33), lfs=7.8, italic=True)
    wire(ax, [(6.10, 2.04), (6.66, 2.04)], arrow="both", label="64b", lpos=(6.38, 2.12), lfs=7.8, italic=True)
    wire(ax, [(8.04, 2.40), (8.75, 2.40)], arrow="both", label="AXI4 64b", lpos=(8.39, 2.49), lfs=7.8, italic=True)

    p = os.path.join(OUT_DIR, "hinh_3_1_1_soc_top.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 3.2.2: (a) Khối L1 I-Cache + (b) FSM 7 trạng thái oval + cung cong (Thông Lê H3-9)
# =========================================================================
def draw_3_2_2():
    fig, ax = setup_ax(10.4, 4.9)

    # ---- Left panel (a): Minimalist L1 I-Cache Block Diagram ----
    rect(ax, 0.18, 0.22, 4.10, 4.46, fc=WHT, ec=BLK, lw=1.1, z=1)
    ax.text(2.23, 0.42, "(a) Sơ đồ khối L1 I-Cache (8 KB)", ha="center", va="center",
            fontsize=9.4, fontweight="bold")

    rect(ax, 0.45, 3.68, 1.62, 0.72, "Addr Decode", fc=WHT, ec=BLK, lw=1.05, fs=8.7, bold=True)
    rect(ax, 2.42, 3.68, 1.62, 0.72, "7-State FSM", fc=LGRAY, ec=BLK, lw=1.1, fs=8.7, bold=True)
    rect(ax, 0.45, 2.30, 1.62, 0.85, "Tag & PLRU\n(2-way)", fc=WHT, ec=BLK, lw=1.05, fs=8.6, bold=True)
    rect(ax, 2.42, 2.30, 1.62, 0.85, "Data SRAM\n(8 KB)", fc=WHT, ec=BLK, lw=1.05, fs=8.6, bold=True)
    rect(ax, 0.45, 0.95, 1.62, 0.82, "Comparator", fc=WHT, ec=BLK, lw=1.05, fs=8.7, bold=True)
    rect(ax, 2.42, 0.95, 1.62, 0.82, "Refill & Mux", fc=WHT, ec=BLK, lw=1.05, fs=8.7, bold=True)

    wire(ax, [(2.07, 4.04), (2.42, 4.04)], arrow="both")
    wire(ax, [(1.26, 3.68), (1.26, 3.15)], arrow="end")
    wire(ax, [(3.23, 3.68), (3.23, 3.15)], arrow="both")
    wire(ax, [(1.26, 2.30), (1.26, 1.77)], arrow="end")
    wire(ax, [(3.23, 2.30), (3.23, 1.77)], arrow="both")
    wire(ax, [(2.07, 1.36), (2.42, 1.36)], arrow="end", label="Hit", lpos=(2.24, 1.44), lfs=7.6, italic=True)

    # ---- Right panel (b): Authentic Oval-Node Curved-Arc FSM (Thông Lê H3-9) ----
    rect(ax, 4.52, 0.22, 5.70, 4.46, fc=WHT, ec=BLK, lw=1.1, z=1)
    ax.text(7.37, 0.42, "(b) Máy trạng thái 7 trạng thái (FSM)", ha="center", va="center",
            fontsize=9.4, fontweight="bold")

    # 7 Oval State Nodes arranged cleanly in a balanced graph
    # Top row: IDLE (center-left), FLUSH (top-right)
    # Upper-mid: TAG_LOOKUP (center)
    # Lower-left: MEM_REQ -> REFILL -> INSTALL (bottom) -> RESPONSE (right-mid)
    oval_node(ax, 6.40, 4.08, 1.25, 0.56, "IDLE",       fc=LGRAY, lw=1.3, fs=8.4)
    oval_node(ax, 9.15, 4.08, 1.25, 0.56, "FLUSH",      fc=WHT,   lw=1.15, fs=8.3)
    oval_node(ax, 6.40, 3.00, 1.56, 0.56, "TAG_LOOKUP", fc=WHT,   lw=1.15, fs=7.8)
    oval_node(ax, 5.38, 1.98, 1.38, 0.56, "MEM_REQ",    fc=WHT,   lw=1.15, fs=7.9)
    oval_node(ax, 5.82, 1.02, 1.28, 0.56, "REFILL",     fc=WHT,   lw=1.15, fs=8.1)
    oval_node(ax, 7.82, 1.02, 1.32, 0.56, "INSTALL",    fc=WHT,   lw=1.15, fs=8.1)
    oval_node(ax, 9.15, 2.28, 1.44, 0.56, "RESPONSE",   fc=WHT,   lw=1.15, fs=7.9)

    # Curved transitions (Thông Lê H3-9 aesthetic)
    # IDLE <-> FLUSH
    curved_arrow(ax, (7.02, 4.22), (8.53, 4.22), rad=-0.20, label="flush_req", lpos=(7.78, 4.46), lfs=7.4)
    curved_arrow(ax, (8.53, 3.94), (7.02, 3.94), rad=-0.20, label="ack",       lpos=(7.78, 3.68), lfs=7.4)
    # IDLE -> TAG_LOOKUP
    curved_arrow(ax, (6.40, 3.80), (6.40, 3.28), rad=0.0,   label="req",       lpos=(6.68, 3.54), lfs=7.5)
    # TAG_LOOKUP -> IDLE (Hit, curved left)
    curved_arrow(ax, (5.64, 3.12), (5.78, 4.04), rad=-0.35, label="hit",       lpos=(5.12, 3.62), lfs=7.6)
    # TAG_LOOKUP -> MEM_REQ (Miss)
    curved_arrow(ax, (5.88, 2.75), (5.45, 2.26), rad=0.18,  label="miss",      lpos=(5.32, 2.62), lfs=7.6)
    # MEM_REQ -> REFILL
    curved_arrow(ax, (5.34, 1.70), (5.58, 1.29), rad=0.18,  label="ack",       lpos=(5.08, 1.48), lfs=7.5)
    # REFILL -> INSTALL
    curved_arrow(ax, (6.46, 1.02), (7.16, 1.02), rad=0.0,   label="8 beats",   lpos=(6.81, 0.80), lfs=7.4)
    # INSTALL -> RESPONSE
    curved_arrow(ax, (8.36, 1.21), (9.02, 2.00), rad=0.18,  label="atomic",    lpos=(9.20, 1.44), lfs=7.4)
    # RESPONSE -> IDLE (done, curved inward)
    curved_arrow(ax, (8.52, 2.48), (6.88, 3.85), rad=-0.16, label="done",      lpos=(7.72, 3.14), lfs=7.5)
    # RESPONSE -> FLUSH (deferred flush_pending, dashed)
    curved_arrow(ax, (9.15, 2.56), (9.15, 3.80), rad=0.0, ls="--", label="flush_pend", lpos=(9.62, 3.18), lfs=7.2)

    p = os.path.join(OUT_DIR, "hinh_3_2_2_icache_fsm.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 3.4.2: Lưu đồ dữ liệu Domino & Bridge Port 1 (Diamond + FIFO - Thông Lê H3-8)
# =========================================================================
def draw_3_4_2():
    fig, ax = setup_ax(10.0, 4.3)

    # Outer Domino + Bridge subtle container
    rect(ax, 1.45, 0.25, 7.05, 3.82, fc=VLGRY, ec=BLK, lw=1.15, ls="--", z=1)
    ax.text(1.62, 3.86, "Domino Prefetcher & Port 1 Bridge", ha="left", va="center",
            fontsize=9.3, fontweight="bold", zorder=4)

    # Left Input
    rect(ax, 0.15, 2.22, 1.02, 0.86, "L1-D\nMiss /\nPF-Hit", fc=WHT, ec=BLK, lw=1.1, fs=8.5, bold=True)

    # Step 1: History
    rect(ax, 1.68, 2.26, 1.25, 0.78, "PreMiss /\nPre2Miss", fc=WHT, ec=BLK, lw=1.1, fs=8.6, bold=True, clk=True)

    # Step 2: MHT-1 / MHT-2 Lookup
    rect(ax, 3.26, 2.26, 1.25, 0.78, "MHT-1 &\nMHT-2", fc=WHT, ec=BLK, lw=1.1, fs=8.7, bold=True)

    # Step 3: Diamond Decision (Hit?)
    diamond(ax, 5.38, 2.65, 1.15, 0.96, "Hit?", fs=8.8)

    # Bottom branch (No -> Update MHT)
    rect(ax, 3.26, 0.58, 1.55, 0.66, "Update MHT\n(Train)", fc=WHT, ec=BLK, lw=1.05, fs=8.4)

    # Right path (Yes -> Tracker 128b -> Segmented FIFO -> Port 1)
    rect(ax, 6.45, 2.26, 1.22, 0.78, "Tracker\n(128-bit)", fc=WHT, ec=BLK, lw=1.1, fs=8.6, bold=True)
    fifo_box(ax, 6.45, 0.62, 1.22, 0.58, cells=4, label="FIFO (8)", fs=8.5)

    # External HPDcache Port 1
    rect(ax, 8.78, 0.48, 1.06, 0.86, "HPDcache\nPort 1", fc=LGRAY, ec=BLK, lw=1.2, fs=8.6, bold=True)

    # Wires
    wire(ax, [(1.17, 2.65), (1.68, 2.65)], arrow="end")
    wire(ax, [(2.93, 2.65), (3.26, 2.65)], arrow="end")
    wire(ax, [(4.51, 2.65), (4.80, 2.65)], arrow="end")
    # Diamond -> Yes -> Tracker
    wire(ax, [(5.96, 2.65), (6.45, 2.65)], arrow="end", label="Đúng", lpos=(6.18, 2.74), lfs=7.8, italic=True)
    # Diamond -> No -> Update MHT -> MHT-1/2
    wire(ax, [(5.38, 2.17), (5.38, 0.91), (4.81, 0.91)], arrow="end", label="Sai", lpos=(5.58, 1.55), lfs=7.8, italic=True)
    wire(ax, [(3.88, 1.24), (3.88, 2.26)], arrow="end", ls="--", label="Write", lpos=(3.58, 1.72), lfs=7.6, italic=True)
    # Tracker -> FIFO -> HPDcache Port 1
    wire(ax, [(7.06, 2.26), (7.06, 1.48)], arrow="end", label="Enqueue", lpos=(7.48, 1.88), lfs=7.6, italic=True)
    wire(ax, [(7.67, 0.91), (8.78, 0.91)], arrow="end", label="Prefetch", lpos=(8.24, 1.00), lfs=7.8, italic=True)

    p = os.path.join(OUT_DIR, "hinh_3_4_2_domino_bridge.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 3.5.1: Datapath cầu nối OBI-HPDcache với 2-Slot ROB & Stage-0 Bypass
# =========================================================================
def draw_3_5_1():
    fig, ax = setup_ax(9.8, 4.3)

    # Outer Adapter Container
    rect(ax, 1.55, 0.28, 6.65, 3.74, fc=VLGRY, ec=BLK, lw=1.2, ls="--", z=1)
    ax.text(1.72, 3.82, "OBI – HPDcache Adapter", ha="left", va="center",
            fontsize=9.4, fontweight="bold", zorder=4)

    # Left: CPU LSU OBI
    rect(ax, 0.16, 1.35, 1.06, 1.55, "CPU LSU\nOBI\n(32-bit)", fc=LGRAY, ec=BLK, lw=1.2, fs=8.8, bold=True)

    # Right: HPDcache Port 0
    rect(ax, 8.56, 1.35, 1.08, 1.55, "HPDcache\nPort 0\n(64-bit)", fc=LGRAY, ec=BLK, lw=1.2, fs=8.8, bold=True)

    # Stage 1: Width Alignment
    rect(ax, 1.82, 1.68, 1.32, 1.02, "32b / 64b\nAlign", fc=WHT, ec=BLK, lw=1.1, fs=8.8, bold=True)

    # Parallel Upper Path: 2-Slot ROB
    rect(ax, 3.85, 2.48, 1.85, 0.92, "2-Slot ROB\n(In-Order)", fc=WHT, ec=BLK, lw=1.15, fs=8.8, bold=True, clk=True)

    # Parallel Lower Fast Path: Stage-0 Bypass (bold dashed frame)
    rect(ax, 3.85, 1.05, 1.85, 0.78, "Stage-0 Bypass\n(0-Cycle Path)", fc=WHT, ec=BLK, lw=1.35, ls="--", fs=8.6, bold=True)

    # Response / Error return block at bottom
    rect(ax, 3.85, 0.42, 3.20, 0.42, "Response & Error Demux", fc=WHT, ec=BLK, lw=1.0, fs=8.2)

    # Trapezoid MUX selecting ROB vs Bypass
    mux_trap(ax, 6.42, 1.56, 0.62, 1.24, "MUX", fs=8.4)

    # Request Path Wires
    wire(ax, [(1.22, 2.19), (1.82, 2.19)], arrow="end", label="Req", lpos=(1.50, 2.27), lfs=7.8, italic=True)
    wire(ax, [(3.14, 2.19), (3.48, 2.19)], arrow="none")
    dot(ax, 3.48, 2.19)
    # Upper ROB branch
    wire(ax, [(3.48, 2.19), (3.48, 2.94), (3.85, 2.94)], arrow="end")
    # Lower Stage-0 Bypass branch (bold dashed)
    wire(ax, [(3.48, 2.19), (3.48, 1.44), (3.85, 1.44)], arrow="end", ls="--", lw=1.3)
    # ROB & Bypass -> MUX
    wire(ax, [(5.70, 2.94), (6.08, 2.94), (6.08, 2.46), (6.42, 2.46)], arrow="end")
    wire(ax, [(5.70, 1.44), (6.08, 1.44), (6.08, 1.90), (6.42, 1.90)], arrow="end", ls="--", lw=1.3)
    # MUX -> HPDcache Port 0
    wire(ax, [(7.04, 2.18), (8.56, 2.18)], arrow="end", label="P0 Req", lpos=(7.80, 2.27), lfs=7.8, italic=True)

    # Response Return Path (HPDcache -> Resp Demux -> LSU)
    wire(ax, [(8.56, 1.62), (7.80, 1.62), (7.80, 0.63), (7.05, 0.63)], arrow="end", label="Rsp", lpos=(8.16, 1.70), lfs=7.8, italic=True)
    wire(ax, [(3.85, 0.63), (0.69, 0.63), (0.69, 1.35)], arrow="end", label="RValid / Err", lpos=(2.25, 0.70), lfs=7.8, italic=True)

    p = os.path.join(OUT_DIR, "hinh_3_5_1_obi_adapter.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

# =========================================================================
# HÌNH 4.1.1: Topology môi trường kiểm chứng UVM cv32_l1_env (Thông Lê H3-11)
# =========================================================================
def draw_4_1_1():
    fig, ax = setup_ax(9.8, 5.1)

    # Outer uvm_test frame
    rect(ax, 0.22, 0.20, 9.36, 4.72, fc=WHT, ec=BLK, lw=1.35, z=1)
    ax.text(0.40, 4.72, "uvm_test", ha="left", va="center", fontsize=10.0, fontweight="bold")

    # cv32_l1_env nested dashed frame
    rect(ax, 0.44, 1.38, 8.92, 3.12, fc=VLGRY, ec=BLK, lw=1.1, ls="--", z=1)
    ax.text(0.60, 4.32, "cv32_l1_env", ha="left", va="center", fontsize=9.6, fontweight="bold")

    # Left: Stacked Sequences + Control Agent
    stacked_cards(ax, 0.72, 3.44, 1.72, 0.56, "Control\nSequences", fs=8.5, z=3)
    rect(ax, 0.68, 1.56, 2.02, 1.60, fc=WHT, ec=BLK, lw=1.1, z=2)
    ax.text(0.80, 2.98, "Control Agent", ha="left", va="center", fontsize=8.8, fontweight="bold", zorder=4)
    rect(ax, 0.86, 2.30, 1.66, 0.48, "Sequencer", fc=WHT, ec=BLK, lw=1.0, fs=8.6, z=3)
    rect(ax, 0.86, 1.68, 1.66, 0.48, "Driver",    fc=WHT, ec=BLK, lw=1.0, fs=8.6, z=3)

    # Center: 9 Passive Monitors
    rect(ax, 3.00, 1.56, 2.66, 2.48, fc=WHT, ec=BLK, lw=1.1, z=2)
    ax.text(3.14, 3.84, "9 Passive Monitors", ha="left", va="center", fontsize=9.0, fontweight="bold", zorder=4)
    rect(ax, 3.22, 2.86, 2.22, 0.72, "Bus & Core\nMonitors (5)", fc=WHT, ec=BLK, lw=1.0, fs=8.6, z=3)
    rect(ax, 3.22, 1.78, 2.22, 0.72, "Microarch Probe\nMonitors (4)", fc=WHT, ec=BLK, lw=1.0, fs=8.6, z=3)

    # Right: Analysis Components
    rect(ax, 6.46, 3.32, 2.62, 0.74, "Shadow Memory\nScoreboard", fc=WHT, ec=BLK, lw=1.15, fs=8.8, bold=True, z=3)
    rect(ax, 6.46, 2.44, 2.62, 0.72, "Functional\nCoverage",       fc=WHT, ec=BLK, lw=1.15, fs=8.8, bold=True, z=3)
    rect(ax, 6.46, 1.56, 2.62, 0.72, "Performance &\nAMAT Collector", fc=WHT, ec=BLK, lw=1.15, fs=8.8, bold=True, z=3)

    # Bottom row: DUT, Non-Invasive Probe, SVA Checker
    rect(ax, 0.68, 0.42, 2.95, 0.66, "DUT\n(CV32E40P + L1 Cache)", fc=LGRAY, ec=BLK, lw=1.25, fs=8.9, bold=True, z=3)
    rect(ax, 4.08, 0.42, 2.00, 0.66, "Non-Invasive\nProbe (bind)", fc=WHT,   ec=BLK, lw=1.1,  fs=8.6, bold=True, z=3)
    rect(ax, 6.46, 0.42, 2.62, 0.66, "SVA Protocol\nChecker",      fc=WHT,   ec=BLK, lw=1.15, fs=8.8, bold=True, z=3)

    # Wires
    wire(ax, [(2.32, 3.44), (2.32, 2.78)], arrow="end")
    wire(ax, [(1.69, 2.30), (1.69, 2.16)], arrow="end")
    wire(ax, [(1.69, 1.68), (1.69, 1.08)], arrow="end", label="Drive", lpos=(1.36, 1.20), lfs=7.8, italic=True)
    wire(ax, [(3.35, 1.08), (3.35, 1.56)], arrow="end", label="Bus vif", lpos=(2.98, 1.20), lfs=7.6, italic=True)
    wire(ax, [(5.08, 1.08), (5.08, 1.56)], arrow="end", label="Probe vif", lpos=(5.48, 1.20), lfs=7.6, italic=True)

    # TLM fan-out from 9 Passive Monitors to 3 analysis components
    wire(ax, [(5.66, 2.80), (6.06, 2.80)], arrow="none", label="TLM", lpos=(5.86, 2.88), lfs=7.8, italic=True)
    dot(ax, 6.06, 2.80)
    wire(ax, [(6.06, 2.80), (6.06, 3.69), (6.46, 3.69)], arrow="end")
    wire(ax, [(6.06, 2.80), (6.46, 2.80)], arrow="end")
    wire(ax, [(6.06, 2.80), (6.06, 1.92), (6.46, 1.92)], arrow="end")

    # Bottom DUT -> Probe -> SVA
    wire(ax, [(3.63, 0.75), (4.08, 0.75)], arrow="end")
    wire(ax, [(6.08, 0.75), (6.46, 0.75)], arrow="end")

    p = os.path.join(OUT_DIR, "hinh_4_1_1_uvm_env.png")
    plt.savefig(p, dpi=300, bbox_inches="tight", pad_inches=0.06)
    plt.close()
    print("Saved:", p)

if __name__ == "__main__":
    draw_3_1_1()
    draw_3_2_2()
    draw_3_4_2()
    draw_3_5_1()
    draw_4_1_1()
