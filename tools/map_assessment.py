"""Read local evaluation-host reports without opening a ledger or launching Godot."""
from __future__ import annotations

import argparse
import json
import math
import re
import statistics
from collections import Counter
from pathlib import Path

SOLO = ("courtyard", "library", "lake", "alchemy_lab", "greenhouse", "graveyard")
MAPS = {2: SOLO, 4: ("lake", "library") + SOLO[3:]}
EXCLUDED = {"cancelled", "incomplete", "unsaved", "forfeit"}
MATCH_KEYS = {"v", "run", "number", "arena", "seats", "status", "winner", "mirror_of", "half_turn", "rounds"}
ROUND_KEYS = {"round", "winner", "time_s", "cause", "foe_m", "obstacle_m", "release_s", "hit_s",
              "hazard_pulses", "thaws", "refreezes"}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def count(x):
    return type(x) is int and x >= 0


def value(x):
    return type(x) in (int, float) and 0 <= x < 1e6 and math.isfinite(x)


def verdict(x):
    return type(x) is int and x in (-1, 0, 1)


def check_round(r, n, seats, arena):
    require(type(r) is dict and r.keys() == ROUND_KEYS, "unexpected round format")
    require(count(r["round"]) and r["round"] == n and verdict(r["winner"]), "invalid round or side")
    require(isinstance(r["cause"], str) and r["cause"] and r["cause"] not in ("forfeit", "left"),
            "missing or forfeited round")
    duration = r["time_s"]
    require(value(duration) and duration <= (90 if seats == 2 else 120) + 0.01, "invalid round duration")
    for key in ("foe_m", "obstacle_m", "release_s", "hit_s", "hazard_pulses"):
        require(type(r[key]) is list and len(r[key]) == seats, "bad seat count in " + key)
    require(all(value(x) for x in r["foe_m"]), "invalid spawn distance")
    require(all(x is None or value(x) for x in r["obstacle_m"]), "invalid obstacle distance")
    for t in r["release_s"] + r["hit_s"]:
        require(t is None or (value(t) and t <= duration + 0.001), "time outside round")
    require(all(count(x) for x in r["hazard_pulses"] + [r["thaws"], r["refreezes"]]), "invalid event count")
    require(arena == "lake" or not (r["thaws"] or r["refreezes"]), "ice outside lake")


def check_match(row, rows, paired):
    require(type(row) is dict and row.keys() == MATCH_KEYS and count(row["v"]) and row["v"] == 1,
            "expected version 1 map assessment")
    seats, arena = row["seats"], row["arena"]
    require(count(seats) and seats in MAPS and arena in MAPS[seats], "not an evaluation layout")
    require(type(row["run"]) is str and re.fullmatch("[a-f0-9]{24}", row["run"]), "missing run identifier")
    require(not rows or row["run"] == rows[0]["run"], "multiple runs in one file")
    require(count(row["number"]) and row["number"] == len(rows) + 1, "missing, duplicate or unordered record")
    rounds, winner, mirror = row["rounds"], row["winner"], row["mirror_of"]
    require(type(row["half_turn"]) is bool and type(rounds) is list, "invalid rotation or rounds")
    if row["status"] != "played":
        require(type(row["status"]) is str and row["status"] in EXCLUDED and not rounds and winner is None
                and mirror is None and not row["half_turn"], "excluded game with gameplay evidence")
        return
    require(2 <= len(rounds) <= 3 and verdict(winner), "expected a completed best-of-three")
    score = [0, 0]
    for n, r in enumerate(rounds, start=1):
        require(max(score) < 2, "round after match point")
        check_round(r, n, seats, arena)
        if r["winner"] != -1:
            score[r["winner"]] += 1
    expected = -1 if score[0] == score[1] else score.index(max(score))
    require((max(score) == 2 or len(rounds) == 3) and winner == expected, "unfinished or contradictory verdict")
    if mirror is not None:
        require(count(mirror) and 1 <= mirror <= len(rows) and mirror not in paired, "bad or reused swap")
        old = rows[mirror - 1]
        require(old["status"] == "played" and old["arena"] == arena and old["seats"] == seats,
                "swap refers to an excluded game or another layout")
        paired.update((mirror, row["number"]))
    else:
        require(not row["half_turn"], "half-turn without a swap")


def read(paths):
    """Validate whole files. Never combine half a swap with a different host run."""
    runs, all_rows = set(), []
    for path in paths:
        rows, paired = [], set()
        with path.open(encoding="utf-8") as stream:
            for i, line in enumerate(stream, start=1):
                try:
                    row = json.loads(line)
                    check_match(row, rows, paired)
                except ValueError as exc:
                    raise ValueError(f"{path}, line {i}, {exc}") from exc
                rows.append(row)
        require(rows, f"{path} is empty")
        run = rows[0]["run"]
        require(run not in runs, f"{path} duplicates a host run")
        runs.add(run)
        all_rows.extend(rows)
    return all_rows


def results(items):
    tally = Counter(row["winner"] for row in items)
    return {"A": tally[0], "B": tally[1], "draw": tally[-1]}


def first(rows, seats, key):
    # Earliest on each side, per round. Missing times are censored, never zero.
    samples = []
    for row in rows:
        times = [row[key][s] for s in seats if row[key][s] is not None]
        if times:
            samples.append(min(times))
    return {"rounds": len(samples), "median_s": round(statistics.median(samples), 3) if samples else None}


def span(rows, seats, key):
    values = [r[key][s] for r in rows for s in seats if r[key][s] is not None]
    return [min(values), max(values)] if values else None


def summarize(rows):
    output = []
    for seats, maps in MAPS.items():
        for arena in maps:
            selected = [r for r in rows if r["arena"] == arena and r["seats"] == seats]
            played = [g for g in selected if g["status"] == "played"]
            excluded = Counter(g["status"] for g in selected if g["status"] != "played")
            swaps = [g for g in played if g["mirror_of"] is not None]
            paired = {(g["run"], n) for g in swaps for n in (g["number"], g["mirror_of"])}
            games = [g for g in played if (g["run"], g["number"]) in paired]
            rounds = [r for g in played for r in g["rounds"]]
            sides = {}
            for side, slots in (("A", range(seats // 2)), ("B", range(seats // 2, seats))):
                sides[side] = {"foe_m": span(rounds, slots, "foe_m"), "obstacle_m": span(rounds, slots, "obstacle_m"),
                               "release": first(rounds, slots, "release_s"), "hit": first(rounds, slots, "hit_s"),
                               "hazard_pulses": sum(r["hazard_pulses"][s] for r in rounds for s in slots)}
            output.append({"arena": arena, "seats": seats, "played": len(played), "excluded": dict(excluded),
                           "rounds": len(rounds), "round_results": results(rounds), "results": results(played),
                           "swaps": len(swaps), "half_turns": sum(g["half_turn"] for g in swaps),
                           "paired_results": results(games), "unpaired": len(played) - len(games),
                           "sides": sides, "thaws": sum(r["thaws"] for r in rounds),
                           "refreezes": sum(r["refreezes"] for r in rounds)})
    return output


def score(tally):
    return "/".join(str(tally[k]) for k in ("A", "B", "draw"))


def report(summary):
    print("Local map observations only. No human participation or competitive approval inferred.")
    print("Results use A/B/draw. Times give median seconds and observed rounds per side.")
    for item in summary:
        size = item["seats"] // 2
        label = f"{size}v{size} {item['arena']}"
        excluded = ", ".join(f"{k} {n}" for k, n in sorted(item["excluded"].items()))
        if excluded:
            print(label, "excluded", excluded)
        if not item["played"]:
            print(label, "no completed matches")
            continue
        print(label, "games", score(item["results"]), "rounds", score(item["round_results"]),
              "swaps", item["swaps"], "exact", item["half_turns"], "paired games", score(item["paired_results"]),
              "unpaired", item["unpaired"])
        for side, data in item["sides"].items():
            timing = []
            for key in ("release", "hit"):
                sample = data[key]
                med = sample["median_s"] if sample["rounds"] else "—"
                timing.extend([key, med, f"({sample['rounds']}/{item['rounds']})"])
            print("  ", side, *timing, "foe m", data["foe_m"], "obstacle m", data["obstacle_m"],
                  "hazard pulses", data["hazard_pulses"])
        if item["arena"] == "lake":
            print("   Ice cells thawed", item["thaws"], "refrozen", item["refreezes"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("paths", nargs="+", type=Path, help="one or more complete map_assess_*.jsonl files")
    parser.add_argument("--json", action="store_true", help="write the summary as JSON to standard output")
    args = parser.parse_args()
    try:
        summary = summarize(read(args.paths))
    except (ValueError, OSError) as exc:
        parser.error(str(exc))
    if args.json:
        print(json.dumps(summary, indent=2))
    else:
        report(summary)


if __name__ == "__main__":
    main()
