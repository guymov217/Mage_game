"""Run one scripted Academy traversal in an explicitly isolated Godot profile."""

import argparse
import datetime
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--resume", action="store_true", help="continue a previous persistent profile")
    mode.add_argument("--probe", action="store_true", help="one run with the game's disposable probe save")
    parser.add_argument("--through", type=int, default=15, help="last beat, inclusive (34 for graduation)")
    parser.add_argument("--checkpoint-after", type=int, help="exit after a victory and transition")
    parser.add_argument("--retries", type=int, default=1)
    parser.add_argument("--beat-seconds", type=int, default=100)
    args = parser.parse_args()
    if not (0 <= args.through <= 34 and 0 <= args.retries <= 5 and 15 <= args.beat_seconds <= 600):
        parser.error("through must be 0..34, retries 0..5 and beat-seconds 15..600")
    check = args.checkpoint_after
    if check is not None and (args.probe or not 0 <= check <= min(args.through, 33)):
        parser.error("checkpoint requires a persistent run and a beat between 0 and min(33, through)")

    project = Path(__file__).resolve().parents[1]
    exe = Path(os.environ.get("GODOT", ""))
    home = Path(os.environ.get("ORDAN_CAMPAIGN_HOME", ""))
    if not (exe.is_absolute() and exe.is_file() and (project / "project.godot").is_file()):
        parser.error("run from an imported project with GODOT set to the full engine path")
    if not home.is_absolute() or not home.name.startswith("campaign-") or project in home.resolve().parents:
        parser.error("set ORDAN_CAMPAIGN_HOME to an absolute campaign-* directory outside the project")
    if home.resolve() != home or os.environ.get("ORDAN_DUEL_ADDRESS"):
        parser.error("use a direct local path with no link or server override")
    marker = home / ".campaign-runner"
    if args.resume:
        if not marker.is_file() or marker.read_text("utf-8") != "persistent":
            parser.error("resume requires the original profile created by this launcher")
    else:
        if home.exists() or not home.parent.is_dir():
            parser.error("choose a new folder in an existing parent for each fresh run")
        home.mkdir()
        marker.write_text("probe" if args.probe else "persistent", "utf-8")

    # Only the child process inherits these paths. Never stage, patch or copy a save.
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "TEMP", "TMP"):
        env[key] = str(home)
    cmd = [str(exe), "--headless", "--single-threaded-scene", "--fixed-fps", "120", "--path", str(project)]
    if args.probe:
        cmd += ["--", "--probe", "campaign_input"]
    else:
        cmd += ["res://tests/campaign_input.tscn", "--"]
    cmd += ["--through", str(args.through), "--retries", str(args.retries), "--beat-seconds", str(args.beat_seconds)]
    if args.resume:
        cmd.append("--resume")
    if check is not None:
        cmd += ["--checkpoint-after", str(check)]

    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    result = None
    errors = False
    with tempfile.NamedTemporaryFile("w", encoding="utf-8", prefix=stamp + "-", suffix=".log",
                                     dir=home, delete=False) as log:
        print(f"Scripted campaign log at {log.name}", flush=True)
        with subprocess.Popen(cmd, cwd=project, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              text=True, encoding="utf-8", errors="replace",
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)) as proc:
            # A scene parser failure can prevent the in-game timer from ever starting.
            watchdog = threading.Timer(max(1800, 35 * args.beat_seconds), proc.terminate)
            watchdog.start()
            try:
                for line in proc.stdout:
                    log.write(line)
                    log.flush()
                    error = "ERROR:" in line or "FATAL:" in line
                    errors |= error
                    if error or line.startswith(("CAMPAIGN_START ", "CAMPAIGN_STEP ", "CAMPAIGN_ROUND ",
                                                 "CAMPAIGN_EXAM ", "CAMPAIGN_RESULT ", "CAMPAIGN_NOTE ")):
                        print(line, end="", flush=True)
                    if line.startswith("CAMPAIGN_RESULT "):
                        result = json.loads(line.partition(" ")[2])
            except KeyboardInterrupt:
                proc.terminate()
                return 130
            finally:
                watchdog.cancel()
        if proc.returncode or errors or not result or not result.get("passed"):
            print(f"Replay incomplete. See {log.name}", file=sys.stderr)
            return proc.returncode or 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
