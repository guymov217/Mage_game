"""Offline, automated School Lab runs. Needs an imported project. See docs/tech/spell_route.md."""
import argparse
from collections import Counter, defaultdict
import json
import math
import os
from pathlib import Path
import subprocess
import sys

import qa_coverage as qa


ROOT = Path(__file__).resolve().parents[1]
TOTAL = 28 + 28 * 28
PREFIX = "ORDAN_ROUTE "
PROFILE_VARS = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME",
                "HOME", "TEMP", "TMP", "TMPDIR")


def check(ok, reason):
    if not ok:
        raise ValueError(reason)


def orders(project):
    entries = json.loads((project / "data/schools.json").read_text("utf-8"))["schools"]
    names = [item["id"] for item in entries]
    check(len(names) == len(set(names)) == 28, "unexpected school roster")
    plan = [[a] for a in names] + [[a, b] for a in names for b in names]
    return plan, {item["id"]: item for item in entries}


def selected(first, count):
    if count is None:
        count = TOTAL - first + 1
    check(1 <= first <= TOTAL and 1 <= count <= TOTAL - first + 1, f"expected cases within 1..{TOTAL}")
    return range(first, first + count)


# The telegraph and the physical body can be separated by many ticks.
# Keep this expectation independent of the engine witness and keyed by order.
DELAYED = {
    ("gravity", "water"): ("tide_cast", "water"),
    ("space", "beasts"): ("beast_ticket", "beasts"),
    ("beasts", "space"): ("beast_ticket", "beasts"),
}
LAUNCH_FIELDS = {"launch_ticket", "launch_serial", "piece_serial", "spawn_ticks"}


def check_primary(row, order, *, archived):
    case = row["case"]
    expected = DELAYED.get(tuple(order))
    resonance = tuple(order) in (("time", "sound"), ("sound", "time"))
    if resonance:
        expected = ("resonance", order[0])
    if not expected:
        check(not LAUNCH_FIELDS.intersection(row), f"case {case} unexpected launch ticket")
        check(row["body"] == order[0], f"case {case} substituted projectile")
        return
    # A pre-telegraph archive records the old subject bolt. It cannot prove a
    # delayed launch, nor can an incomplete modern row fall through as legacy.
    if archived and not LAUNCH_FIELDS.intersection(row):
        check(row["body"] == order[0], f"case {case} invalid archived projectile")
        if not resonance:
            row["legacy_subject_bolt"] = True
        return
    check(LAUNCH_FIELDS.issubset(row) and (row["launch_ticket"], row["body"]) == expected,
          f"case {case} wrong projectile or ticket")
    check(all(type(row[k]) is int for k in ("launch_serial", "piece_serial", "spawn_ticks", "travel_ticks"))
          and row["launch_serial"] == row["piece_serial"] > 0
          and (row["spawn_ticks"] == 0 if resonance else 0 < row["spawn_ticks"] <= row["travel_ticks"]),
          f"case {case} invalid launch identity or time")


def check_hit(row, order, roster, *, legacy=False, archived=False):
    case = row["case"]
    route = ("lab" if not all(roster[x]["mvp"] for x in order)
             else "mix" if len(order) == 2 else "standard")
    check(row["read"] == order and row["glyphs"] == row["symbols"] and row["clean"] is True
          and row["forward"] is True and row["ending"] == row["form"] == "bolt"
          and row["subject"] == order[0] and row["payload"] == (order[1:] or [""])[0]
          and row["copies"] == 1 and row["route"] == route, f"case {case} substituted spell")
    check_primary(row, order, archived=archived)
    check(row["draw_s"] > 0 and abs(row["draw_s"] * 120 - row["draw_ticks"]) <= 4
          and row["fired_at"] > row["charged_at"] >= 0 and row["auto"] is False
          and row["travel_ticks"] > 0, f"case {case} invalid physics clock or auto fire")
    check(row["mana"] >= 0 and row["debt"] >= 0 and row["mana"] + row["debt"] > 0
          and abs(row["mana"] - min(row["quoted_mana"], row["mana_before"])) <= 0.001
          and abs(row["debt"] - row["quoted_debt"]) <= 0.001, f"case {case} invalid payment")
    check(row["hit_target"] is True and row["part"] and row["ward"] is False
          and row["contact_mps"] > 0, f"case {case} no live contact")
    if row["status"] == "phantom" or legacy:
        check(order[0] == "illusion" and row["impulse_ns"] == 0, f"case {case} invalid phantom")
        if not legacy:
            check(row["applied_ns"] == 0, f"case {case} unintended phantom blow")
            effect = {"light": "dispelled", "illusion": "echoes"}.get(row["payload"], "decoy")
            distance = row["decoy_m"]
            check(row["illusion"] == effect and math.isfinite(distance)
                  and (distance == 0 if effect == "dispelled" else distance > 0.01),
                  f"case {case} no verified phantom effect")
    else:
        check(order[0] != "illusion" and row["impulse_ns"] > 0 and row["applied_ns"] > 0,
              f"case {case} no transferred impulse")
    if route == "lab":
        unique = list(dict.fromkeys(order))
        check(len(row["reactions"]) == len(row["strengths"]) == len(unique)
              and all(x > 0 for x in row["strengths"]) and sum(row["strengths"]) <= 1.0001
              and all(observed in roster and (expected == "chaos" or observed == expected)
                      for observed, expected in zip(row["reactions"], unique)), f"case {case} wrong response")
    elif route == "mix":
        check(bool(row["mix"]), f"case {case} missing mix")
    if legacy:
        return
    for field in ("accuracy", "range_m", "voxels_lost", "blood_loss", "displacement_m"):
        check(math.isfinite(row[field]), f"case {case} invalid {field}")


def gate_fixture(cases, gate_space):
    check(type(gate_space) is bool and (not gate_space or list(cases) == [559]),
          "use --gate-space only with --first 559 --count 1")


def verify(folder, cases, plan, roster, catalog, *, archived=False, gate_space=False):
    gate_fixture(cases, gate_space)
    log = (folder / "engine.log").read_text("utf-8", errors="replace")
    check("ERROR:" not in log and "SCRIPT ERROR" not in log, "engine error, see engine.log")
    rows = [json.loads(line[len(PREFIX):]) for line in log.splitlines() if line.startswith(PREFIX)]
    check([row["case"] for row in rows] == list(cases), "missing, duplicate or reordered probe rows")

    receipts = list((folder / "profile").rglob("session-*.jsonl"))
    check(len(receipts) == 1, "expected exactly one isolated QA session")
    session = qa.read_session(receipts[0], catalog)
    events = [json.loads(line) for line in receipts[0].read_text("utf-8").splitlines()]
    check(session["source"] == "automation" and events[0]["declared"] == "script"
          and events[0]["automated"] is True and session["ended"] and not session["wins"],
          "expected a completed automated script session")
    check(len(session["runs"]) == len(cases), "attempt count disagrees with probe")
    by_attempt = defaultdict(list)
    for event in events:
        if event["attempt"] == 0:
            check(event["event"] in ("session", "end", "script"), "action outside a duel")
        else:
            by_attempt[event["attempt"]].append(event)

    for n, (row, run) in enumerate(zip(rows, session["runs"]), 1):
        case = row["case"]
        order = plan[case-1]
        check(row.get("gate_space", False) is gate_space, f"case {case} wrong gate fixture")
        if gate_space:
            check(order == ["space", "beasts"] and 5.0 <= row.get("range_m", 0) <= 7.0,
                  f"case {case} wrong distance for gate clearance")
        check(row["attempt"] == n and row["order"] == order
              and row["symbols"] == [roster[id_]["symbol"] for id_ in order], f"case {case} wrong plan")
        check(run["mode"] == "school_lab" and run["arena"] == "courtyard" and not run["network"]
              and run["size"] == 2 and run["result"] == "left", f"case {case} wrong encounter")
        timeline = by_attempt[n]
        actions = [e["event"] for e in timeline]
        emitted = [e for e in timeline if e["event"] in qa.SPELLS]
        row["session"] = session["id"]
        row["actions"] = actions
        row["qa_spells"] = [{k: e[k] for k in ("event", "subject", "order", "form")} for e in emitted]
        row["exact_release"] = (actions == ["start", "draw", "release", "result"]
                                and emitted[0]["subject"] == order[0] and emitted[0]["order"] == order
                                and emitted[0]["form"] == "bolt"
                                and row.get("payload") == (order[1:] or [""])[0])
        if row["status"] == "denied":
            check(actions == ["start", "result"], f"case {case} active denied attempt")
        elif row["status"] == "refused":
            check(actions == ["start", "draw", "refused", "result"], f"case {case} bad refusal")
        elif row["status"] in ("hit", "phantom"):
            check(row["exact_release"], f"case {case} QA release mismatch")
            check_hit(row, order, roster, archived=archived)
        elif (row["status"] == "no_transfer" and order[0] == "illusion" and row["exact_release"]
              and "decoy_m" not in row):
            # Early diagnostics ended at contact. Preserve their original
            # status. A perfect reaction order cannot prove a visible decoy.
            check_hit(row, order, roster, legacy=True)
            row["legacy_phantom_contact"] = True
    return rows


def summarize(rows):
    report = {"source": "automation", "cases": len(rows), "gate_space": any(r.get("gate_space") for r in rows)}
    for name, n in (("singles", 1), ("pairs", 2)):
        subset = [r for r in rows if len(r["order"]) == n]
        hits = [r for r in subset if r["status"] == "hit"]
        ranges = {key: [min(r[key] for r in hits), max(r[key] for r in hits)]
                  for key in ("draw_s", "mana", "debt", "travel_ticks", "impulse_ns", "applied_ns",
                              "voxels_lost", "blood_loss", "displacement_m")} if hits else {}
        report[name] = dict(attempted=len(subset), exact_releases=sum(r["exact_release"] for r in subset),
                            hits=len(hits), verified_phantoms=sum(r["status"] == "phantom" for r in subset),
                            delayed_hits=sum(tuple(r["order"]) in DELAYED and not r.get("legacy_subject_bolt")
                                             for r in hits),
                            legacy_subject_bolts=sum(bool(r.get("legacy_subject_bolt")) for r in hits),
                            contacts_only=sum(bool(r.get("legacy_phantom_contact")) for r in subset),
                            routes=Counter(r["route"] for r in hits),
                            statuses=Counter(r["status"] for r in subset), hit_ranges=ranges)
    for category in ("denied", "refused", "other"):
        report[category] = [{"case": r["case"], "order": r["order"], "status": r["status"]} for r in rows
                            if (r["status"] not in ("hit", "phantom", "denied", "refused") if category == "other"
                                else r["status"] == category)]
    return report


def review(folder, plan, roster, catalog):
    """Read only previously completed batches, including while the next batch runs."""
    state = json.loads((folder / "summary.json").read_text("utf-8"))
    cases = selected(state["first"], state["last"] - state["first"] + 1)
    gate_fixture(cases, state.get("gate_space", False))
    starts = sorted(int(p.name[6:]) for p in folder.glob("batch-[0-9][0-9][0-9]")
                    if p.is_dir() and int(p.name[6:]) in cases)
    check(starts and starts[0] == cases.start, "no matching batch")
    rows, sessions = [], set()
    for start, stop in zip(starts, starts[1:] + [cases.stop]):
        fresh = verify(folder / f"batch-{start:03}", range(start, stop), plan, roster, catalog,
                       archived="delayed_hits" not in state.get("pairs", {}), gate_space=state.get("gate_space", False))
        check(fresh[0]["session"] not in sessions, "reused session")
        sessions.add(fresh[0]["session"])
        rows.extend(fresh)
    return rows


def run_batch(engine, folder, cases, timeout, *, gate_space=False):
    gate_fixture(cases, gate_space)
    profile = folder / "profile"
    profile.mkdir(parents=True)
    env = {key: value for key, value in os.environ.items() if not key.startswith("ORDAN_")}
    env.update(dict.fromkeys(PROFILE_VARS, str(profile)))
    env.update(ORDAN_QA_CAPTURE="script", ORDAN_ROUTE_FIRST=str(cases.start), ORDAN_ROUTE_COUNT=str(len(cases)))
    if gate_space:
        env["ORDAN_ROUTE_GATE_SPACE"] = "1"
    cmd = [engine, "--headless", "--single-threaded-scene", "--fixed-fps", "120", "--path", str(ROOT),
           "--", "--probe", "spell_route"]
    with (folder / "engine.log").open("xb") as log:
        subprocess.run(cmd, cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=timeout, check=True,
                       creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    paths = p.add_mutually_exclusive_group(required=True)
    paths.add_argument("--out", type=Path, help="new local folder outside the project")
    paths.add_argument("--review", type=Path, help="read completed batches in a previous output folder, no launch")
    p.add_argument("--first", type=int, default=1, help="one-based case (1..28 singles, 29..812 ordered pairs)")
    p.add_argument("--count", type=int, help="number of cases, defaults to the rest")
    p.add_argument("--batch", type=int, default=16, help="duels per fresh process")
    p.add_argument("--gate-space", action="store_true", help="case 559 only, start the target away from the back wall")
    p.add_argument("--timeout", type=int, default=600, help="wall seconds per process")
    args = p.parse_args()
    out = (args.out or args.review).resolve()
    failed = None
    try:
        cases = selected(args.first, args.count)
        check(args.batch >= 1 and args.timeout >= 1, "batch size and timeout must be positive")
        check(not out.is_relative_to(ROOT), "keep evidence outside the game tree")
        plan, roster = orders(ROOT)
        catalog = qa.catalogue(ROOT)
        check(catalog["orders"] == {">".join(x) for x in plan[28:]}, "interaction matrix differs from roster")
        check(not (args.review and args.gate_space), "review reads the fixture from the completed run")
        gate_fixture(cases, args.gate_space)
        if args.review:
            rows = review(out, plan, roster, catalog)
            print(json.dumps(summarize(rows), indent=2, allow_nan=False))
            return int(any(row["status"] not in ("hit", "phantom") for row in rows))
        check(not (ROOT / "override.cfg").exists(), "run after any active override.cfg is removed")
        out.mkdir(parents=True, exist_ok=False)
        rows = []
        sessions = set()
        with (out / "observations.jsonl").open("x", encoding="utf-8") as data:
            for first in range(cases.start, cases.stop, args.batch):
                failed = first
                batch = range(first, min(first + args.batch, cases.stop))
                folder = out / f"batch-{first:03}"
                print(f"Checking {first}..{batch.stop-1}", flush=True)
                run_batch(args.godot, folder, batch, args.timeout, gate_space=args.gate_space)
                fresh = verify(folder, batch, plan, roster, catalog, gate_space=args.gate_space)
                check(fresh[0]["session"] not in sessions, "reused session")
                sessions.add(fresh[0]["session"])
                data.write("".join(json.dumps(row, allow_nan=False) + "\n" for row in fresh))
                data.flush()
                rows.extend(fresh)
                summary = summarize(rows)
                summary.update(first=cases.start, last=batch.stop-1, requested=len(cases))
                (out / "summary.json").write_text(json.dumps(summary, indent=2, allow_nan=False)+"\n", "utf-8")
                print(f"Confirmed {sum(row['status']=='hit' for row in rows)} physical hits and "
                      f"{sum(row['status']=='phantom' for row in rows)} phantoms across {len(rows)} attempts",
                      flush=True)
        print(out / "summary.json")
        return int(any(row["status"] not in ("hit", "phantom") for row in rows))
    except (OSError, TypeError, AttributeError, KeyError, ValueError, subprocess.SubprocessError, KeyboardInterrupt) as exc:
        print(f"Spell route failed. {exc}", file=sys.stderr)
        if failed is not None:
            print(f"Inspect {out / f'batch-{failed:03}'}. Resume with --first {failed} --count {cases.stop-failed}"
                  " and a fresh --out.", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
