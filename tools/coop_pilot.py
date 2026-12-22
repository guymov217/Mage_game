"""Run one real-time-rules solo trial with the scripted co-op controller."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ARENAS = ("courtyard", "library", "lake", "greenhouse", "alchemy_lab", "graveyard")


def assess(log, arena, level, seed, code):
    rows = log.splitlines()
    if any("ERROR:" in line or "FATAL:" in line for line in rows):
        raise ValueError("Engine error in pilot.log")

    def events(tag):
        return [json.loads(row[len(tag):]) for row in rows if row.startswith(tag)]

    start, = events("EXPEDITION_START ")
    result, = events("EXPEDITION_RESULT ")
    for row in (start, result):
        if (row["arena"], row["difficulty"], row["seed"], row["source"]) != (
                arena, level, seed, "scripted_controller"):
            raise ValueError("Wrong pilot run")
    if start["players"] != 1 or start["physics_hz"] != 120:
        raise ValueError("Unexpected trial setup")
    cleared = [e["event"]["wave"] for e in events("EXPEDITION_EVENT ") if e["event"]["what"] == "cleared"]
    released = events("EXPEDITION_CAST ")
    if cleared != result["cleared"] or result["casts"] != len(released):
        raise ValueError("Trace disagrees with the summary")
    if code == 1 and result["passed"] is False:
        return result
    finale = {"library": "open_tome", "lake": "devouring_cloud"}.get(arena, "moth_mother")
    if (code != 0 or result["passed"] is not True or cleared != list(range(1, 11))
            or result["bosses"] != {"5": "forgotten_lecturer", "10": finale}
            or result["winner"] != 0 or result["cause"] != "survived" or result["score"] != [10]
            or not released or not result["walked"] or result["hits"] <= 0 or result["invalid_casts"]):
        raise ValueError("No verified survival verdict")
    return result


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    cli.add_argument("--out", type=Path, required=True)
    cli.add_argument("--arena", choices=ARENAS, default="courtyard")
    cli.add_argument("--difficulty", type=int, choices=(1, 2, 3), default=1)
    cli.add_argument("--seed", type=int, default=904021)
    cli.add_argument("--timeout", type=int, default=2400)
    args = cli.parse_args()
    out = args.out.resolve()
    engine = shutil.which(args.godot)
    if not engine or not 0 < args.seed <= 2147483647 or args.timeout < 1:
        cli.error("Set GODOT and supply a positive seed and timeout")
    if out == ROOT or ROOT in out.parents or (ROOT / "override.cfg").exists():
        cli.error("Use a destination outside the project and no local overrides")
    out.mkdir(parents=True, exist_ok=True)
    profile = Path(tempfile.mkdtemp(prefix="solo-", dir=out))
    print(profile, flush=True)
    env = {k: v for k, v in os.environ.items() if not k.startswith("ORDAN_")}
    env.update(dict.fromkeys(("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME",
                              "XDG_CACHE_HOME", "ORDAN_COOP_HOME"), str(profile)))
    env["ORDAN_QA_CAPTURE"] = "script"
    cmd = [engine, "--headless", "--single-threaded-scene", "--path", str(ROOT), "--fixed-fps",
           "120", "--", "--probe", "coop_clear", args.arena, str(args.difficulty), str(args.seed)]
    log = profile / "pilot.log"
    with log.open("xb") as handle:
        proc = subprocess.run(cmd, cwd=ROOT, env=env, stdout=handle, stderr=subprocess.STDOUT,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0), timeout=args.timeout)
    result = assess(log.read_text(encoding="utf8", errors="replace"), args.arena,
                    args.difficulty, args.seed, proc.returncode)
    (profile / "result.json").write_text(json.dumps(result, indent=2), encoding="utf8")
    print(json.dumps(result))
    return int(not result["passed"])


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, TypeError, subprocess.TimeoutExpired) as error:
        print(error, file=sys.stderr)
        sys.exit(2)
