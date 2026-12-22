"""Summarize local gameplay receipts. No network, account or save access."""

import argparse
from collections import Counter, defaultdict
import json
from pathlib import Path
import re

CHAPTERS = (0, 4, 7, 11, 16, 21, 25, 30, 34)
MODES = ("story", "trial", "expert", "visitors", "seminar", "lesson", "practice", "spell_practice", "duel", "ranked",
         "party", "teams", "open_arena", "coop", "doubles", "cup", "school_lab",
         "rector", "rector_rematch")
ARENAS = ("courtyard", "library", "lake", "alchemy_lab", "greenhouse", "graveyard", "bell_market",
          "observatory", "atlas_hall", "ink_vault", "moth_hall", "mirror_hall", "lecture_hall", "great_hall")
ACTIONS = ("draw", "ward", "dodge", "fizzle", "refused", "cancel", "unmatched")
SPELLS = ("release", "echo", "backfire", "crumble")
SCREEN_ENTRIES = ("boot", "first_run", "title", "maker", "hub", "grimoire", "demo")
SCREENS = ("language", "title", "maker", "hub", "grimoire")
SOURCES = ("declared_person", "declared_agent", "automation")
OUTCOMES = ("won", "lost", "draw", "forfeit", "left")
MANUAL = ("independent participants", "human or agent identity", "readability", "visual quality",
          "audio", "difficulty", "fairness", "fun", "comfort", "network quality between computers")


def catalogue(project):
    def load(name, key):
        path = project / "data" / (name + ".json")
        return json.loads(path.read_text("utf-8"))[key]
    schools = load("schools", "schools")
    endings = load("endings", "endings")
    return {
        "schools": {item["id"] for item in schools},
        "forms": {item["id"] for item in endings},
        "academy_tags": {item["id"] for item in schools if item.get("academy")},
        "designed_tags": {item["id"] for item in endings if item.get("status") == "designed"},
        "orders": {item["subject"] + ">" + item["payload"] for item in load("interactions", "matrix")},
    }


def require(test):
    if not test:
        raise ValueError("unrecognized or inconsistent gameplay evidence")


def number(value, low, high):
    require(type(value) is int and low <= value <= high)
    return value


def read_session(path, catalog):
    require(path.is_file() and not path.is_symlink() and path.stat().st_size <= 32 * 1024 * 1024)
    with path.open(encoding="utf-8") as source:
        rows = []
        for line in source:
            require(len(line) < 4096)
            if not line.endswith("\n"):
                break  # interrupted during a write, ignore the partial tail
            rows.append(json.loads(line))
    session = parse(rows, catalog)
    require(path.stem == "session-" + session["id"])
    return session


def parse(rows, catalog):
    require(bool(rows))
    header = rows[0]
    require(isinstance(header, dict) and header["schema"] == 1 and header["event"] == "session")
    require(re.fullmatch("[0-9a-f]{24}", header["id"]))
    require(header["declared"] in ("person", "agent", "script") and type(header["automated"]) is bool)
    automated = header["automated"] or header["declared"] == "script"
    activities = Counter()
    spells = []
    starts = {}
    wins = []
    clock = -1
    ended = False
    screen = None
    for seq, row in enumerate(rows, 1):
        require(isinstance(row, dict) and row["seq"] == seq and not ended)
        clock = number(row["ms"], max(0, clock), 10**12)
        event = row["event"]
        key = number(row["attempt"], 0, 10**7)
        if seq == 1 or event in ("script", "end"):
            require(key == 0)
            automated |= event == "script"
            ended = event == "end"
            continue
        if event == "screen":
            # Optional automated launch evidence contains only fixed IDs.
            # It is never a room, a spell action or a completion.
            require(header["declared"] == "script" and header["automated"] and key == 0 and seq == 2)
            require(set(row) == {"event", "seq", "attempt", "ms", "entry", "screen"})
            require(row["entry"] in SCREEN_ENTRIES and row["screen"] in SCREENS)
            screen = {"entry": row["entry"], "screen": row["screen"]}
            continue
        if event == "start":
            mode, arena = row["mode"], row["arena"]
            require(mode in MODES and arena in ARENAS and key == len(starts)+1)
            beat = number(row.get("beat", -1), -1, 33)
            require((mode == "story") == (beat >= 0))
            level = number(row.get("difficulty", 0), 0, 3)
            require((mode == "coop") == (level > 0))
            players = number(row.get("players", 1), 1, 8)
            require(type(row.get("network", False)) is bool)
            stage = number(row.get("stage", -1), -1, 2)
            require((mode == "seminar") == (stage >= 0))
            if mode == "seminar":
                require(arena == "library" and players == 1 and not row.get("network"))
            starts[key] = dict(mode=mode, stage=stage, arena=arena, beat=beat, difficulty=level, size=players,
                               network=row.get("network", False), result="unfinished", played=False,
                               releases=0, waves=set(), cleared=set(), start_ms=clock)
            continue
        run = starts.get(key)
        require(key == 0 or (run and run["result"] == "unfinished"))
        if event == "result":
            require(run and row["outcome"] in OUTCOMES)
            run["result"] = row["outcome"]
            run["elapsed_ms"] = clock - run["start_ms"]
            if run["result"] == "won" and run["releases"]:
                if run["mode"] == "story":
                    wins.append(run["beat"])
                elif run["mode"] == "rector":
                    wins.append(34)
        elif event in ("wave", "clear"):
            require(run and run["mode"] == "coop")
            target = run["waves" if event == "wave" else "cleared"]
            n = number(row["number"], 1, 10)
            require(n > max(target, default=0))
            target.add(n)
        elif event in ACTIONS + SPELLS:
            activities[event] += 1
            if run and event in ("release", "ward", "dodge"):
                run["played"] = True
            if event in SPELLS:
                require(row["subject"] in catalog["schools"] and row["form"] in catalog["forms"])
                order = row["order"]
                require(isinstance(order, list) and len(order) <= 3 and all(s in catalog["schools"] for s in order))
                if event == "release":
                    if run:
                        run["releases"] += 1
                    spells.append((row["subject"], row["form"], tuple(order)))
        else:
            raise ValueError("unexpected event")
    return dict(id=header["id"], source="automation" if automated else "declared_"+header["declared"],
                runs=list(starts.values()), actions=activities, spells=spells, wins=wins, ended=ended, screen=screen)


def witnessed(sequence, start, stop):
    # Consecutive victories may include intervening losses or replayed rooms.
    target = start
    for beat in sequence:
        if beat == target:
            target += 1
    return target >= stop


def counts(attempts):
    rows = list(attempts)
    result = Counter(row["result"] for row in rows)
    return {"starts": len(rows), "with_local_activity": sum(row["played"] for row in rows),
            "wins_with_local_release": sum(row["result"] == "won" and row["releases"] > 0 for row in rows),
            **{key: result[key] for key in OUTCOMES + ("unfinished",)}}


def summary(sessions, catalog):
    runs = [run for s in sessions for run in s["runs"]]
    schools, forms, directions = Counter(), Counter(), Counter()
    sequences, actions = Counter(), Counter()
    for session in sessions:
        actions.update(session["actions"])
        for subject, form, order in session["spells"]:
            forms[form] += 1
            schools.update(set(order) | {subject})
            if order:
                sequences[">".join(order)] += 1
            if len(order) == 2 and ">".join(order) in catalog["orders"]:
                directions[">".join(order)] += 1

    by_chapter = {}
    beat_counts = {n: counts(r for r in runs if r["beat"] == n) for n in range(34)}
    for chapter, (first, end) in enumerate(zip(CHAPTERS, CHAPTERS[1:]), 1):
        by_chapter[chapter] = {
            "first_beat_starts": beat_counts[first]["starts"],
            "lost_attempts": sum(beat_counts[n]["lost"] for n in range(first, end)),
            "last_beat_wins": beat_counts[end-1]["won"],
            "complete_in_one_session": sum(witnessed(s["wins"], first, end) for s in sessions),
            "missing_active_wins": [n for n in range(first, end) if not beat_counts[n]["wins_with_local_release"]],
        }

    def breadth(key, observed):
        return {"catalogue_size": len(catalog[key]), "observed": len(observed), "counts": dict(sorted(observed.items())),
                "unseen": sorted(catalog[key]-observed.keys())}

    groups = defaultdict(list)
    for run in runs:
        label = "network" if run["network"] else "local"
        groups[f"{label}/{run['mode']}/{run['size']}"].append(run)
    waves = {}
    for level in range(1, 4):
        expeditions = [r for r in runs if r["difficulty"] == level]
        waves[level] = {
            "started": sorted({w for r in expeditions for w in r["waves"]}),
            "cleared": sorted({w for r in expeditions for w in r["cleared"]}),
            "ten_in_one_match": sum(r["result"] == "won" and len(r["cleared"]) == 10 for r in expeditions),
        }
    return {
        "sessions": len(sessions), "closed": sum(s["ended"] for s in sessions),
        "sessions_with_releases": sum(bool(s["spells"]) for s in sessions),
        "seminar_rooms": [counts(r for r in runs if r["stage"] == i) for i in range(3)],
        "story_and_rector_in_one_session": sum(witnessed(s["wins"], 0, 35) for s in sessions),
        "chapters": by_chapter, "beats": beat_counts, "waves_by_difficulty": waves,
        "modes": {m: counts(r for r in runs if r["mode"] == m) for m in MODES},
        "arena_starts": {a: counts(r for r in runs if r["arena"] == a) for a in ARENAS},
        "room_sizes": {k: counts(v) for k, v in sorted(groups.items())},
        "actions": dict(actions), "schools": breadth("schools", schools), "forms": breadth("forms", forms),
        "ordered_pairs": breadth("orders", directions), "glyph_orders": dict(sorted(sequences.items())),
        "reversed_pairs_both_observed": sum(1 for pair in directions
                                           if pair < (reverse := ">".join(reversed(pair.split(">"))))
                                           and reverse in directions),
    }


def collect(folders, catalog):
    seen = {}
    invalid = duplicates = 0
    conflicts = set()
    for folder in folders:
        for path in sorted(folder.glob("session-*.jsonl")):
            try:
                entry = read_session(path, catalog)
            except (OSError, ValueError, KeyError, TypeError, RecursionError):
                invalid += 1
                continue
            uid = entry["id"]
            if uid in seen:
                duplicates += 1
                if seen[uid] != entry:
                    conflicts.add(uid)
            else:
                seen[uid] = entry
    return {
        "invalid_files": invalid, "duplicate_ids": duplicates, "conflicting_ids_excluded": len(conflicts),
        "manual_review_required": list(MANUAL),
        "catalogue_tags": {"academy": sorted(catalog.get("academy_tags", [])),
                           "designed": sorted(catalog.get("designed_tags", []))},
        "cohorts": {key: summary([s for uid, s in seen.items() if uid not in conflicts and s["source"] == key], catalog)
                    for key in SOURCES},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folders", type=Path, nargs="+", help="local qa_coverage directories")
    parser.add_argument("--json", action="store_true", help="full coverage and unobserved catalogue entries")
    args = parser.parse_args()
    if any(not p.is_dir() for p in args.folders):
        parser.error("provide existing qa_coverage directories")
    report = collect(args.folders, catalogue(Path(__file__).resolve().parents[1]))
    if args.json:
        print(json.dumps(report, indent=2))
    else:
        for key, data in report["cohorts"].items():
            print(f"{key} | sessions {data['sessions']} | sessions with releases {data['sessions_with_releases']}"
                  f" | complete routes {data['story_and_rector_in_one_session']}")
            print("  Chapter clears in one session", [d["complete_in_one_session"] for d in data["chapters"].values()])
            print("  Rector results", data["modes"]["rector"])
            print("  Release coverage", " | ".join(f"{k} {data[k]['observed']}/{data[k]['catalogue_size']}"
                                                for k in ("schools", "forms", "ordered_pairs")))
        print("Invalid files", report["invalid_files"], "duplicate IDs", report["duplicate_ids"],
              "conflicting IDs excluded", report["conflicting_ids_excluded"])
        print("Manual review required for", ", ".join(MANUAL))
    return int(bool(report["invalid_files"] or report["conflicting_ids_excluded"]))


if __name__ == "__main__":
    raise SystemExit(main())
