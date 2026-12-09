#!/usr/bin/env python3
"""analyze.py -- summarize benchmark frame logs (tools/bench/bench.sh run).

    python analyze.py [--from S] [--to S] <name.csv>...

Each .csv has one line per frame: monotonic wall time, simulation time (s).
Only frames whose simulation time is in [from, to] count, so every run is
measured over the same stretch of the race. A .sys file next to the .csv
(uptime, SoC temperature in m°C, CPU clock in kHz) adds the peak
temperature and the lowest CPU clock seen during the run.
"""
import argparse
import os
import statistics


def load(path, t0, t1):
    wall = []
    with open(path) as f:
        next(f, None)
        for line in f:
            w, s = line.split(",")[:2]
            if t0 <= float(s) <= t1:
                wall.append(float(w))
    return wall


def sysinfo(path, wall):
    """Peak temperature, lowest CPU clock, busiest core %, all cores %, GPU %
    over the wall-clock window [w0, w1] (/proc/uptime and the frame log's
    CLOCK_MONOTONIC agree on a Pi that never suspends)."""
    w0, w1 = wall[0], wall[-1]
    rows = []
    if os.path.exists(path):
        with open(path) as f:
            for line in f:
                v = line.split()
                if len(v) == 16 and w0 <= float(v[0]) <= w1:
                    rows.append([float(x) for x in v])
    if len(rows) < 2:
        return None
    a, b = rows[0], rows[-1]
    cores = [(b[3 + 2 * i] - a[3 + 2 * i]) / max(1, b[4 + 2 * i] - a[4 + 2 * i]) * 100
             for i in range(4)]
    gpu = (b[11] - a[11]) / max(1, b[13] - a[13]) * 100
    # Frames drawn between the first and the last sample: per-frame costs.
    frames = max(1, sum(1 for w in wall if a[0] <= w <= b[0]))
    return {
        "gpu_ms": (b[11] - a[11]) / 1e6 / frames,
        "main_pct": (b[14] - a[14]) / max(0.01, b[0] - a[0]),
        "main_ms": (b[14] - a[14]) * 10 / frames,
        "temp_max": max(r[1] for r in rows) / 1000,
        "cpu_min_mhz": min(r[2] for r in rows) / 1000,
        "core_max": max(cores),
        "cpu_all": sum(cores) / 4,
        "gpu": gpu,
    }


def summarize(path, t0, t1):
    wall = load(path, t0, t1)
    if len(wall) < 10:
        return None
    dts = [(b - a) * 1000 for a, b in zip(wall, wall[1:])]
    dts_sorted = sorted(dts)
    worst = dts_sorted[-max(1, len(dts) // 100):]
    si = sysinfo(path[:-4] + ".sys", wall) or {}
    return {
        "frames": len(dts),
        "avg_fps": len(dts) / (wall[-1] - wall[0]),
        "median_ms": statistics.median(dts),
        "p99_ms": dts_sorted[int(len(dts) * 0.99)],
        "low1_fps": 1000 / statistics.mean(worst),
        "max_ms": dts_sorted[-1],
        **si,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--from", dest="t0", type=float, default=10.0)
    ap.add_argument("--to", dest="t1", type=float, default=1e9)
    ap.add_argument("csv", nargs="+")
    a = ap.parse_args()
    print(f"{'run':28} {'avg fps':>8} {'1% low':>7} {'median':>7} {'p99 ms':>7} "
          f"{'max ms':>7} {'temp':>5} {'MHz':>5} {'core%':>5} {'cpu%':>5} {'gpu%':>5} {'gpu ms':>6} {'main%':>5} {'main ms':>7}")
    for p in a.csv:
        r = summarize(p, a.t0, a.t1)
        name = os.path.basename(p)[:-4]
        if not r:
            print(f"{name:28} (no frames in the window)")
            continue
        def g(k, fmt):
            return format(r[k], fmt) if k in r else "-"
        print(f"{name:28} {r['avg_fps']:8.1f} {r['low1_fps']:7.1f} {r['median_ms']:7.1f} "
              f"{r['p99_ms']:7.1f} {r['max_ms']:7.1f} {g('temp_max', '5.0f'):>5} "
              f"{g('cpu_min_mhz', '5.0f'):>5} {g('core_max', '5.0f'):>5} "
              f"{g('cpu_all', '5.0f'):>5} {g('gpu', '5.0f'):>5} {g('gpu_ms', '6.1f'):>6} "
              f"{g('main_pct', '5.0f'):>5} {g('main_ms', '7.1f'):>7}")


if __name__ == "__main__":
    main()
