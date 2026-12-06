import csv, os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

RESULTS_DIR = r"D:\antigravity\thesis_word\src\work\uvm\results"
OUT_DIR = r"D:\antigravity\thesis_word\src\main\figures"
os.makedirs(OUT_DIR, exist_ok=True)

plt.rcParams.update({
    "font.family": "serif",
    "font.serif": ["Times New Roman", "DejaVu Serif"],
    "font.size": 10.5,
    "axes.titlesize": 11,
    "axes.titleweight": "bold",
    "axes.labelsize": 10.5,
    "xtick.labelsize": 9.8,
    "ytick.labelsize": 9.8,
    "legend.fontsize": 9.0,
    "figure.facecolor": "white",
    "axes.facecolor": "white",
    "savefig.facecolor": "white",
    "axes.edgecolor": "#000000",
    "axes.linewidth": 0.9,
    "hatch.linewidth": 0.75,
})

wl_rows = []
with open(os.path.join(RESULTS_DIR, "domino_wl_detail.csv"), newline="", encoding="utf-8") as f:
    for r in csv.DictReader(f):
        wl_rows.append(r)

labels_compact = ["WL-1\n(Pointer)", "WL-2\n(Divergent)", "WL-3\n(HighLat)", "WL-4\n(Control)"]
labels_full = ["WL-1\n(PointerChase)", "WL-2\n(DivergentMHT2)", "WL-3\n(HighLatDRAM)", "WL-4\n(BaseControl)"]
x = np.arange(len(wl_rows))

cyc_pf0 = [int(r["cycles_pf0"]) for r in wl_rows]
cyc_pf1 = [int(r["cycles_pf1"]) for r in wl_rows]
miss_pf0 = [int(r["miss_pf0"]) for r in wl_rows]
miss_pf1 = [int(r["miss_pf1"]) for r in wl_rows]
cov_pct = [float(r["miss_coverage_pct"]) for r in wl_rows]
acc_pct = [float(r["accuracy_pct"]) for r in wl_rows]
over_pct = [float(r["overpred_pct"]) for r in wl_rows]
speedup = [float(r["speedup"]) for r in wl_rows]

badge_bw = dict(boxstyle="square,pad=0.18", facecolor="white", edgecolor="#000000", linewidth=0.75, alpha=0.98)

# =========================================================================
# HÌNH 4.5.2a: L1-D Misses (PF=0 vs PF=1) + Execution Cycles & Speedup (B&W)
# =========================================================================
fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(9.8, 4.2), dpi=300)
w = 0.35

# Subplot (a): L1-D Misses
b1 = ax1.bar(x - w/2, miss_pf0, w, label="Tắt Domino (PF = 0)",
             color="#BFBFBF", edgecolor="#000000", linewidth=0.85)
b2 = ax1.bar(x + w/2, miss_pf1, w, label="Bật Domino (PF = 1)",
             color="#FFFFFF", edgecolor="#000000", linewidth=0.85, hatch="///")
ax1.set_title("(a) Số lần trượt đọc L1-D", pad=10)
ax1.set_ylabel("Số lần trượt (miss)")
ax1.set_xticks(x)
ax1.set_xticklabels(labels_compact)
ax1.set_ylim(0, 22.5)
ax1.grid(axis="y", linestyle=":", alpha=0.6, color="#666666")
ax1.set_axisbelow(True)
ax1.legend(loc="upper right", frameon=True, facecolor="white", edgecolor="#000000", framealpha=1.0)

for bar in list(b1) + list(b2):
    h = bar.get_height()
    ax1.text(bar.get_x() + bar.get_width()/2, h + 0.42, f"{int(h)}",
             ha="center", va="bottom", fontsize=9.2, fontweight="bold", color="#000000")

# Subplot (b): Execution Cycles + Speedup (zero overlap: lift speedup curve clearly above bars)
c1 = ax2.bar(x - w/2, cyc_pf0, w, label="Chu kỳ (PF = 0)",
             color="#BFBFBF", edgecolor="#000000", linewidth=0.85)
c2 = ax2.bar(x + w/2, cyc_pf1, w, label="Chu kỳ (PF = 1)",
             color="#FFFFFF", edgecolor="#000000", linewidth=0.85, hatch="///")
ax2.set_title("(b) Chu kỳ thực thi và hệ số tăng tốc", pad=10)
ax2.set_ylabel("Số chu kỳ (cycles)")
ax2.set_xticks(x)
ax2.set_xticklabels(labels_compact)
ax2.set_ylim(0, 6200)
ax2.grid(axis="y", linestyle=":", alpha=0.6, color="#666666")
ax2.set_axisbelow(True)

for bar in list(c1) + list(c2):
    h = bar.get_height()
    ax2.text(bar.get_x() + bar.get_width()/2, h + 95, f"{int(h):,}".replace(",", "."),
             ha="center", va="bottom", fontsize=8.3, color="#000000")

ax2_r = ax2.twinx()
ax2_r.plot(x, speedup, color="#000000", linestyle="-", marker="D", markersize=5.8,
           markerfacecolor="#000000", markeredgecolor="#000000", linewidth=1.6,
           label="Tăng tốc (Speedup)", zorder=6)
ax2_r.set_ylabel("Hệ số tăng tốc (x)", color="#000000")
ax2_r.tick_params(axis="y", labelcolor="#000000")
# Map speedup [1.00..1.26] cleanly into the upper band [45%..88%] above all bar-top numbers!
ax2_r.set_ylim(0.45, 1.44)
offsets_382 = [0.070, 0.070, 0.070, 0.070]
for xi, sp, dy in zip(x, speedup, offsets_382):
    ax2_r.text(xi, sp + dy, f"{sp:.2f}x".replace(".", ","),
               ha="center", va="center", fontsize=8.4, fontweight="bold",
               color="#000000", bbox=badge_bw, zorder=7)

h_a, l_a = ax2.get_legend_handles_labels()
h_b, l_b = ax2_r.get_legend_handles_labels()
ax2.legend(h_a + h_b, l_a + l_b, loc="upper left", frameon=True,
           facecolor="white", edgecolor="#000000", framealpha=1.0, fontsize=8.4)

plt.tight_layout(pad=1.3)
p_382 = os.path.join(OUT_DIR, "hinh_3_8_2_domino_miss_speedup.png")
plt.savefig(p_382, dpi=300, bbox_inches="tight")
plt.close()
print("Saved:", p_382)

# =========================================================================
# HÌNH 4.5.2b: Domino Miss Coverage, Accuracy, Overprediction & Speedup (B&W)
# =========================================================================
fig, ax = plt.subplots(figsize=(8.8, 4.3), dpi=300)
w3 = 0.24

g1 = ax.bar(x - w3, cov_pct, w3, label="Độ phủ trượt (Miss Coverage)",
            color="#4D4D4D", edgecolor="#000000", linewidth=0.85)
g2 = ax.bar(x, acc_pct, w3, label="Độ chính xác (Accuracy)",
            color="#FFFFFF", edgecolor="#000000", linewidth=0.85, hatch="///")
g3 = ax.bar(x + w3, over_pct, w3, label="Tỷ lệ nạp thừa (Overprediction)",
            color="#E6E6E6", edgecolor="#000000", linewidth=0.85, hatch="...")

ax.set_ylabel("Tỷ lệ phần trăm (%)")
ax.set_xticks(x)
ax.set_xticklabels(labels_full)
ax.set_ylim(0, 125)
ax.grid(axis="y", linestyle=":", alpha=0.6, color="#666666")
ax.set_axisbelow(True)

for bar in list(g1) + list(g2) + list(g3):
    h = bar.get_height()
    ax.text(bar.get_x() + bar.get_width()/2, h + 1.8, f"{h:.1f}%".replace(".", ","),
            ha="center", va="bottom", fontsize=8.4, color="#000000")

ax_r = ax.twinx()
ax_r.plot(x, speedup, color="#000000", linestyle="--", marker="o", markersize=6.2,
          markerfacecolor="#FFFFFF", markeredgecolor="#000000", markeredgewidth=1.4,
          linewidth=1.7, label="Hệ số tăng tốc (Speedup)", zorder=6)
ax_r.set_ylabel("Hệ số tăng tốc (x)", color="#000000")
ax_r.tick_params(axis="y", labelcolor="#000000")
ax_r.set_ylim(0.75, 1.48)
offsets_452 = [-0.068, -0.068, -0.072, 0.062]
for xi, sp, dy in zip(x, speedup, offsets_452):
    ax_r.text(xi, sp + dy, f"{sp:.2f}x".replace(".", ","),
              ha="center", va="center", fontsize=8.6, fontweight="bold",
              color="#000000", bbox=badge_bw, zorder=7)

h1, l1 = ax.get_legend_handles_labels()
h2, l2 = ax_r.get_legend_handles_labels()
ax.legend(h1 + h2, l1 + l2, loc="lower center", bbox_to_anchor=(0.5, 1.03), ncol=2,
          frameon=True, facecolor="white", edgecolor="#000000", framealpha=1.0)

plt.tight_layout(pad=1.0)
p_452 = os.path.join(OUT_DIR, "hinh_4_5_2_domino_quality_speedup.png")
plt.savefig(p_452, dpi=300, bbox_inches="tight")
plt.close()
print("Saved:", p_452)

# =========================================================================
# HÌNH 4.5.3: AXI4 L2 Latency Sweep (U5-01) (B&W)
# =========================================================================
sw_rows = []
with open(os.path.join(RESULTS_DIR, "uvm_p6_latency_sweep.csv"), newline="", encoding="utf-8") as f:
    for r in csv.DictReader(f):
        sw_rows.append(r)

sw_labels = [r["profile"] for r in sw_rows]
sw_x = np.arange(len(sw_rows))
sw_cyc = [int(r["exec_cycles"]) for r in sw_rows]
sw_dc_hit = [float(r["dc_hit_pct"]) for r in sw_rows]
sw_ld_lat = [float(r["ld_lat_avg"]) for r in sw_rows]

fig, (s1, s2) = plt.subplots(1, 2, figsize=(9.6, 4.0), dpi=300)
sb1 = s1.bar(sw_x, sw_cyc, 0.46, color="#BFBFBF", edgecolor="#000000", linewidth=0.85, hatch="//")
s1.set_title("(a) Tổng chu kỳ thực thi theo cấu hình trễ", pad=10)
s1.set_ylabel("Tổng chu kỳ (cycles)")
s1.set_xticks(sw_x)
s1.set_xticklabels(sw_labels, fontsize=9.0)
s1.set_ylim(0, 13200)
s1.grid(axis="y", linestyle=":", alpha=0.6, color="#666666")
s1.set_axisbelow(True)
for bar in sb1:
    h = bar.get_height()
    s1.text(bar.get_x() + bar.get_width()/2, h + 210, f"{int(h):,}".replace(",", "."),
            ha="center", va="bottom", fontsize=9.0, fontweight="bold", color="#000000")

sb2 = s2.bar(sw_x, sw_dc_hit, 0.44, color="#E0E0E0", edgecolor="#000000", linewidth=0.85,
             label="Tỷ lệ trúng D-Cache (%)")
s2.set_title("(b) Tỷ lệ trúng D-Cache và độ trễ đọc TB", pad=10)
s2.set_ylabel("Tỷ lệ trúng D-Cache (%)", color="#000000")
s2.tick_params(axis="y", labelcolor="#000000")
s2.set_xticks(sw_x)
s2.set_xticklabels(sw_labels, fontsize=9.0)
s2.set_ylim(50, 82)
s2.grid(axis="y", linestyle=":", alpha=0.6, color="#666666")
s2.set_axisbelow(True)
for bar in sb2:
    h = bar.get_height()
    s2.text(bar.get_x() + bar.get_width()/2, h + 0.80, f"{h:.2f}%".replace(".", ","),
            ha="center", va="bottom", fontsize=8.6, color="#000000", fontweight="bold")

s2_r = s2.twinx()
s2_r.plot(sw_x, sw_ld_lat, color="#000000", linestyle="-.", marker="s", markersize=5.8,
          markerfacecolor="#000000", markeredgecolor="#000000", linewidth=1.6,
          label="Độ trễ đọc TB (chu kỳ)", zorder=6)
s2_r.set_ylabel("Độ trễ đọc trung bình (chu kỳ)", color="#000000")
s2_r.tick_params(axis="y", labelcolor="#000000")
s2_r.set_ylim(3.5, 13.8)
for xi, lv in zip(sw_x, sw_ld_lat):
    s2_r.text(xi, lv - 0.82, f"{lv:.2f}".replace(".", ","),
              ha="center", va="center", fontsize=8.4, color="#000000",
              fontweight="bold", bbox=badge_bw, zorder=7)

ha, la = s2.get_legend_handles_labels()
hb, lb = s2_r.get_legend_handles_labels()
s2.legend(ha + hb, la + lb, loc="upper left", frameon=True,
          facecolor="white", edgecolor="#000000", framealpha=1.0, fontsize=8.3)

plt.tight_layout(pad=1.2)
p_453 = os.path.join(OUT_DIR, "hinh_4_5_3_latency_sweep.png")
plt.savefig(p_453, dpi=300, bbox_inches="tight")
plt.close()
print("Saved:", p_453)
