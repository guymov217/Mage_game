"""Play selected Master fights once in a fresh private Godot probe."""

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading


ROOT = Path(__file__).resolve().parents[1]
PROFILE = ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME",
           "TEMP", "TMP", "TMPDIR", "HOME")


def review(lines, rooms):
    """A success line is insufficient if a room was skipped or an engine error occurred."""
    opened, finished, summaries = [], [], []
    for line in lines:
        if "ERROR:" in line or "FATAL:" in line:
            raise ValueError(line.strip())
        if line.startswith("MASTER_OPEN "):
            row = json.loads(line.partition(" ")[2])
            if row["source"] != "scripted_controller" or row["difficulty"] != "hard":
                raise ValueError("wrong Master controller or difficulty")
            opened.append((row["index"], row["id"]))
        elif line.startswith("MASTER_RESULT "):
            row = json.loads(line.partition(" ")[2])
            finished.append((row["index"], row["id"]))
            if row["won"] is not True:
                raise ValueError(f"room {row['index']} failed: {row['reason']}")
        elif line.startswith("MASTER_SUMMARY "):
            summaries.append(json.loads(line.partition(" ")[2]))
    if opened != finished or [i for i, _ in opened] != rooms or summaries != [{"rooms": rooms, "failed": []}]:
        raise ValueError("incomplete or inconsistent room records")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, default=Path(os.environ.get("GODOT", "")))
    parser.add_argument("--rooms", type=int, nargs="+", default=list(range(1, 21)), help="1-based numbers")
    parser.add_argument("--logs", type=Path, default=Path(tempfile.gettempdir()), help="existing parent directory")
    args = parser.parse_args()
    parent = args.logs.resolve()
    if not args.godot.is_absolute() or not args.godot.is_file() or not (ROOT / "project.godot").is_file():
        parser.error("use an imported project with GODOT or --godot set to the full engine path")
    if not parent.is_dir() or parent == ROOT or ROOT in parent.parents:
        parser.error("choose a directory outside the project for --logs")
    if len(set(args.rooms)) != len(args.rooms) or not all(1 <= n <= 20 for n in args.rooms):
        parser.error("choose distinct rooms from 1 to 20")

    home = Path(tempfile.mkdtemp(prefix="campaign-master-", dir=parent))
    path = home / "master.log"
    print(f"Master input trace at {path}", flush=True)
    env = {k: v for k, v in os.environ.items() if not k.startswith("ORDAN_")}
    env.update(dict.fromkeys(PROFILE, str(home)))
    env["ORDAN_CAMPAIGN_HOME"] = str(home)
    cmd = [str(args.godot), "--headless", "--single-threaded-scene", "--fixed-fps", "120",
           "--path", str(ROOT), "--", "--probe", "campaign_master",
           "--rooms", ",".join(map(str, args.rooms))]
    with path.open("x", encoding="utf-8") as log, subprocess.Popen(
            cmd, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, encoding="utf-8", errors="replace",
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)) as proc:
        watchdog = threading.Timer(1800, proc.kill)
        watchdog.start()
        try:
            for line in proc.stdout:
                log.write(line)
                log.flush()
                if line.startswith("MASTER_") or "ERROR:" in line or "FATAL:" in line:
                    print(line, end="", flush=True)
            proc.wait()
        except KeyboardInterrupt:
            proc.terminate()
            return 130
        finally:
            watchdog.cancel()
    try:
        with path.open(encoding="utf-8") as trace:
            review(trace, args.rooms)
        if proc.returncode:
            raise ValueError(f"engine exited with status {proc.returncode}")
    except (ValueError, KeyError, TypeError) as exc:
        print(f"Master run failed ({exc}). See {path}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
