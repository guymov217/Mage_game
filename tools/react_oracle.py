#!/usr/bin/env python3
"""Predicted push and tier of every creature and boss under the shared reaction layer (docs/bestiary/REACTIONS.md 2.1-2.3).

The test oracle of REACTIONS 5.1: the same formula the Creature adapter runs (KnockbackModel with the creature's own
tier_dv, take_k and mount), on the J values of docs/tech/knockback.md 2.5 (integration/2026-12-19-a grammar). The gate test
evaluates the same formula on the J of the CastEvent it drew (REACTIONS 5.1), so a grammar change moves both sides.

    python3 tools/react_oracle.py            # the markdown table of REACTIONS 4.1
    python3 tools/react_oracle.py --check    # the ladder (REACTIONS 2.2) on every row; exit 1 on a miss
    python3 tools/react_oracle.py --json     # the proposed data/creatures/react.json creature block

Until data/creatures/react.json exists (build step 1, REACTIONS 2.12), the numbers below are the proposal; once it exists
this script reads it instead and the two must agree.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REACT_JSON = os.path.join(HERE, "..", "data", "creatures", "react.json")

# knockback.* (data/tuning.json on integration/2026-12-19-a): the wizard's numbers, read, never copied into react.json.
KB = {"gain_hit": 2.0, "gain_blast": 7.0, "dv_soft": [5.5, 0.35, 7.0], "tier_ref_k": 1.15}
SCHOOL_K = {"fire": 1.15, "ice": 1.15, "water": 1.75, "earth": 1.45, "air": 2.5, "telekinesis": 2.2}

# react.* (proposed data/creatures/react.json "shared").
SHARED = {
    "take_ref": 1.12,        # a medium fire Bolt lands at 1.12 x the creature's stagger floor (REACTIONS 2.1)
    "J_ref": 31.0,           # the medium fire Bolt's J the take rule is set on (knockback.md 2.5)
    "hit_down_k": 1.4,       # a point hit knocks down from 1.4 x tier_dv[1] (the wizard's 3.5 / 2.5)
    "stagger_dv_k": 1.04,    # a stagger's push is held to 1.04 x tier_dv[1] (the wizard's 2.6 / 2.5)
    "blast_take_x": 1.5,     # a blast meets the whole face: take_k x 1.5 (never above 1)
}

# Spells of the table (knockback.md 2.5 J; Burst M: power 24, radius 2.4; d = blast centre to the body's nearest face).
SPELLS = [
    ("small fire", "fire", 12.6, None),
    ("med fire", "fire", 31.0, None),
    ("med air", "air", 24.8, None),
    ("med water", "water", 62.1, None),
    ("med earth", "earth", 86.9, None),
    ("med ice", "ice", 49.7, None),
    ("med TK", "telekinesis", 24.8, None),
    ("great ch. earth", "earth", 386.4, None),
    ("Burst M 0.5 m", "fire", 24.0, (0.5, 2.4)),
    ("Burst M 1.5 m", "fire", 24.0, (1.5, 2.4)),
]

# id: M kg, class, mount, tier_dv (None = no such tier), take_k override (None = the take rule), answers
# {school: [mult, max tier]}, max_tier, H = the body's height or longest extent (m, for the 12 m read).
# Mounts: free | hover | chain | rooted | hung [L_hit, L_c, r_g] | lever [h_hit, h_top, I] | vapour [energy, solid] | liquid.
CREATURES = {
    "glyph_moth":        {"M": 0.18, "cls": "tiny",   "mount": ["hover"], "tier_dv": [0.5, 1.5, 3.0], "answers": {"air": [3.5, 3], "telekinesis": [4.0, 3]}, "max": 3, "H": 0.37},
    "mana_leech":        {"M": 0.7,  "cls": "tiny",   "mount": ["free"],  "tier_dv": [1.5, 3.75, 6.0], "answers": {"air": [3.0, 3]}, "max": 3, "H": 0.40},
    "ink_drops (one)":   {"M": 1.2,  "cls": "small",  "mount": ["liquid"], "tier_dv": [1.0, 2.5, 5.0], "answers": {"air": [3.0, 3]}, "max": 3, "H": 0.24},
    "ink_drops (great)": {"M": 7.2,  "cls": "small",  "mount": ["liquid"], "tier_dv": [1.0, 2.5, 5.0], "answers": {"air": [3.0, 3]}, "max": 3, "H": 0.45},
    "foldling":          {"M": 1.8,  "cls": "small",  "mount": ["hover"], "tier_dv": [1.0, 2.5, 5.0], "answers": {"air": [3.0, 3]}, "max": 3, "H": 1.4},
    "star_grain":        {"M": 2.0,  "cls": "small",  "mount": ["hover"], "tier_dv": [1.0, 2.5, 5.0], "answers": {"telekinesis": [3.0, 3]}, "max": 3, "H": 0.94},
    "wandering_echo":    {"M": 3.0,  "cls": "small",  "mount": ["hover"], "tier_dv": [1.5, 3.75, 6.5], "answers": {"air": [3.0, 3]}, "max": 3, "H": 1.5},
    "great moth (bearer)": {"M": 2.5, "cls": "small", "mount": ["hover"], "tier_dv": [1.0, 2.5, 5.0], "answers": {"air": [3.0, 3], "telekinesis": [3.0, 3]}, "max": 3, "H": 0.9},
    "lantern_eater":     {"M": 16.0, "cls": "medium", "mount": ["free"],  "tier_dv": [1.0, 2.5, 5.0], "answers": {"air": [1.6, 2]}, "max": 3, "H": 1.7},
    "rune_snake":        {"M": 21.0, "cls": "medium", "mount": ["chain"], "tier_dv": [1.0, 2.5, 5.0], "answers": {}, "max": 3, "H": 3.0},
    "alchemy_toad":      {"M": 31.0, "cls": "medium", "mount": ["free"],  "tier_dv": [1.0, 2.5, 5.0], "answers": {"air": [1.6, 2]}, "max": 3, "H": 1.4},
    "root_lurker":       {"M": 36.0, "cls": "medium", "mount": ["rooted"], "tier_dv": [1.2, 3.0, None], "answers": {}, "max": 2, "H": 2.0},
    "mirror_shard":      {"M": 138.2, "cls": "large", "mount": ["free"],  "tier_dv": [0.6, 2.0, 4.5], "answers": {}, "max": 3, "H": 1.3},
    "living_bell":       {"M": 542.0, "cls": "huge",  "mount": ["hung", 1.6, 1.1, 0.55], "tier_dv": [0.5, 1.5, None], "answers": {}, "max": 2, "H": 1.8},
    # bosses
    "pot_heart":         {"M": 1800.0, "cls": "huge", "mount": ["lever", 4.0, 6.0, 62500.0], "tier_dv": [0.25, 0.8, 2.0], "answers": {}, "max": 2, "H": 6.75, "boss": True},
    "devouring_cloud":   {"M": 135.0, "cls": "large", "mount": ["vapour", 0.5, 0.35], "tier_dv": [1.5, 3.5, 6.0], "answers": {}, "max": 3, "H": 8.0, "boss": True},
    "open_tome":         {"M": 640.0, "cls": "huge",  "mount": ["hover"], "tier_dv": [0.8, 2.0, 4.0], "answers": {}, "max": 2, "H": 6.0, "boss": True},
    "ink_whale":         {"M": 1600.0, "cls": "huge", "mount": ["liquid"], "tier_dv": [0.3, 0.9, 2.0], "answers": {}, "max": 2, "H": 9.0, "boss": True},
    "moth_mother (lantern)": {"M": 65.0, "cls": "large", "mount": ["hung", 1.2, 1.2, 0.4], "take": 1.0, "tier_dv": [1.2, 3.0, 6.0], "answers": {}, "max": 2, "H": 2.3, "boss": True},
    "mirror_double":     {"M": 65.0, "cls": "medium", "mount": ["free"], "tier_dv": [1.0, 2.5, 5.0], "answers": {}, "max": 3, "H": 1.9, "boss": True},
    "forgotten_lecturer": {"M": 40.0, "cls": "medium", "mount": ["hover"], "tier_dv": [1.0, 2.5, 5.0], "answers": {}, "max": 3, "H": 2.2, "boss": True},
}

TIERS = ["rock", "stagger", "knockdown", "fly"]

# Boss phases that resist (REACTIONS 2.7.6): the phase multiplies tier_dv[0] and [1] (tier_dv[2] held under the soft cap's
# 7.0 at 6.8). The absolute rule: a great charged earth Bolt still reaches stagger in every phase.
PHASES = {
    "pot_heart": {"rooted": 1.25, "thirst": 0.5, "bare_heart": 1.0},
    "devouring_cloud": {"feeding": 1.0, "storm": 1.25},
    "open_tome": {"reading": 1.0, "jammed": 0.5, "closed": 1.5},
    "ink_whale": {"surfaced": 1.0, "submerged": 1.5, "spyhop": 0.75},
    "moth_mother (lantern)": {"hanging": 1.0, "blaze": 1.25, "grounded": 0.75},
    "mirror_double": {"copy": 1.0, "mirror_law": 1.5},
    "forgotten_lecturer": {"lesson": 1.0, "examination": 1.25},
}


def soft(a):
    s = KB["dv_soft"]
    return min(s[2], s[0] + (a - s[0]) * s[1]) if a > s[0] else a


def tier_of(dv, t, point):
    if dv < t[0]:
        return 0
    if dv < (SHARED["hit_down_k"] * t[1] if point else t[1]):
        return 1
    if t[2] is None or dv < t[2]:
        return 2
    return 3


def tier_for(raw, k, t, point):
    """KnockbackModel.tier_for with the creature's tiers: the fire-reference tier, lifted at most one step, never 1 -> 2."""
    base = tier_of(soft(raw * min(1.0, KB["tier_ref_k"] / k)), t, point)
    full = tier_of(soft(raw), t, point)
    return base if full <= base or base == 1 else base + 1


def take_of(c):
    if c.get("take") is not None:
        return c["take"]
    return min(1.0, SHARED["take_ref"] * c["tier_dv"][0] * c["M"] / (KB["gain_hit"] * SHARED["J_ref"] * KB["tier_ref_k"]))


def conv_of(c, point):
    """m/s of the tier point per N s of push, by mount (REACTIONS 2.1.3)."""
    m = c["mount"]
    if m[0] == "hung":
        L_hit, L_c, r_g = m[1], m[2], m[3]
        if not point:
            L_hit = L_c
        return L_hit * L_c / (c["M"] * (L_c * L_c + r_g * r_g))
    if m[0] == "lever":
        h, top, inertia = m[1], m[2], m[3]
        if not point:
            h = 1.0   # a blast at the floor pushes low on the trunk
        return h * top / inertia
    return 1.0 / c["M"]


def predict(c, school, J, blast):
    k = SCHOOL_K[school]
    take = take_of(c)
    if c["mount"][0] == "vapour":
        take = c["mount"][2] if school in ("earth", "ice") else c["mount"][1]
    point = blast is None
    if point:
        P = KB["gain_hit"] * J * take * k
    else:
        d, r = blast
        P = KB["gain_blast"] * J * k * max(0.0, 1.0 - d / r) * min(1.0, take * SHARED["blast_take_x"])
    raw = P * conv_of(c, point)
    t = c["tier_dv"]
    if school in c["answers"] and point:
        mult, mx = c["answers"][school]
        dv = soft(raw * mult)
        tier = min(mx, tier_of(dv, t, False))
    else:
        tier = tier_for(raw, k, t, point)
        dv = soft(raw)
        if tier == 1:
            dv = min(dv, SHARED["stagger_dv_k"] * t[1])
    tier = min(tier, c["max"])
    return dv, tier, take


def check(cid, c, rows):
    """The ladder of REACTIONS 2.2. Returns the misses."""
    miss = []
    T = {name: (dv, tier) for (name, _, _, _), (dv, tier) in zip(SPELLS, rows)}
    big = c["cls"] in ("large", "huge")
    if T["small fire"][1] != 0:
        miss.append("small fire is not a rock")
    want = 0 if big else 1
    if T["med fire"][1] != want:
        miss.append("medium fire is %s, want %s" % (TIERS[T["med fire"][1]], TIERS[want]))
    for name, school, _, blast in SPELLS:
        if name.startswith("med ") and school not in c["answers"] and T[name][1] > 1:
            miss.append("%s above stagger (not a named answer)" % name)
    if T["great ch. earth"][1] < 1:
        miss.append("great charged earth below stagger")
    if not big and not c.get("boss") and c["max"] == 3 and c["mount"][0] in ("free", "hover", "liquid", "chain") and T["great ch. earth"][1] != 3:
        miss.append("great charged earth does not throw a free small body")
    if not big and c["mount"][0] in ("free", "hover", "liquid", "chain", "rooted") and T["Burst M 0.5 m"][1] < 2 and cid != "mirror_double":
        miss.append("Burst M at 0.5 m below knockdown")
    return miss


def table():
    rows = {}
    for cid, c in CREATURES.items():
        rows[cid] = [predict(c, s, J, b)[:2] for (_, s, J, b) in SPELLS]
    return rows


def main():
    rows = table()
    if "--json" in sys.argv:
        out = {cid: {"M": c["M"], "class": c["cls"], "mount": c["mount"], "tier_dv": c["tier_dv"], "take_k": round(take_of(c), 4),
                     "answers": c["answers"], "max_tier": TIERS[c["max"]], "H_m": c["H"]} for cid, c in CREATURES.items()}
        print(json.dumps({"shared": SHARED, "creatures": out}, indent=1))
        return 0
    if "--check" in sys.argv:
        bad = 0
        for cid, c in CREATURES.items():
            for m in check(cid, c, rows[cid]):
                print("%s: %s" % (cid, m))
                bad += 1
        for cid, ph in PHASES.items():
            c = CREATURES[cid]
            for name, x in ph.items():
                cc = dict(c)
                t = c["tier_dv"]
                cc["tier_dv"] = [t[0] * x, t[1] * x, None if t[2] is None else min(6.8, t[2] * x)]
                dv, tier, _ = predict(cc, "earth", 386.4, None)
                print("phase %s / %s x%g: great charged earth %.2f %s" % (cid, name, x, dv, TIERS[tier]))
                if tier < 1:
                    print("%s %s: great charged earth below stagger" % (cid, name))
                    bad += 1
        print("ladder misses: %d" % bad)
        return 1 if bad else 0
    print("| creature | M kg | mount | take_k | tier_dv | " + " | ".join(s[0] for s in SPELLS) + " |")
    print("| --- " * (5 + len(SPELLS)) + "|")
    for cid, c in CREATURES.items():
        tv = "/".join("-" if x is None else ("%g" % x) for x in c["tier_dv"])
        cells = []
        for (name, school, _, _), (dv, tier) in zip(SPELLS, rows[cid]):
            mark = "**" if school in c["answers"] and not name.startswith("Burst") else ""
            cells.append("%s%.2f %s%s" % (mark, dv, TIERS[tier][:4] if tier != 2 else "down", mark))
        print("| %s | %g | %s | %.4f | %s | %s |" % (cid, c["M"], c["mount"][0], take_of(c), tv, " | ".join(cells)))
    return 0


if __name__ == "__main__":
    if os.path.exists(REACT_JSON):
        with open(REACT_JSON) as f:
            data = json.load(f)
        SHARED.update(data.get("shared", {}))
    sys.exit(main())
