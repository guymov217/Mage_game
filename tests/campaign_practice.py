"""Play a private scripted Academy route, restarting the engine at several checkpoints."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
STOPS = (3, 15, 24, 33)
STYLES = {"careful": (False, 75, 1), "brisk": (True, 125, 2)}
LESSON = ("fire>/burst", "water>/bolt", "earth>/wall", "air>/burst", "ward", "dodge",
          "fire>water/", "water>fire/")
PROFILE = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME",
           "TEMP", "TMP", "TMPDIR", "HOME")


def need(ok, message):
    if not ok:
        raise ValueError(message)


def signature():
    h = hashlib.sha256()
    paths = [ROOT / "project.godot", ROOT / "tests/duel_a_kit.gd"]
    for folder, pattern in (("data", "*.json"), ("scripts", "*.gd"), ("tests", "campaign_*.gd"),
                            ("tests", "campaign_practice.tscn"), ("tests", "campaign_practice.py")):
        paths.extend(sorted((ROOT / folder).rglob(pattern)))
    for path in paths:
        h.update(path.relative_to(ROOT).as_posix().encode())
        h.update(hashlib.sha256(path.read_bytes()).digest())
    return h.hexdigest()


def check_lesson(records):
    step = 0
    attempts = 0
    for event in records:
        attempts += 1
        need(step < len(LESSON) and event["step"] == step and event["next"] in (step, step + 1)
             and event["attempt"] == attempts, "skipped or repeated lesson step")
        if event["next"] == step:
            continue
        expected = LESSON[step]
        need(event["releases"] == int(step not in (4, 5)), "wrong lesson release count")
        # The paired lessons accept a clean cast in either *form*, but their glyph order is fixed.
        actual = event["actual"]
        need(actual == expected if step < 6 else actual.startswith(expected) and len(actual) > len(expected),
             f"wrong lesson result at {step}")
        attempts = 0
        step += 1
    need(step == len(LESSON), "incomplete first lesson")


def inspect(path, meta, initial):
    events = {}
    for line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        need(not any(s in line for s in ("ERROR:", "FATAL:", "SCRIPT ERROR")), f"engine error in {path}")
        if line.startswith("CAMPAIGN_"):
            name, _, payload = line.partition(" ")
            events.setdefault(name[9:], []).append(json.loads(payload))

    def one(name):
        need(len(events.get(name, [])) == 1, f"expected one {name} in {path}")
        return events[name][0]

    info, entry, result = one("DEVICE"), one("START"), one("RESULT")
    style = meta["style"]
    swap, gain, button = STYLES[style]
    settings = info["settings"]
    need(info["style"] == style and settings["swap"] is swap and settings["draw"] == settings["aim"] == gain,
         "device profile changed")
    for row in (info, entry, result):
        need(row["profile"] == meta["profile"] and row["initial"] == initial, "wrong profile or resume beat")
    for row in (entry, result):
        need(row["persistent"] is True and row["source"] == "scripted_controller", "unexpected save mode")
    target = entry["through"]
    need(initial <= target == result["through"] <= 34, "wrong range")
    if initial == 0:
        check_lesson(events.get("LESSON", []))
        need(one("RESTART") == {"beat": 0, "key": "Home", "next": 0, "replacement": True}, "bad Home retry")
    else:
        need(not events.get("LESSON") and not events.get("RESTART"), "repeated fresh route on resume")
    pens = events.get("PEN", [])
    need(all(p["button"] == button and p["style"] == style and p["speed"] > 0 and p["size"] > 0
             for p in pens), "unexpected mouse or pen")
    steps, rooms = events.get("STEP", []), events.get("ROOM", [])
    need(len(steps) == len(rooms) and len(pens) == sum(r["gestures"] for r in steps), "unfinished room or drawing")
    wins, losses = [], []
    expected, attempt = initial, 1
    for room, step in zip(rooms, steps):
        need(room["beat"] == step["beat"] == expected < 34 and room["attempt"] == step["attempt"] == attempt,
             "room or retry mismatch")
        if step["won"]:
            wins.append(expected)
            expected += 1
            attempt = 1
        else:
            losses.append(expected)
            attempt += 1
        need(step["next"] == expected, "unexpected bookmark after trial")
    casts = events.get("CAST", [])
    rounds = events.get("ROUND", [])
    if expected == 34 and target == 34:
        exam = one("EXAM")
        need(rounds and events.get("EXAM_STROKE") and exam["casts"] > 0
             and exam["casts"] == sum(r["beat"] == 34 for r in casts), "missing real exam inputs")
        need(exam["graduated"] is (exam["winner"] == 0) and exam["graduated"] == result["graduated"],
             "missing or premature seal")
        if exam["graduated"]:
            wins.append(34)
            expected = None
        else:
            losses.append(34)
    else:
        need(not rounds and not events.get("EXAM") and not result["graduated"], "premature exam")
    need(len(casts) == result["casts"] and result["won"] == wins and result["losses"] == losses
         and result["next"] == expected, "inconsistent final record")
    if result["passed"]:
        need(expected == (None if target == 34 else target + 1), "range not finished")
    else:
        need(losses and losses[-1] == expected and result["reason"] in
             (f"Lost at beat {expected}", "Rector did not award the seal"), "abnormal route failure")
    return {"log": path.name, "initial": initial, "through": target, "won": wins, "losses": losses,
            "pens": len(pens), "casts": len(casts), "misses": len(events.get("MISS", [])),
            "rounds": len(rounds), "passed": result["passed"], "next": expected,
            "graduated": result["graduated"], "notes": events.get("NOTE", [])}


def review(home, meta):
    sessions = []
    expected = 0
    for i, path in enumerate(sorted(home.glob("pass-*.log")), 1):
        need(path.name == f"pass-{i:04}.log" and expected is not None, "invalid log sequence")
        result = inspect(path, meta, expected)
        sessions.append(result)
        expected = result["next"]
    won = [v for s in sessions for v in s["won"]]
    need(won == list(range(35 if expected is None else expected)), "route gap")
    return {**meta, "sessions": sessions, "next": expected, "graduated": expected is None,
            "wins": len(won), "losses": sum(len(s["losses"]) for s in sessions)}


def launch(home, meta, args, initial, target, index):
    env = {k: v for k, v in os.environ.items() if not k.startswith("ORDAN_")}
    env.update(dict.fromkeys(PROFILE, str(home)))
    env.update(ORDAN_CAMPAIGN_HOME=str(home), ORDAN_CAMPAIGN_STYLE=meta["style"], ORDAN_QA_CAPTURE="script")
    cmd = [str(args.godot), "--headless", "--single-threaded-scene", "--fixed-fps", "120",
           "--path", str(ROOT), "res://tests/campaign_practice.tscn", "--", "--through", str(target),
           "--beat-seconds", str(args.beat_seconds), "--retries", str(args.retries)]
    if initial:
        cmd.append("--resume")
    if target != 34:
        cmd += ["--checkpoint-after", str(target)]
    path = home / f"pass-{index:04}.log"
    print(f"{meta['style']} beats {initial}..{target} -> {path}", flush=True)
    with path.open("xb") as log:
        proc = subprocess.run(cmd, env=env, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                              timeout=args.timeout, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    result = inspect(path, meta, initial)
    need(result["through"] == target and proc.returncode == (0 if result["passed"] else 1),
         f"process status disagrees with {path}")
    need(signature() == meta["source"], "sources changed during traversal, use a new profile")
    print(json.dumps(result), flush=True)
    return result


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--home", type=Path, required=True, help="absolute path outside project ending in campaign-*")
    ap.add_argument("--style", choices=list(STYLES), help="required on a new playthrough")
    mode = ap.add_mutually_exclusive_group()
    mode.add_argument("--resume", action="store_true", help="continue the last validated disk checkpoint")
    mode.add_argument("--review", action="store_true", help="only check the existing event trail")
    ap.add_argument("--through", type=int, default=34, help="last beat, inclusive. Use 0 for the lesson smoke run")
    ap.add_argument("--retries", type=int, default=2, help="Enter retries on a real loss per story encounter")
    ap.add_argument("--exam-retries", type=int, default=1, help="additional fresh processes after losing the Rector")
    ap.add_argument("--beat-seconds", type=int, default=120)
    ap.add_argument("--timeout", type=int, default=7200, help="wall time per engine process")
    ap.add_argument("--godot", type=Path, default=Path(os.environ.get("GODOT", "")))
    args = ap.parse_args()
    home = args.home
    need(home.is_absolute() and home.resolve() == home and home.name.startswith("campaign-")
         and not home.is_relative_to(ROOT), "use an absolute direct campaign-* path outside the game")
    path = home / ".practice-route.json"
    meta = {}
    if args.review or args.resume:
        meta = json.loads(path.read_text(encoding="utf-8"))
        need(meta["profile"] == home.name and meta["style"] in STYLES
             and (args.style is None or args.style == meta["style"]), "profile or style mismatch")
        report = review(home, meta)
        if args.review:
            print(json.dumps(report, indent=2))
            return int(not report["graduated"])
        need(report["sessions"] and report["next"] and report["next"] <= args.through,
             "no unfinished bookmark in this range")
        need(meta["source"] == signature(), "use a fresh folder after code or data changes")
    need(0 <= args.through <= 34 and 0 <= args.retries <= 5 and 0 <= args.exam_retries <= 5
         and 15 <= args.beat_seconds <= 600 and args.timeout > 0, "out of range")
    need(args.godot.is_file() and args.godot.is_absolute(), "set GODOT to the full path to the engine")
    need(not (ROOT / "override.cfg").exists() and not os.environ.get("ORDAN_DUEL_ADDRESS"),
         "use a clean local project without overrides")
    if not args.resume:
        need(args.style and not home.exists() and home.parent.is_dir(), "choose --style and a new campaign-* folder")
        meta = {"style": args.style, "profile": home.name, "source": signature()}
        home.mkdir()
        path.write_text(json.dumps(meta), encoding="utf-8")
        report = review(home, meta)
    remaining = args.exam_retries
    while report["next"] is not None and report["next"] <= args.through:
        initial = report["next"]
        target = min([x for x in STOPS if x >= initial] + [args.through])
        row = launch(home, meta, args, initial, target, len(report["sessions"]) + 1)
        report = review(home, meta)
        (home / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
        if not row["passed"]:
            if row["next"] != 34 or remaining <= 0:
                return 1
            remaining -= 1
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, KeyError, TypeError, ValueError, subprocess.SubprocessError) as exc:
        sys.exit(f"campaign_practice: {exc}")
