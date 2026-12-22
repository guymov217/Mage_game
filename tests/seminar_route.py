"""Replay the optional Library seminar with one isolated, disposable profile."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading


def main() -> int:
    project = Path(__file__).resolve().parents[1]
    root = Path(os.environ.get("ORDAN_SEMINAR_RUNS", ""))
    godot = Path(os.environ.get("GODOT", ""))
    if not godot.is_absolute() or not godot.is_file() or len(sys.argv) != 1:
        raise SystemExit("Set GODOT to the full path of the engine executable.")
    if not root.is_absolute() or not root.is_dir() or root.resolve() != root or root == project or project in root.parents:
        raise SystemExit("Set ORDAN_SEMINAR_RUNS to an existing directory outside the Godot project.")
    if not (project / "project.godot").is_file() or (project / "override.cfg").exists():
        raise SystemExit("Use an imported project without local overrides.")
    home = Path(tempfile.mkdtemp(prefix="campaign-seminar-", dir=root))
    log = home / "run.log"
    print(f"Isolated scripted replay log at {log}", flush=True)
    env = {k:v for k,v in os.environ.items() if not k.upper().startswith("ORDAN_")}
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME",
                "ORDAN_CAMPAIGN_HOME"):
        env[key] = str(home)
    command = [str(godot), "--headless", "--single-threaded-scene", "--fixed-fps", "120",
               "--path", str(project), "--", "--probe", "seminar_route"]
    result = None
    errors = False
    with log.open("x", encoding="utf8") as stream, subprocess.Popen(
        command, cwd=project, env=env, text=True, encoding="utf8", errors="replace",
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        creationflags=getattr(subprocess,"CREATE_NO_WINDOW",0),
    ) as proc:
        watchdog = threading.Timer(1200,proc.terminate)
        watchdog.start()
        try:
            for line in proc.stdout:
                stream.write(line)
                stream.flush()
                error = "ERROR:" in line or "FATAL:" in line
                errors |= error
                if line.startswith("SEMINAR_") or error:
                    print(line,end="",flush=True)
                if line.startswith("SEMINAR_RESULT "):
                    result = json.loads(line.partition(" ")[2])
        except KeyboardInterrupt:
            proc.terminate()
            return 130
        finally:
            watchdog.cancel()
    return proc.returncode or int(errors or not result or not result.get("passed"))


if __name__ == "__main__":
    sys.exit(main())
