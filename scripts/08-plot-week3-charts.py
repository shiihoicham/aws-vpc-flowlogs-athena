#!/usr/bin/env python3
"""Generate Week 3 visualization charts directly from exported Athena CSV files."""

import csv
import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
EV_DIR = os.path.join(REPO_ROOT, "evidence", "week3")


def read_csv(filename):
    path = os.path.join(EV_DIR, filename)
    with open(path, "r", encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def plot_timeline_spike():
    rows = read_csv("07-volume-spike-and-reject-ratio_q1.csv")
    times = [r["window_utc"][11:16] for r in rows]
    rej = [int(r["rejected_flows"]) for r in rows]
    acc = [int(r["accepted_flows"]) for r in rows]
    ports = [int(r["distinct_dst_ports"]) for r in rows]
    x = list(range(len(times)))

    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(11, 6.5), sharex=True)
    ax1.bar(x, rej, label="REJECT flows", color="#d62728", alpha=0.85)
    ax1.bar(x, acc, bottom=rej, label="ACCEPT flows", color="#1f77b4", alpha=0.85)
    ax1.set_ylabel("Flow count / min")
    ax1.set_title("VPC Flow Logs 1-Minute Timeline (2026-12-17 UTC): Burst Scan Spike at 16:09")
    ax1.legend(loc="upper left")
    ax1.grid(axis="y", linestyle="--", alpha=0.4)

    peak_idx = max(range(len(rows)), key=lambda i: int(rows[i]["total_flows"]))
    peak_total = int(rows[peak_idx]["total_flows"])
    ax1.annotate(
        f"Peak 16:09 UTC\n{peak_total} flows\n({rej[peak_idx]} REJECT)",
        xy=(peak_idx, peak_total),
        xytext=(max(0, peak_idx - 10), peak_total * 0.72),
        arrowprops={"arrowstyle": "->", "color": "black"},
        fontsize=9,
        bbox={"boxstyle": "round,pad=0.3", "fc": "#fff3cd", "ec": "#856404"},
    )

    ax2.plot(x, ports, marker="o", markersize=4, color="#ff7f0e", linewidth=1.8, label="Distinct dst ports")
    ax2.set_ylabel("Distinct dst ports")
    ax2.set_xlabel("Time (UTC, HH:MM)")
    ax2.legend(loc="upper left")
    ax2.grid(True, linestyle="--", alpha=0.4)

    step = 4
    ax2.set_xticks(x[::step])
    ax2.set_xticklabels(times[::step], rotation=45, ha="right", fontsize=8)

    plt.tight_layout()
    out_path = os.path.join(EV_DIR, "05-chart-timeline-spike.png")
    plt.savefig(out_path, dpi=150)
    plt.close(fig)
    print("Saved:", out_path)


def plot_external_vs_internal():
    scope_rows = read_csv("06-separate-external-vs-internal_q1.csv")
    ext_rows = [
        r for r in read_csv("06-separate-external-vs-internal_q2.csv")
        if int(r["rejected_flows"]) > 0
    ]
    ext_rows.sort(key=lambda r: (int(r["rejected_flows"]), int(r["distinct_dst_ports"])), reverse=True)
    top_ext = ext_rows[:8]

    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(12, 5))

    labels_map = {
        "INTERNAL_VPC_TRAFFIC": "Internal VPC\n(10.0.x -> 10.0.x)",
        "EXTERNAL_INTERNET_INBOUND": "External Inbound\n(Internet -> VPC)",
        "INTERNAL_TO_INTERNET_EGRESS": "Internal Egress\n(VPC -> Internet)",
    }
    scopes = [labels_map.get(r["traffic_scope"], r["traffic_scope"]) for r in scope_rows]
    rej_s = [int(r["rejected_flows"]) for r in scope_rows]
    acc_s = [int(r["accepted_flows"]) for r in scope_rows]
    sx = list(range(len(scopes)))

    ax1.bar(sx, rej_s, color="#d62728", alpha=0.85, label="REJECT")
    ax1.bar(sx, acc_s, bottom=rej_s, color="#1f77b4", alpha=0.85, label="ACCEPT")
    ax1.set_xticks(sx)
    ax1.set_xticklabels(scopes, fontsize=9)
    ax1.set_ylabel("Flow count")
    ax1.set_title("Traffic Origin Separation (Internal vs External)")
    ax1.set_ylim(0, max(int(r["total_flows"]) for r in scope_rows) * 1.18)
    ax1.legend()
    ax1.grid(axis="y", linestyle="--", alpha=0.4)
    for i, r in enumerate(scope_rows):
        tot = int(r["total_flows"])
        pct = r["reject_rate_pct"]
        ax1.text(i, tot + 140, f"{tot}\n({pct}% REJ)", ha="center", fontsize=8)

    ext_labels = [f"{r['external_src_ip']}\n(->{r['target_private_ip']})" for r in top_ext][::-1]
    ext_rej = [int(r["rejected_flows"]) for r in top_ext][::-1]
    ey = list(range(len(ext_labels)))

    ax2.barh(ey, ext_rej, color="#9467bd", alpha=0.88)
    ax2.set_yticks(ey)
    ax2.set_yticklabels(ext_labels, fontsize=8)
    ax2.set_xlabel("Rejected flows")
    ax2.set_title("Top Blocked External Scanners (REJECT > 0)")
    ax2.set_xlim(0, max(ext_rej) * 1.14)
    ax2.grid(axis="x", linestyle="--", alpha=0.4)
    for i, val in enumerate(ext_rej):
        ax2.text(val + 0.4, i, str(val), va="center", fontsize=8)

    plt.tight_layout()
    out_path = os.path.join(EV_DIR, "06-chart-external-vs-internal.png")
    plt.savefig(out_path, dpi=150)
    plt.close(fig)
    print("Saved:", out_path)


def plot_partition_benchmark():
    rows = read_csv("benchmark_partition_projection.csv")
    modes_map = {
        "filtered_day_and_hour": "Day + Hour\n(year/month/day/hour)",
        "filtered_day_only": "Day Only\n(year/month/day)",
        "unfiltered_month": "Full Month\n(year/month)",
    }
    modes = [modes_map.get(r["mode"], r["mode"]) for r in rows]
    exec_ms = [int(r["execution_time_ms"]) for r in rows]
    scanned_kb = [round(int(r["data_scanned_bytes"]) / 1024.0, 2) for r in rows]
    x = list(range(len(modes)))

    fig, (ax1, ax2) = plt.subplots(1, 2, figsize=(10.5, 4.3))

    bars1 = ax1.bar(x, exec_ms, color=["#2ca02c", "#ff7f0e", "#d62728"], alpha=0.88, width=0.52)
    ax1.set_xticks(x)
    ax1.set_xticklabels(modes, fontsize=9)
    ax1.set_ylabel("Execution Time (ms)")
    ax1.set_title("Athena Query Latency by Partition Scope")
    ax1.set_ylim(0, max(exec_ms) * 1.18)
    ax1.grid(axis="y", linestyle="--", alpha=0.4)
    for b, val in zip(bars1, exec_ms):
        ax1.text(b.get_x() + b.get_width() / 2, val + 18, f"{val} ms", ha="center", fontsize=9)

    bars2 = ax2.bar(x, scanned_kb, color=["#2ca02c", "#ff7f0e", "#d62728"], alpha=0.88, width=0.52)
    ax2.set_xticks(x)
    ax2.set_xticklabels(modes, fontsize=9)
    ax2.set_ylabel("Data Scanned (KB)")
    ax2.set_title("Athena Data Scanned by Partition Scope")
    ax2.set_ylim(0, max(scanned_kb) * 1.18)
    ax2.grid(axis="y", linestyle="--", alpha=0.4)
    for b, val in zip(bars2, scanned_kb):
        ax2.text(b.get_x() + b.get_width() / 2, val + 0.12, f"{val} KB", ha="center", fontsize=9)

    plt.tight_layout()
    out_path = os.path.join(EV_DIR, "07-chart-partition-benchmark.png")
    plt.savefig(out_path, dpi=150)
    plt.close(fig)
    print("Saved:", out_path)


if __name__ == "__main__":
    plot_timeline_spike()
    plot_external_vs_internal()
    plot_partition_benchmark()
