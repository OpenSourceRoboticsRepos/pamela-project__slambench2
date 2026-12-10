#!/usr/bin/env python3
"""Summarise SLAMBench logs (ours vs. the paper's icra2018_results/1080 logs).

usage: summarize.py OUT_DIR REF_DIR
Logs are named violons_lib<algo>_<dataset>.log (same naming as icra2018_results/paper_run.sh).
Per log: frames, final MeanATE (mean absolute trajectory error over the run, m), MaxATE,
mean Duration_Frame (s) -> fps, max CPU_Memory (MB).
"""
import glob
import math
import os
import sys


def parse(path):
    header, rows = None, []
    with open(path, errors="replace") as f:
        for line in f:
            line = line.rstrip("\n")
            if line.startswith("Frame Number"):
                header = line.split("\t")
                continue
            if header is None or not line or not line[0].isdigit():
                continue
            parts = line.split("\t")
            if len(parts) < len(header):
                continue
            rows.append(dict(zip(header, parts)))
    if not rows:
        return None

    def col(name):
        out = []
        for r in rows:
            try:
                v = float(r.get(name, "nan"))
            except ValueError:
                v = float("nan")
            out.append(v)
        return out

    last = rows[-1]
    dur = [d for d in col("Duration_Frame") if not math.isnan(d)]
    mem = [m for m in col("CPU_Memory") if not math.isnan(m)]
    return {
        "frames": len(rows),
        "mean_ate": float(last.get("MeanATE", "nan")),
        "max_ate": float(last.get("MaxATE", "nan")),
        "dur": sum(dur) / len(dur) if dur else float("nan"),
        "mem_mb": max(mem) / 1e6 if mem else float("nan"),
    }


def fmt(s):
    if s is None:
        return "%6s %9s %9s %9s %7s %9s" % ("-", "-", "-", "-", "-", "-")
    fps = 1.0 / s["dur"] if s["dur"] and s["dur"] > 0 else float("nan")
    return "%6d %9.4f %9.4f %9.4f %7.1f %9.1f" % (s["frames"], s["mean_ate"], s["max_ate"], s["dur"], fps, s["mem_mb"])


def main():
    out_dir, ref_dir = sys.argv[1], sys.argv[2]
    logs = sorted(glob.glob(os.path.join(out_dir, "violons_*.log")))
    cols = "%6s %9s %9s %9s %7s %9s" % ("frames", "meanATE", "maxATE", "s/frame", "fps", "mem[MB]")
    print("%-45s | %s | %s" % ("log (ours | paper GTX1080 host)", cols, cols))
    ok = 0
    for p in logs:
        name = os.path.basename(p)
        ours = parse(p)
        ref_p = os.path.join(ref_dir, name)
        ref = parse(ref_p) if os.path.exists(ref_p) else None
        print("%-45s | %s | %s" % (name[len("violons_"):-4][:45], fmt(ours), fmt(ref)))
        if ours is not None and not math.isnan(ours["mean_ate"]):
            ok += 1
    print("SUMMARY: %d/%d runs produced a trajectory with ATE" % (ok, len(logs)))


if __name__ == "__main__":
    main()
