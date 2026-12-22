"""Compare two fixed Bolt recipes on shared seeds in one archived lab run. Read only."""
import argparse
import json
from pathlib import Path
from statistics import median
import sys

import ink_balance as ib


def load_archive(archive, cases):
    """Apply the runner's archived-review rules without changing its fingerprint or outputs."""
    meta = ib.read(archive / "manifest.json")
    current = ib.manifest(ib.ROOT, meta["tier"])
    ib.require(isinstance(meta.get("source"), str) and meta["source"]
               and meta == {**current, "source": meta["source"]}, "incompatible archive rules or format")
    plan = ib.catalogue(ib.ROOT)
    groups = {case: {} for case in cases}
    engine = None
    for path in (archive / "rows").glob("*.json"):
        case = int(path.stem.partition("-")[0])
        if case not in groups:
            continue
        row = ib.read(path)
        seed = row["seed"]
        ib.require(path.name == ib.row_name(case, seed) and row["source"] == meta["source"]
                   and seed not in groups[case], f"unexpected or stale receipt {path}")
        ib.validate(row, case, seed, plan[case], meta)
        engine = engine or row["engine"]
        ib.require(row["engine"] == engine, f"mixed engines at {path}")
        groups[case][seed] = row
    ib.require(engine, "no selected rounds in rows/ (use the original archive, not a summary)")
    return {**meta, "engine": engine}, groups


def distribution(values):
    return {"n": len(values), "median": median(values) if values else None}


def cadence(bills):
    # One median per round so a fast, high-volume seed cannot dominate.
    # The bow offset cancels within one clock.
    for clock in ("round_s", "at"):
        times = [b["release"].get(clock) for b in bills]
        if len(times) >= 2 and all(map(ib.timestamp, times)):
            times.sort()
            return median(b - a for a, b in zip(times, times[1:]))
    return None


def split(row, count):
    """Take the first count clean launches, not the first count bills or contacts."""
    bills = [b for b in row["bills"] if "release" in b]
    if row["unlinked"]:
        return None
    if 0 < count < len(bills):
        # Both clocks preserve order within a round. Do not break ties by payment order.
        for clock in ("round_s", "at"):
            times = [b["release"].get(clock) for b in bills]
            if all(map(ib.timestamp, times)):
                bills.sort(key=lambda b: b["release"][clock])
                if bills[count - 1]["release"][clock] < bills[count]["release"][clock]:
                    break
        else:
            return None
    return bills[:count], bills[count:]


def contacts(bills):
    direct = sum(b.get("contact", {}).get("target", False) for b in bills)
    blocked = sum(b.get("contact", {}).get("guarded", False) for b in bills)
    return {"shots": len(bills), "direct": direct, "blocked": blocked,
            "no_contact_record": sum("contact" not in b for b in bills),
            "direct_rate": direct / len(bills) if bills else None}


def side(rows, first, extra):
    stats = ib.summarize(rows)
    keep = ("rounds", "wins", "ties", "losses", "timeouts", "draws", "cancelled", "cancel_reasons",
            "cancels_missing_reasons", "refusals", "other_paid", "exact", "direct", "foe_releases")
    return {"order": rows[0]["order"] if rows else None, **{k: stats[k] for k in keep},
            "equal_shots": contacts(first), "extra_shots": contacts(extra),
            "screen": stats["status"]}


def compare(case_rows, reference_rows):
    shared = sorted(case_rows.keys() & reference_rows.keys())
    pairs = [(case_rows[s], reference_rows[s]) for s in shared]
    first, extra = [[], []], [[], []]
    skipped, no_common, gaps, review = [], [], [], []
    delay = {"round_s": [], "at": []}
    margins, self_loss, foe_loss = [], [], []
    for a, b in pairs:
        for key, values in delay.items():
            x, y = ib.first_release(a, key), ib.first_release(b, key)
            if x is not None and y is not None:
                values.append(x - y)
        n = min(a["exact"], b["exact"])
        cuts = [split(row, n) for row in (a, b)]
        if None in cuts:
            skipped.append(a["seed"])
        else:
            if not n:
                no_common.append(a["seed"])
            for i, (head, tail) in enumerate(cuts):
                first[i].extend(head)
                extra[i].extend(tail)
            x, y = cadence(cuts[0][0]), cadence(cuts[1][0])
            if x is not None and y is not None:
                gaps.append(x - y)
        # Only compare material at the same end condition, never early knockouts.
        if all(r["cause"] in ("time", "draw") for r in (a, b)):
            self_loss.append(a["voxels_lost"][0] - b["voxels_lost"][0])
            foe_loss.append(a["voxels_lost"][1] - b["voxels_lost"][1])
            margins.append(foe_loss[-1] - self_loss[-1])
            if a["winner"] == 1 and b["winner"] == 0 and a["direct"] >= b["direct"] > 0 \
                    and not (a["unlinked"] or b["unlinked"]):
                review.append(a["seed"])
    left, right = [side([pair[i] for pair in pairs], first[i], extra[i]) for i in range(2)]
    screens = (left["screen"], right["screen"])
    status = next((s for s in ("check_cost", "untested", "inconclusive_small", "inconclusive_exposure")
                   if s in screens), "descriptive")
    exposed = len(shared) - len(skipped) - len(no_common)
    if status == "descriptive" and exposed < 0.8 * len(shared):
        status = "inconclusive_exposure"
    return {"shared_seeds": shared, "case_only": sorted(case_rows.keys() - reference_rows.keys()),
            "reference_only": sorted(reference_rows.keys() - case_rows.keys()),
            "status": status, "case": left, "reference": right, "equal_shot_rounds": exposed,
            "unresolved_shot_seeds": skipped, "no_common_shot_seeds": no_common,
            "first_exact_fight_delta_s": distribution(delay["round_s"]),
            "first_exact_caster_delta_s": distribution(delay["at"]),
            "equal_shot_median_gap_delta_s": distribution(gaps),
            "paired_timeouts": {"margin_delta": distribution(margins),
                                "self_voxels_lost_delta": distribution(self_loss),
                                "foe_voxels_lost_delta": distribution(foe_loss),
                                "lost_with_at_least_as_many_direct_as_reference_win": review}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--review", required=True, type=Path, help="archive containing manifest.json and rows/")
    parser.add_argument("--reference", type=int, default=1, help="reference case (default 1, single Fire)")
    parser.add_argument("--cases", default="174,179,314", help="target case numbers or ranges")
    args = parser.parse_args()
    targets = ib.selection(args.cases, ib.TOTAL)
    ib.require(1 <= args.reference <= ib.TOTAL and args.reference not in targets,
               "choose a distinct reference case from 1 to 812")
    meta, groups = load_archive(args.review, [args.reference, *targets])
    results = {k: compare(groups[k], groups[args.reference]) for k in targets}
    report = {**meta, "reference_case": args.reference, "delta": "case minus reference",
              "minimum_rounds": ib.MIN_ROUNDS, "comparisons": results}
    print(json.dumps(report, indent=2, allow_nan=False))
    return int(any(r["status"] == "check_cost" for r in results.values()))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, OSError, KeyError, TypeError) as error:
        sys.exit(f"ink_balance_pairs: {error}")
