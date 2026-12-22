"""Repeat real, local Ordan laboratory rounds. No network, player saves or formulas for wins."""
import argparse
import csv
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict

ROOT = Path(__file__).resolve().parents[1]
TOTAL = 812
MIN_ROUNDS = 20
LIMIT = 0.60
PREFIX = "ORDAN_INK_BALANCE "
PROFILE = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME",
           "HOME", "TEMP", "TMP", "TMPDIR")


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def write(path, data):
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, indent=2, sort_keys=True, allow_nan=False) + "\n", encoding="utf-8")
    tmp.replace(path)


def catalogue(root):
    entries = read(root / "data/schools.json")["schools"]
    require(len(entries) == len({r["id"] for r in entries}) == len({r["symbol"] for r in entries}) == 28,
            "expected 28 distinct schools and glyphs")
    items = [[x] for x in entries] + [[x, y] for x in entries for y in entries]
    matrix = read(root / "data/interactions.json")["matrix"]
    require(len(matrix) == 784 and {(r["subject"], r["payload"]) for r in matrix}
            == {(x["id"], y["id"]) for x in entries for y in entries}, "incomplete ordered matrix")
    return {i: {"order": [x["id"] for x in pair], "symbols": [x["symbol"] for x in pair],
                "route": ("lab" if not all(x["mvp"] for x in pair)
                          else "mix" if len(pair) == 2 else "standard")}
            for i, pair in enumerate(items, 1)}


def selection(expr, ceiling):
    result = []
    for part in expr.split(","):
        start, _, end = part.partition("-")
        a, b = int(start), int(end) if "-" in part else int(start)
        require(1 <= a <= b <= ceiling and b - a < 10000, f"invalid range {part}")
        result.extend(range(a, b + 1))
    require(len(result) == len(set(result)) and len(result) <= 10000,
            "use up to 10000 distinct numbers per invocation")
    return result


def fingerprint(root):
    source = hashlib.sha256()
    files = [root / f for f in (
        "project.godot", "tools/ink_balance.py", "tests/ink_balance.gd", "tests/ink_balance_kit.gd",
        "tests/duel_c_kit.gd", "tests/test_school_picker.gd")]
    for folder, pattern in (("scripts", "*.gd"), ("data", "*.json")):
        files.extend(sorted((root / folder).rglob(pattern)))
    for path in files:
        source.update(path.relative_to(root).as_posix().encode())
        source.update(hashlib.sha256(path.read_bytes()).digest())
    return source.hexdigest()


def manifest(root, tier):
    require(not (root / "override.cfg").exists(), "remove project overrides before running a baseline")
    tune = read(root / "data/tuning.json")
    require(1 <= tier <= tune["bot.levels"]["value"], "invalid tier")
    return {"format": 1, "source": fingerprint(root), "tier": tier, "hz": 120,
            "seconds": tune["party.round_s"]["value"], "final_at": tune["party.final_test_at_s"]["value"]}


def parse(log):
    lines = log.splitlines()
    require(not any("ERROR:" in s or "SCRIPT ERROR" in s for s in lines), "engine reported an error")
    payload = [s[len(PREFIX):] for s in lines if s.startswith(PREFIX)]
    require(len(payload) == 1, "expected one complete engine receipt")
    return json.loads(payload[0])


def validate(row, case, seed, recipe, meta):
    require(row["case"] == case and row["seed"] == seed and type(seed) is int and 0 < seed <= 2147483647,
            "wrong case or seed")
    require(row["complete"] is True and row["lab"] is True and row["smoke"] is False
            and row["bowed"] == [True, True] and row["engine"]
            and 0 < row["elapsed"] <= row["seconds"] + 0.02 and row["winner"] in (-1, 0, 1)
            and row["cause"] and row["cause"] != "forfeit", "not a full lab round")
    require(all(row[key] == meta[key] for key in ("seconds", "final_at", "hz", "tier")),
            "unexpected rule set or tier")
    require(all(row[key] == recipe[key] for key in ("order", "symbols")), "wrong recipe")
    for name in ("issued", "hits_taken", "guard_attempts", "dodges", "down_s", "longest_down_s", "voxels_lost"):
        require(len(row[name]) == 2 and all(math.isfinite(x) and x >= 0 for x in row[name]), f"invalid {name}")
    for name in ("draws", "cancelled", "fizzles", "refusals", "exact", "unlinked", "paid_events"):
        require(type(row[name]) is int and row[name] >= 0, f"invalid {name}")
    bills = row["bills"]
    launched = [b["release"] for b in bills if "release" in b]
    require(row["exact"] == len(launched) <= row["issued"][0] and
            len(bills) + sum(row["other_paid"].values()) == row["paid_events"], "missing cast receipts")
    require(all(r["route"] == recipe["route"] for r in launched), "substituted projectile")
    linked = {r["id"] for r in launched if r["id"] >= 0}
    require(len(linked) + row["unlinked"] == row["exact"], "body count mismatch")
    contacts = [b["contact"] for b in bills if "contact" in b]
    require(all(b.get("release", {}).get("id") in linked for b in bills if "contact" in b)
            and all(not (c["target"] and c["guarded"]) for c in contacts)
            and sum(c["target"] for c in contacts) == row["direct"]
            and sum(c["guarded"] for c in contacts) == row["blocked"], "inconsistent contact attribution")


def bill_ok(b):
    checks = (("expected_mana", "quoted_mana"), ("expected_debt", "quoted_debt"),
              ("expected_debt", "debt"), ("expected_paid", "paid"), ("expected_focus", "focus"))
    return b["ok"] is True and b["paid"] + b["debt"] > 0 and all(
        min(b[x], b[y]) >= -0.001 and abs(b[x] - b[y]) <= 0.001 for x, y in checks)


def adjusted_tail(n, wins):
    # Fixed-sample, one-sided binomial screening reference, with 812 comparisons.
    if n < MIN_ROUNDS or wins / n <= LIMIT:
        return None
    terms = (math.exp(math.lgamma(n + 1) - math.lgamma(k + 1) - math.lgamma(n - k + 1)
                      + k * math.log(LIMIT) + (n - k) * math.log1p(-LIMIT)) for k in range(wins, n + 1))
    return min(1.0, TOTAL * math.fsum(terms))


def summarize(rows):
    n = len(rows)
    wins = sum(r["winner"] == 0 for r in rows)
    losses = sum(r["winner"] == 1 for r in rows)
    rate = wins / n if n else None
    high = bool(n and rate > LIMIT)
    tail = adjusted_tail(n, wins)
    linked = sum(r["exact"] > r["unlinked"] for r in rows)
    opposition = sum(r["issued"][1] > 0 for r in rows)
    direct = sum(r["direct"] > 0 for r in rows)
    bills = [b for r in rows for b in r["bills"]]
    bad = sum(not bill_ok(b) for b in bills)
    pools = sum(not abs(r["total_debt"] - r["pool_debt"]) <= 0.001 for r in rows)
    unlinked = sum(r["unlinked"] for r in rows)
    if not n:
        status = "untested"
    elif bad or pools:
        status = "check_cost"
    elif n < MIN_ROUNDS:
        status = "inconclusive_small"
    elif unlinked or min(linked, opposition) < 0.8 * n or direct < 0.2 * n:
        status = "inconclusive_exposure"
    elif high:
        status = "priority_high" if tail <= 0.05 else "review_high"
    else:
        status = "no_high_signal"
    counts = {k: sum(r[k] for r in rows) for k in ("draws", "cancelled", "fizzles", "refusals", "paid_events",
                                                    "exact", "unlinked", "direct", "blocked")}
    return {"status": status, "rounds": n, "wins": wins, "losses": losses, "ties": n - wins - losses,
            "win_rate": rate, "raw_over_60": high, "tail_x812": tail, "linked_rounds": linked,
            "opposed_rounds": opposition, "direct_rounds": direct, **counts,
            "other_paid": counts["paid_events"] - len(bills), "exact_paid": len(bills),
            "unfired_paid": len(bills) - counts["exact"], "foe_releases": sum(r["issued"][1] for r in rows),
            "foe_ward_attempts": sum(r["guard_attempts"][1] for r in rows),
            "auto": sum(bool(b.get("release", {}).get("auto")) for b in bills),
            "mana_paid": sum(b["paid"] for b in bills), "blood_debt": sum(b["debt"] for b in bills),
            "bad_bills": bad, "bad_pools": pools, "foe_down_s": sum(r["down_s"][1] for r in rows),
            "foe_longest_down_s": max((r["longest_down_s"][1] for r in rows), default=None),
            "timeouts": sum(r["cause"] in ("time", "draw") for r in rows),
            "round_s_mean": sum(r["elapsed"] for r in rows) / n if n else None,
            "seeds": ",".join(str(r["seed"]) for r in sorted(rows, key=lambda r: r["seed"]))}


def row_name(case, seed):
    return f"{case:03}-{seed}.json"


def review(out, plan, meta):
    paths = defaultdict(list)
    rows = []
    engine = None
    for path in (out / "rows").glob("*.json"):
        case = int(path.stem.partition("-")[0])
        require(case in plan, f"unknown case {path}")
        paths[case].append(path)
    for case, recipe in plan.items():
        group = []
        for path in paths[case]:
            row = read(path)
            seed = row["seed"]
            require(path.name == row_name(case, seed) and row["source"] == meta["source"],
                    f"unexpected filename or stale row {path}")
            validate(row, case, seed, recipe, meta)
            engine = engine or row["engine"]
            require(row["engine"] == engine, f"mixed engines at {path}")
            group.append(row)
        rows.append({"case": case, "order": ">".join(recipe["order"]), "route": recipe["route"],
                     **summarize(group)})
    return rows, engine


def publish(out, rows, engine, meta):
    summary = {**meta, "engine": engine, "rounds": sum(r["rounds"] for r in rows),
               "singles_tested": sum(bool(r["rounds"]) for r in rows[:28]),
               "pairs_tested": sum(bool(r["rounds"]) for r in rows[28:]),
               "statuses": Counter(r["status"] for r in rows),
               "priority_cases": [r["case"] for r in rows if r["status"] == "priority_high"],
               "check_cost": [r["case"] for r in rows if r["status"] == "check_cost"],
               "raw_over_60": [r["case"] for r in rows if r["raw_over_60"]],
               "minimum": MIN_ROUNDS, "policy": "seat 0 fixed Bolt vs same-tier normal bot, courtyard"}
    with (out / "matrix.tmp").open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]), delimiter="\t")
        writer.writeheader()
        writer.writerows(rows)
    (out / "matrix.tmp").replace(out / "matrix.tsv")
    write(out / "summary.json", summary)
    print(json.dumps(summary, indent=2))
    return 1 if summary["check_cost"] else 0


def run_one(out, godot, case, seed, tier, timeout):
    cmd = [godot, "--headless", "--single-threaded-scene", "--fixed-fps", "120", "--path", str(ROOT),
           "--", "--probe", "ink_balance", str(case), str(seed), str(tier)]
    env = {k: v for k, v in os.environ.items() if not k.startswith("ORDAN_")}
    env["ORDAN_QA_CAPTURE"] = "script"
    with tempfile.TemporaryDirectory(prefix="profile-", dir=out) as profile:
        env.update(dict.fromkeys(PROFILE, profile))
        with tempfile.NamedTemporaryFile(dir=out / "logs", prefix=f"{case:03}-{seed}-",
                                         suffix=".log", delete=False) as log:
            print(f"case {case} seed {seed} tier {tier} -> {log.name}", flush=True)
            subprocess.run(cmd, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=timeout,
                           check=True, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        return parse(Path(log.name).read_text(encoding="utf-8", errors="replace"))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    paths = p.add_mutually_exclusive_group(required=True)
    paths.add_argument("--out", type=Path, help="new or matching local run directory outside the game")
    paths.add_argument("--review", type=Path, help="revalidate existing evidence without starting Godot")
    group = p.add_mutually_exclusive_group()
    group.add_argument("--cases", help="e.g. 1,28-29,174,179")
    group.add_argument("--all", action="store_true", help="28 singles and every ordered pair")
    p.add_argument("--seeds", default="1", help="e.g. 1-20 or 17,41")
    p.add_argument("--budget", type=int, help="stop after this many NEW rounds")
    p.add_argument("--tier", type=int, choices=range(1, 6))
    p.add_argument("--timeout", type=int, default=180, help="per-round real time limit, seconds")
    p.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    args = p.parse_args()
    out = (args.out or args.review).resolve()
    require(not out.is_relative_to(ROOT), "keep evidence outside the game tree")
    plan = catalogue(ROOT)
    metadata = out / "manifest.json"
    if args.review:
        require(not (args.cases or args.all or args.budget or args.tier), "review covers the entire folder")
        old = read(metadata)
        meta = manifest(ROOT, old["tier"])
        require(meta == old, "source changed, use the exact checkout for this run")
    else:
        require(args.cases or args.all, "choose --cases or --all explicitly")
        cases = list(plan) if args.all else selection(args.cases, TOTAL)
        seeds = selection(args.seeds, 2147483647)
        require(args.timeout > 0 and (args.budget is None or args.budget > 0), "non-positive budget/timeout")
        meta = manifest(ROOT, args.tier or 3)
        if metadata.exists():
            require(read(metadata) == meta, "source or tier changed, use a new directory")
        else:
            out.mkdir(parents=True, exist_ok=True)
            require(not any(out.iterdir()), "expected an empty directory or a matching manifest")
            write(metadata, meta)
        for folder in ("rows", "logs"):
            (out / folder).mkdir(exist_ok=True)
    rows, engine = review(out, plan, meta)
    if not args.review:
        # One seed across the requested recipes before the next seed.
        jobs = ((case, sd) for sd in seeds for case in cases if not (out / "rows" / row_name(case, sd)).exists())
        for j, (case, sd) in enumerate(jobs):
            if args.budget and j >= args.budget:
                break
            row = run_one(out, args.godot, case, sd, meta["tier"], args.timeout)
            validate(row, case, sd, plan[case], meta)
            require(engine is None or engine == row["engine"], "different Godot build, use a new directory")
            require(meta == manifest(ROOT, meta["tier"]), "sources changed during a round, discarded it")
            row["source"] = meta["source"]
            engine = row["engine"]
            write(out / "rows" / row_name(case, sd), row)
        rows, engine = review(out, plan, meta)
    return publish(out, rows, engine, meta)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, OSError, KeyError, TypeError, subprocess.SubprocessError) as error:
        sys.exit(f"ink_balance: {error}")
