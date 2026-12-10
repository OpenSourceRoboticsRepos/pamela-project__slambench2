#!/usr/bin/env python3
"""Recompute ATE uniformly for our logs and the paper's logs from the raw estimated positions.

usage: recompute_ate.py GROUNDTRUTH.txt LOG [LOG ...]
Reads the per-frame Timestamp and X/Y/Z columns of SLAMBench logs (raw, unaligned positions),
associates each estimate with the nearest ground-truth position (|dt| < 20 ms), aligns the whole
trajectory to ground truth with Horn/Umeyama (SE3, and Sim3 for monocular scale) and prints
mean / RMSE translational ATE. Independent of the framework's own (version-dependent) alignment.
"""
import sys
import numpy as np


def load_gt(path):
    rows = []
    for line in open(path):
        if line.startswith("#") or not line.strip():
            continue
        v = line.replace(",", " ").split()
        rows.append([float(x) for x in v[:4]])
    return np.array(rows)


def load_log(path):
    header, ts, xyz = None, [], []
    for line in open(path, errors="replace"):
        line = line.rstrip("\n")
        if line.startswith("Frame Number"):
            header = line.split("\t")
            ix, iy, iz, it = header.index("X"), header.index("Y"), header.index("Z"), header.index("Timestamp")
            continue
        if header is None or not line or not line[0].isdigit():
            continue
        p = line.split("\t")
        if len(p) < len(header):
            continue
        try:
            ts.append(float(p[it])); xyz.append([float(p[ix]), float(p[iy]), float(p[iz])])
        except ValueError:
            pass
    return np.array(ts), np.array(xyz)


def align(model, data, scale):
    """Umeyama: find s,R,t minimising |s R model + t - data|."""
    mu_m, mu_d = model.mean(0), data.mean(0)
    m, d = model - mu_m, data - mu_d
    U, D, Vt = np.linalg.svd(d.T @ m / len(m))
    S = np.eye(3)
    if np.linalg.det(U) * np.linalg.det(Vt) < 0:
        S[2, 2] = -1
    R = U @ S @ Vt
    s = (np.trace(np.diag(D) @ S) / (m ** 2).sum(1).mean()) if scale else 1.0
    t = mu_d - s * R @ mu_m
    return (s * (R @ model.T)).T + t, s


def main():
    gt = load_gt(sys.argv[1])
    print("%-50s %6s %9s %9s %9s %9s %7s" % ("log", "pairs", "SE3_mean", "SE3_rmse", "Sim3_mean", "Sim3_rmse", "scale"))
    for path in sys.argv[2:]:
        ts, est = load_log(path)
        ok = np.isfinite(est).all(1)
        ts, est = ts[ok], est[ok]
        if len(ts) < 3:
            print("%-50s %6d  (no trajectory)" % (path.split("/")[-1][:50], len(ts)))
            continue
        idx = np.searchsorted(gt[:, 0], ts).clip(1, len(gt) - 1)
        prev = idx - 1
        idx = np.where(np.abs(gt[prev, 0] - ts) < np.abs(gt[idx, 0] - ts), prev, idx)
        good = np.abs(gt[idx, 0] - ts) < 0.02
        e, g = est[good], gt[idx[good], 1:4]
        res = []
        for sc in (False, True):
            a, s = align(e, g, sc)
            err = np.linalg.norm(a - g, axis=1)
            res += [err.mean(), np.sqrt((err ** 2).mean())]
        print("%-50s %6d %9.4f %9.4f %9.4f %9.4f %7.3f" % (path.split("/")[-1][:50], len(e), res[0], res[1], res[2], res[3], s))


if __name__ == "__main__":
    main()
