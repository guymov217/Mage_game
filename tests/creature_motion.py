"""Reads what creature_motion.gd wrote: how far each cell strays from a body that only turns and shifts as one piece."""
import json, sys
import numpy as np
rows = []
for f in sys.argv[1:]:
    for line in open(f):
        try:
            r = json.loads(line)
        except ValueError:      # (a run that was stopped while it wrote)
            continue
        P = np.array([[np.nan if x is None else x for x in fr["p"]] for fr in r["frames"]], float).reshape(len(r["frames"]), -1, 3)
        if len(P) < 10:
            continue
        ok = ~np.isnan(P).any(axis=(0, 2))
        P = P[:, ok]
        names = np.array(r["names"])[ok]
        rest = P.mean(axis=0)
        for _ in range(3):
            Q = np.empty_like(P)
            for i, p in enumerate(P):          # each frame laid on the mean body: turn, shift and one size taken out
                a, b = p - p.mean(0), rest - rest.mean(0)
                U, S, Vt = np.linalg.svd(a.T @ b)
                D = np.diag([1, 1, np.sign(np.linalg.det(U @ Vt))])
                Q[i] = (a @ (U @ D @ Vt)) * ((S * np.diag(D)).sum() / (a * a).sum()) + rest.mean(0)
            rest = Q.mean(axis=0)
        size = max(r["size"])
        off = np.linalg.norm(Q - rest, axis=2)
        cell = np.sqrt((off ** 2).mean(0)) / size * 100
        still = {n: round(float((names == n).mean() * 100)) for n in set(names) if cell[names == n].mean() < 0.6}
        rows.append((np.sqrt((off ** 2).mean()) / size * 100, np.median(cell), (cell < 0.6).mean() * 100, r, still))
print("%-20s %5s %6s %7s %6s  %s" % ("model", "boss", "bend%", "median%", "stiff%", "parts that never bend (share of the body)"))
for bend, med, stiff, r, still in sorted(rows, key=lambda x: x[2], reverse=True):
    print("%-20s %5s %6.2f %7.2f %5.0f%%  %s" % (r["model"], "boss" if r["boss"] else "", bend, med, stiff,
          ", ".join("%s %d%%" % kv for kv in sorted(still.items(), key=lambda kv: -kv[1])[:5])))
