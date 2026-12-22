"""Play Ordan's local demo from language choice to a real rematch with scripted input."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
STAGES = ["start", "language", "title", "maker", "robe", "lesson", *(["exercise"] * 8),
          "lesson_complete", "duel", "verdict", "result_page", "rematch"]
LESSON = [("fire", "", "burst"), ("water", "", "bolt"), ("earth", "", "wall"),
          ("air", "", "burst"), ("fire", "water", "bolt"), ("water", "fire", "bolt")]


def require(ok, message):
    if not ok:
        raise ValueError(message)


def verify(profile, code):
    """Check both the pilot log and independent opt-in, script-labelled observer."""
    log = (profile / "pilot.log").read_text(encoding="utf8", errors="replace")
    require(code == 0, f"Pilot exit {code}. See {profile / 'pilot.log'}")
    require(not any(word in log for word in ("ERROR:", "FATAL:", "CRASH:")), "Engine error")

    def records(tag):
        return [json.loads(line[len(tag):]) for line in log.splitlines() if line.startswith(tag)]

    result, = records("DEMO_RESULT ")
    stages = records("DEMO_EVENT ")
    require([e["stage"] for e in stages if e["stage"] != "bow"] == STAGES, "Incomplete demo")
    require(stages[0]["source"] == result["source"] == "scripted_controller"
            and result["passed"] is True and result["rematch"] is True
            and result["physics_hz"] == 120 and result["invalid_casts"] == 0, "Invalid controller")
    require(stages[4]["from"] != result["robe"] == stages[4]["to"] == stages[5]["robe"], "Unchanged robe")
    require([row["progress"] for row in stages if row["stage"] == "exercise"] == list(range(1, 9))
            and result["lesson_steps"] == 8 and result["lesson_signals"] == 1, "Missing exercise")
    casts = records("DEMO_CAST ")
    require(all(c["samples"] >= 3 for c in casts), "Invalid gesture")
    lessons = [(c["school"], c["payload"], c["form"]) for c in casts if c["lesson"]]
    require(lessons == LESSON and result["lesson_casts"] == 6, "Wrong lesson spell")
    require(len(casts) - len(lessons) == result["duel_casts"] > 0, "No player duel casts")
    rounds = records("DEMO_ROUND ")
    bows = [row for row in stages if row["stage"] == "bow"]
    require(2 <= len(rounds) <= 3 and rounds == result["rounds"] and len(bows) == len(rounds)
            and all(e["bowed"] for e in bows) and result["hits"] + result["incoming"] > 0,
            "No complete match")
    score = [0, 0]
    for index, r in enumerate(rounds, 1):
        require(r["round"] == index == bows[index - 1]["round"] and r["cause"] != "forfeit"
                and r["winner"] in (-1, 0, 1) and r["seconds"] > 0, "No natural round")
        if r["winner"] >= 0:
            score[r["winner"]] += 1
        require(score == r["score"], "Wrong running score")
    verdict = result["result"]
    winner = verdict["winner"]
    require(winner in (0, 1) and score == verdict["score"] == stages[-2]["score"]
            and winner == stages[-2]["winner"] and score[winner] > score[1 - winner]
            and (score[winner] >= 2 or len(rounds) == 3) and stages[-2]["spell"]
            and stages[-1]["phase"] == "fight" and stages[-1]["seed"] == 2, "No genuine result or restart")

    receipt, = profile.glob("**/qa_coverage/session-*.jsonl")
    rows = [json.loads(r) for r in receipt.read_text(encoding="utf8").splitlines()]
    require(rows and rows[0]["event"] == "session" and rows[0]["declared"] == "script"
            and rows[0]["automated"] is True and rows[-1]["event"] == "end", "No script-labelled receipt")
    sessions = [r for r in rows if r["event"] == "start"]
    require([s["mode"] for s in sessions] == ["lesson", "duel", "duel"]
            and all(s["network"] is False and s["players"] == 2 for s in sessions[1:]), "Wrong mode")
    outcomes = {r["attempt"]: r["outcome"] for r in rows if r["event"] == "result"}
    require(outcomes.get(sessions[0]["attempt"]) == "won"
            and outcomes.get(sessions[1]["attempt"]) == ("won" if winner == 0 else "lost"), "Verdict mismatch")
    lab = [r for r in rows if r["attempt"] == sessions[0]["attempt"]]
    require({"ward", "dodge"} <= {r["event"] for r in lab}
            and [r["order"] for r in lab if r["event"] == "release"]
            == [[x for x in (a, b) if x] for a, b, _ in LESSON], "Missing real controls")
    require(any(r["event"] == "release" and r["attempt"] == sessions[1]["attempt"] for r in rows),
            "No verified local-seat cast")
    require(not any(profile.glob("**/save.json*")), "Normal save was written")
    return result


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    cli.add_argument("--out", required=True, type=Path)
    cli.add_argument("--fps", type=int, choices=(30, 120))
    cli.add_argument("--movie", action="store_true", help="Render a visible 1280x720 30 fps demo.avi with game audio")
    cli.add_argument("--timeout", type=int, default=2400, help="Wall-clock limit in seconds")
    args = cli.parse_args()
    engine = shutil.which(args.godot)
    out = args.out.resolve()
    fps = args.fps or (30 if args.movie else 120)
    if not engine or args.timeout < 1 or args.movie and fps != 30:
        cli.error("Supply Godot and a positive timeout. Movies require 30 fps.")
    if ROOT in [out, *out.parents] or (ROOT / "override.cfg").exists() or not (ROOT / "project.godot").is_file():
        cli.error("Use the game checkout, no local overrides, and an output outside the game")
    out.mkdir(parents=True, exist_ok=True)
    profile = Path(tempfile.mkdtemp(prefix="demo-", dir=out))
    print(profile, flush=True)
    env = {k: v for k, v in os.environ.items() if not k.startswith("ORDAN_")}
    env.update(dict.fromkeys(("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME",
                              "XDG_CACHE_HOME", "ORDAN_DEMO_HOME"), str(profile)))
    env["ORDAN_QA_CAPTURE"] = "script"
    movie = profile / "demo.avi"
    display = ["--resolution", "1280x720", "--write-movie", str(movie)] if args.movie else ["--headless"]
    cmd = [engine, "--single-threaded-scene", "--path", str(ROOT), *display, "--fixed-fps", str(fps),
           "--", "--probe", "demo_player"]
    with (profile / "pilot.log").open("xb") as log:
        proc = subprocess.run(cmd, env=env, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0), timeout=args.timeout)
    result = verify(profile, proc.returncode)
    if args.movie:
        require(movie.is_file() and movie.stat().st_size > 0, "Missing movie")
    (profile / "result.json").write_text(json.dumps(result, indent=2), encoding="utf8")
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, TypeError, subprocess.TimeoutExpired) as error:
        print(error, file=sys.stderr)
        sys.exit(2)
