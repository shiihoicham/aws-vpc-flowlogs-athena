#!/usr/bin/env python3
"""Generate Week 4 analysis charts from Athena View CSV exports."""

import csv
import os
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches


SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(SCRIPT_DIR)
EV_DIR = os.path.join(REPO_ROOT, "evidence", "week4")


def read_csv(filename):
    """Load rows from a CSV file inside evidence/week4/."""
    path = os.path.join(EV_DIR, filename)
    with open(path, newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def save_fig(fig, filename):
    """Tighten layout, save figure at 150 DPI, and close it."""
    plt.tight_layout()
    out_path = os.path.join(EV_DIR, filename)
    plt.savefig(out_path, dpi=150)
    plt.close(fig)
    print("Saved:", out_path)


def plot_slowscan_ssh_timeline():
    """Plot 1-minute timeline for Week 4 Slow Scan (nmap -T2) and SSH Probe."""
    rows = [
        r for r in read_csv("09-query-week4-views_q3.csv")
        if r["srcaddr"] == "10.0.7.16" and r["dstaddr"] == "10.0.12.117"
    ]
    rows.sort(key=lambda r: r["window_utc"])

    times = [r["window_utc"][11:16] for r in rows]
    total = [int(r["total_flows"]) for r in rows]
    rejected = [int(r["rejected_flows"]) for r in rows]
    ssh = [int(r["ssh_port22_flows"]) for r in rows]
    ports = [int(r["distinct_dst_ports"]) for r in rows]

    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(10.5, 6.8), sharex=True)

    x = list(range(len(times)))
    width = 0.27
    b1 = ax1.bar([i - width for i in x], total, width, label="Total Flows", color="#1f77b4", alpha=0.9)
    b2 = ax1.bar(x, rejected, width, label="Rejected Flows", color="#d62728", alpha=0.9)
    b3 = ax1.bar([i + width for i in x], ssh, width, label="SSH Port-22 Flows", color="#ff7f0e", alpha=0.92)

    for bars in (b1, b2, b3):
        for bar in bars:
            h = bar.get_height()
            if h > 0:
                ax1.text(bar.get_x() + bar.get_width() / 2, h + 5, str(int(h)), ha="center", va="bottom", fontsize=8.5)

    ax1.set_ylabel("Flow Count (1-min window)")
    ax1.set_title("Week 4 Traffic Timeline (10.0.7.16 -> 10.0.12.117): Slow nmap -T2 & SSH Brute-Force Probe")
    ax1.set_ylim(0, max(total) * 1.18)
    ax1.legend(loc="upper right")
    ax1.grid(axis="y", linestyle="--", alpha=0.4)

    bar_colors = ["#2ca02c" if p <= 1 else "#9467bd" if s > 30 else "#1f77b4" for p, s in zip(ports, ssh)]
    bars_p = ax2.bar(x, ports, width=0.5, color=bar_colors, alpha=0.88)
    for bar, p in zip(bars_p, ports):
        ax2.text(bar.get_x() + bar.get_width() / 2, p + 2.5, str(p), ha="center", va="bottom", fontsize=9)

    ax2.annotate(
        "Phase 2: nmap -T2 slow scan\n(131.75s across 10:58-11:00)",
        xy=(1.76, 115), xytext=(0.12, 98),
        arrowprops=dict(arrowstyle="->", color="#1f77b4", lw=1.2),
        fontsize=8.5, fontweight="bold", color="#1f77b4",
    )
    ax2.annotate(
        "Phase 3: SSH port-22 probe\n(45 SYN attempts, REJECT at target ENI)",
        xy=(4.0, 22), xytext=(3.02, 76),
        arrowprops=dict(arrowstyle="->", color="#ff7f0e", lw=1.2),
        fontsize=8.5, fontweight="bold", color="#c25900",
    )

    ax2.set_xticks(x)
    ax2.set_xticklabels(times, fontsize=9.5)
    ax2.set_xlabel("UTC Time Window (2027-01-01)")
    ax2.set_ylabel("Distinct Target Ports")
    ax2.set_title("Distinct Destination Ports Probed per Minute")
    ax2.set_ylim(0, max(ports) * 1.24)
    ax2.grid(axis="y", linestyle="--", alpha=0.4)

    save_fig(fig, "05-chart-week4-slowscan-ssh-timeline.png")


def plot_burst_vs_slow_alerts():
    """Compare Week 2 Burst Scan (-T4) vs Week 4 Slow Scan (-T2) from v_port_scan_alerts."""
    rows = [
        r for r in read_csv("09-query-week4-views_q1.csv")
        if r["srcaddr"] == "10.0.7.16" and r["dstaddr"] == "10.0.12.117"
    ]
    rows.sort(key=lambda r: r["window_5m_utc"])

    labels = []
    for r in rows:
        ts = r["window_5m_utc"][:16]
        if ts.startswith("2026-12-17 16:05"):
            tag = "W2 Burst (-T4)\n12-17 16:05"
        elif ts.startswith("2026-12-17 16:10"):
            tag = "W2 Burst Tail\n12-17 16:10"
        elif ts.startswith("2027-01-01 10:55"):
            tag = "W4 Slow (-T2)\n01-01 10:55"
        else:
            tag = "W4 Slow+SSH\n01-01 11:00"
        labels.append(tag)

    total = [int(r["total_flows"]) for r in rows]
    rejected = [int(r["rejected_flows"]) for r in rows]
    ports = [int(r["distinct_dst_ports"]) for r in rows]
    ssh = [int(r["ssh_probe_flows"]) for r in rows]

    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(12.2, 5.2))
    x = list(range(len(labels)))
    w = 0.35

    b1 = ax1.bar([i - w / 2 for i in x], total, w, label="Total Flows", color="#1f77b4", alpha=0.9)
    b2 = ax1.bar([i + w / 2 for i in x], rejected, w, label="Rejected Flows", color="#d62728", alpha=0.9)
    for bars in (b1, b2):
        for bar in bars:
            h = bar.get_height()
            ax1.text(bar.get_x() + bar.get_width() / 2, h + 80, f"{int(h):,}", ha="center", va="bottom", fontsize=8.5)
    ax1.set_xticks(x)
    ax1.set_xticklabels(labels, fontsize=8.8)
    ax1.set_ylabel("Flow Count (5-min window)")
    ax1.set_title("Flow Volume & Rejects: Week 2 Burst vs Week 4 Slow Scan")
    ax1.set_ylim(0, max(total) * 1.16)
    ax1.legend(loc="upper right")
    ax1.grid(axis="y", linestyle="--", alpha=0.4)

    b3 = ax2.bar([i - w / 2 for i in x], ports, w, label="Distinct Dst Ports", color="#9467bd", alpha=0.9)
    b4 = ax2.bar([i + w / 2 for i in x], ssh, w, label="SSH Port-22 Flows", color="#ff7f0e", alpha=0.92)
    for bars in (b3, b4):
        for bar in bars:
            h = bar.get_height()
            ax2.text(bar.get_x() + bar.get_width() / 2, h + 18, f"{int(h):,}", ha="center", va="bottom", fontsize=8.5)
    ax2.set_xticks(x)
    ax2.set_xticklabels(labels, fontsize=8.8)
    ax2.set_ylabel("Count")
    ax2.set_title("Distinct Ports vs SSH Brute-Force Signals (v_port_scan_alerts)")
    ax2.set_ylim(0, max(ports) * 1.16)
    ax2.legend(loc="upper right")
    ax2.grid(axis="y", linestyle="--", alpha=0.4)

    save_fig(fig, "06-chart-week4-burst-vs-slow-alerts.png")


def plot_external_scanners():
    """Plot top external Internet scanners isolated by v_external_scanners."""
    rows = read_csv("09-query-week4-views_q2.csv")
    rows.sort(key=lambda r: (int(r["rejected_flows"]), int(r["distinct_dst_ports"])), reverse=True)
    top = rows[:12][::-1]

    ylabels = [f"{r['external_src_ip']} -> {r['target_private_ip']} ({r['year']}-{r['month']}-{r['day']})" for r in top]
    rej = [int(r["rejected_flows"]) for r in top]
    ports = [int(r["distinct_dst_ports"]) for r in top]
    ssh = [int(r["ssh_attempts"]) for r in top]
    colors = ["#d62728" if r["year"] == "2027" else "#4c78a8" for r in top]

    fig, ax = plt.subplots(figsize=(11.2, 5.8))
    y = list(range(len(top)))
    bars = ax.barh(y, rej, color=colors, alpha=0.9, height=0.64)

    for bar, r_cnt, p_cnt, s_cnt in zip(bars, rej, ports, ssh):
        note = f"{r_cnt} REJECT | {p_cnt} port(s)"
        if s_cnt > 0:
            note += f" | {s_cnt} SSH"
        ax.text(r_cnt + 0.4, bar.get_y() + bar.get_height() / 2, note, va="center", fontsize=8.5)

    ax.set_yticks(y)
    ax.set_yticklabels(ylabels, fontsize=8.8)
    ax.set_xlabel("Rejected Flows (100% Reject Rate)")
    ax.set_title("Top External Internet Scanners Captured Across VPC Sessions (v_external_scanners)")
    ax.set_xlim(0, max(rej) * 1.48)
    ax.grid(axis="x", linestyle="--", alpha=0.4)

    legend_handles = [
        mpatches.Patch(color="#d62728", alpha=0.9, label="2027-01-01 (Week 4 Session)"),
        mpatches.Patch(color="#4c78a8", alpha=0.9, label="2026-12-17 (Week 2 Session)"),
    ]
    ax.legend(handles=legend_handles, loc="lower right")

    save_fig(fig, "07-chart-week4-external-scanners.png")


if __name__ == "__main__":
    plot_slowscan_ssh_timeline()
    plot_burst_vs_slow_alerts()
    plot_external_scanners()
