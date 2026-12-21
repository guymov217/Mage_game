"""Exercise ranked 2v2 in five isolated Godot processes on loopback."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile
import time

from league_probe import sanitized

ROOT = Path(__file__).resolve().parents[1]


def check(scratch, port):
    seats = {}
    try:
        for role in ("server", "alice", "bob", "cara", "dan"):
            home = scratch / role
            home.mkdir()
            env = dict(os.environ, ORDAN_LEAGUE_PROBE_DIR=str(scratch), ORDAN_DUEL_RESULTS=str(home / "reports"))
            for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "HOME"):
                env[key] = str(home)
            log = home / "run.log"
            with log.open("wb") as out:
                seats[role] = subprocess.Popen(
                    [env.get("GODOT", "godot"), "--headless", "--path", str(ROOT), "--max-fps", "120",
                     "--", "--probe", "doubles_probe", role, str(port)],
                    stdout=out, stderr=subprocess.STDOUT, env=env,
                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            if role == "server":
                deadline = time.monotonic() + 90
                while "DOUBLES_READY" not in sanitized(log):
                    if seats[role].poll() is not None or "ERROR:" in sanitized(log) or time.monotonic() > deadline:
                        print(sanitized(log)[-2000:])
                        return 1
                    time.sleep(0.25)
        deadline = time.monotonic() + 270
        while any(proc.poll() is None for proc in seats.values()):
            if time.monotonic() > deadline:
                print("Ranked doubles timed out")
                return 1
            for role, proc in seats.items():
                log = sanitized(scratch / role / "run.log")
                if proc.poll() not in (0, None) or "ERROR:" in log:
                    print(role, log[-2100:])
                    return 1
            time.sleep(0.5)
        for role, proc in seats.items():
            log = sanitized(scratch / role / "run.log")
            if proc.returncode or "ERROR:" in log or "DOUBLES " + role + " ok=true" not in log:
                print(role, log[-2100:])
                return 1
            print(next(line for line in log.splitlines() if line.startswith("DOUBLES ")))
        return 0
    finally:
        for proc in seats.values():
            if proc.poll() is None:
                proc.kill()
            proc.wait()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=27846)
    options = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="run-doubles-") as folder:
        raise SystemExit(check(Path(folder).resolve(), options.port))
