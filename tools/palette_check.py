#!/usr/bin/env python3
"""Checks that the school colours (data/schools.json) stay apart for normal vision and the three colour-blindnesses
(docs/DESIGN.md, review agent 6: "צבעי האסכולות נבדלים גם בעיוורון צבעים"). CIEDE2000 between every pair, after a
Machado 2009 simulation (severity 1.0). Usage: python3 tools/palette_check.py [--mvp] [--min 20]"""
import json, math, sys, itertools, os

MACHADO = {
    "protan": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
    "deutan": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
    "tritan": [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]],
}

def hex2rgb(h):
    h = h.lstrip('#'); return [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]

def lin(c): return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def unlin(c): c = min(1, max(0, c)); return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055

def simulate(rgb, kind):
    if kind == "normal": return rgb
    m = MACHADO[kind]; l = [lin(c) for c in rgb]
    return [unlin(sum(m[r][k] * l[k] for k in range(3))) for r in range(3)]

def lab(rgb):
    r, g, b = [lin(c) for c in rgb]
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = (0.2126 * r + 0.7152 * g + 0.0722 * b)
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    f = lambda t: t ** (1 / 3) if t > 216 / 24389 else (24389 / 27 * t + 16) / 116
    return [116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))]

def de2000(a, b):
    L1, a1, b1 = a; L2, a2, b2 = b
    C1, C2 = math.hypot(a1, b1), math.hypot(a2, b2); Cb = (C1 + C2) / 2
    G = 0.5 * (1 - math.sqrt(Cb ** 7 / (Cb ** 7 + 25 ** 7)))
    a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = math.hypot(a1p, b1), math.hypot(a2p, b2)
    h1p = math.degrees(math.atan2(b1, a1p)) % 360; h2p = math.degrees(math.atan2(b2, a2p)) % 360
    dLp, dCp = L2 - L1, C2p - C1p
    dh = h2p - h1p
    if C1p * C2p == 0: dh = 0
    elif dh > 180: dh -= 360
    elif dh < -180: dh += 360
    dHp = 2 * math.sqrt(C1p * C2p) * math.sin(math.radians(dh / 2))
    Lbp, Cbp = (L1 + L2) / 2, (C1p + C2p) / 2
    if C1p * C2p == 0: hbp = h1p + h2p
    elif abs(h1p - h2p) <= 180: hbp = (h1p + h2p) / 2
    else: hbp = (h1p + h2p + 360) / 2 if h1p + h2p < 360 else (h1p + h2p - 360) / 2
    T = 1 - 0.17 * math.cos(math.radians(hbp - 30)) + 0.24 * math.cos(math.radians(2 * hbp)) + 0.32 * math.cos(math.radians(3 * hbp + 6)) - 0.20 * math.cos(math.radians(4 * hbp - 63))
    dth = 30 * math.exp(-((hbp - 275) / 25) ** 2)
    Rc = 2 * math.sqrt(Cbp ** 7 / (Cbp ** 7 + 25 ** 7))
    Sl = 1 + 0.015 * (Lbp - 50) ** 2 / math.sqrt(20 + (Lbp - 50) ** 2); Sc = 1 + 0.045 * Cbp; Sh = 1 + 0.015 * Cbp * T
    Rt = -math.sin(math.radians(2 * dth)) * Rc
    return math.sqrt((dLp / Sl) ** 2 + (dCp / Sc) ** 2 + (dHp / Sh) ** 2 + Rt * (dCp / Sc) * (dHp / Sh))

def main():
    root = os.path.join(os.path.dirname(__file__), "..")
    schools = json.load(open(os.path.join(root, "data/schools.json")))["schools"]
    mvp = "--mvp" in sys.argv
    launch = "--launch" in sys.argv
    thr = float(sys.argv[sys.argv.index("--min") + 1]) if "--min" in sys.argv else 20.0
    pick = [s for s in schools if (s.get("mvp") if mvp else (not s.get("academy") if launch else True))]
    worst_all = 1e9; bad = []
    for kind in ["normal", "protan", "deutan", "tritan"]:
        labs = {s["id"]: lab(simulate(hex2rgb(s["color"]), kind)) for s in pick}
        pairs = sorted(((de2000(labs[a], labs[b]), a, b) for a, b in itertools.combinations(labs, 2)))
        worst_all = min(worst_all, pairs[0][0])
        print(f"{kind:7s} closest: " + ", ".join(f"{a}/{b} {d:.1f}" for d, a, b in pairs[:4]))
        bad += [(kind, a, b, d) for d, a, b in pairs if d < thr]
    print(f"pairs under {thr}: {len(bad)}")
    for k, a, b, d in bad: print(f"  {k:7s} {a:12s} {b:12s} {d:5.1f}")
    sys.exit(1 if bad else 0)

main()
