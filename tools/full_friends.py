"""Run an isolated full-client ENet check on Windows. See docs/tech/full_friends.md."""

import argparse
import ctypes
import json
import math
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
import tempfile
import time

NAMES = ("server", "alice", "bob", "cara", "dan", "eve", "finn", "gia", "hugo")
MIB = 1024 * 1024
RESERVE = 4096            # Both physical and commit headroom. Never consumed by design.
ESTIMATE = 1280           # Measured 1 GiB before combat, plus first-build margin.


class Deferred(Exception):
    """Capacity check stopped or postponed the launch."""


def available():
    # MEMORYSTATUSEX. ullAvailPageFile is available commit, not free disk.
    status = (ctypes.c_ulonglong * 8)()
    status[0] = ctypes.sizeof(status)
    if not ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
        raise OSError("Cannot measure available memory")
    return {"physical": status[2] // MIB, "commit": status[4] // MIB}


def private_mib(proc):
    # PROCESS_MEMORY_COUNTERS_EX on 64-bit Windows, read only for our children.
    counters = (ctypes.c_ulonglong * 10)()
    counters[0] = ctypes.sizeof(counters)
    if not ctypes.windll.psapi.GetProcessMemoryInfo(
            ctypes.c_void_p(int(proc._handle)), ctypes.byref(counters), ctypes.sizeof(counters)):
        if proc.poll() is not None:
            return 0
        raise OSError("Cannot measure child process memory")
    return math.ceil(counters[9] / MIB)


def guard(memory, additional=0):
    if min(memory.values()) < RESERVE + additional:
        raise Deferred(f"need {RESERVE + additional} MiB of both available RAM and commit, measured {memory}")


def check(condition, message):
    if not condition:
        raise ValueError(message)


def verify(players, arena, results, evidence):
    roles = NAMES[:players+1]
    open_game = players == 8
    rounds = 1 if open_game else 2
    check(set(results) == set(evidence) == set(roles), "incomplete result set")
    server = results["server"]
    seats = evidence["server"]["roster"]
    check(len(seats) == players and len(set(seats)) == players and min(seats) > 1, "authority roster")
    check(evidence["server"]["peer"] == 1, "missing authority")
    check(len(set(e["pid"] for e in evidence.values())) == len(roles), "duplicate OS process")
    check(sorted(results[r]["seat"] for r in roles[1:]) == list(range(players)), "seat coverage")
    check(sorted(map(int, server["casts"])) == list(range(players)), "a seat did not cast")
    check(len(server["rounds"]) == rounds, "round count")
    score = [0] * 7 + [1] if open_game else [0] * (players//2) + [2] * (players//2)
    for role in roles:
        row, proof = results[role], evidence[role]
        check(row["passed"] and row["role"] == proof["role"] == role, f"{role} failed")
        check(proof["players"] == players and row["lean"] is False, f"{role} not a full replica")
        check(row["arena"] == arena and row["open_arena"] == open_game and row["teams"] != open_game,
              f"{role} wrong room")
        check(row["rounds"] == server["rounds"] and row["out_seen"], f"{role} layout or KO")
        check(all(proof["poses"].get(str(i), 0) >= 2 for i in range(1, rounds+1)),
              f"{role} did not simulate all bodies on multiple live poses")
        if role != "server":
            check(proof["peer"] == seats[row["seat"]] and proof["score"] == score,
                  f"{role} seat mapping or score")
        if open_game:
            check(row["returned"] and row["dodged"] and row["warning"] == server["pulse"],
                  f"{role} missing return, dodge or warning")
            check(row["intruder"] and row["intruder"] == server["intruder"] and row["impact_at"] > 0
                  and abs(row["impact_at"] - server["impact_at"]) < 0.001
                  and abs(row["fixture_at"] - server["fixture_at"]) < 0.001, f"{role} creature or prop")
        else:
            check(row["holes"] == server["holes"] and row["dodge_m"] > 1.0, f"{role} terrain or dodge")


def log_text(path):
    return re.sub(r"(?i)[0-9a-f]{32}", "[redacted]", path.read_text(encoding="utf-8", errors="replace"))


def record(log, prefix):
    rows = [line[len(prefix):] for line in log.splitlines() if line.startswith(prefix)]
    check(len(rows) == 1, f"expected one {prefix.strip()}")
    return json.loads(rows[0])


def launch(exe, project, scratch, name, port, players, arena):
    user = scratch / name
    user.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith("ORDAN_")}
    for key in ("APPDATA", "LOCALAPPDATA", "HOME", "TEMP", "TMP", "XDG_CACHE_HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME"):
        env[key] = str(user)
    env.update(ORDAN_LEAGUE_PROBE_DIR=str(scratch), ORDAN_DUEL_RESULTS=str(user / "reports"),
               ORDAN_FRIENDS_PROBE=str(players), ORDAN_PROBE_ARENA=arena, ORDAN_PROBE_LEAN="0",
               ORDAN_PROBE_TEAMS=str(int(players != 8)), ORDAN_PROBE_OPEN=str(int(players == 8)))
    command = [str(exe), "--path", str(project), "--headless", "--single-threaded-scene",
               "--max-fps", "120" if name == "server" else "60",
               "--", "--probe", "full_friends_probe", name, str(port)]
    path = user / "console.log"
    with path.open("wb") as log:
        child = subprocess.Popen(command, env=env, cwd=project, stdout=log, stderr=subprocess.STDOUT,
                                 creationflags=subprocess.CREATE_NO_WINDOW)
    return child, path


def capacity(estimate, seconds):
    """Allow a finite waiting period before any child process exists."""
    deadline = time.monotonic() + seconds
    consecutive = 0
    while True:
        sample = available()
        try:
            guard(sample, estimate)
            consecutive += 1
            if not seconds or consecutive >= 3:
                return sample
        except Deferred:
            consecutive = 0
            if time.monotonic() >= deadline:
                raise
        if time.monotonic() >= deadline:
            raise Deferred(f"capacity did not stabilize, measured {sample}")
        time.sleep(min(2.0, max(0.0, deadline-time.monotonic())))


def run_group(project, exe, output, players, arena, estimate, report, wait_seconds):
    roles = NAMES[:players+1]
    report.update(players=players, arena=arena, estimated_mib=estimate, reserve_mib=RESERVE,
                  start_mib=available(), peaks_mib={}, results={}, evidence={})
    report["admission_mib"] = capacity(estimate * len(roles), wait_seconds)
    report["minimum_mib"] = report["admission_mib"].copy()
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    children = {}
    logs = {}
    with tempfile.TemporaryDirectory(prefix="run-", dir=output) as tmp:
        scratch = Path(tmp).resolve()

        def poll():
            memory = available()
            for key, value in memory.items():
                report["minimum_mib"][key] = min(report["minimum_mib"][key], value)
            guard(memory)
            for name, (proc, path) in children.items():
                if name in report["results"]:
                    continue
                rc = proc.poll()
                log = logs[name] = log_text(path)
                if "ERROR:" in log or "FATAL:" in log or rc not in (None, 0):
                    raise RuntimeError(f"{name} failed, exit {rc}. See {name}.log")
                if rc is None:
                    peaks = report["peaks_mib"]
                    peaks[name] = max(peaks.get(name, 0), private_mib(proc))
                    continue
                proof = record(log, "FULL_EVIDENCE ")
                check(proof["pid"] == proc.pid, f"{name} process mismatch")
                report["results"][name] = record(log, "LEAGUE_RESULT ")
                report["evidence"][name] = proof

        def wait_for(predicate, seconds, stage):
            deadline = time.monotonic() + seconds
            while True:
                poll()
                if predicate():
                    return
                if time.monotonic() > deadline:
                    raise TimeoutError(stage)
                time.sleep(0.25)

        def ready(name):
            return f"FULL_READY {name} {children[name][0].pid}" in logs[name]

        try:
            # Stagger parsing and allocation. No client connects while a peer boots.
            for index, role in enumerate(roles):
                wait_for(lambda: sum(not ready(n) for n in children) < 2, 165, "startup")
                guard(available(), estimate * (len(roles)-index))
                print(f"Booting {role} ({index+1}/{len(roles)})", flush=True)
                children[role] = launch(exe, project, scratch, role, port, players, arena)
                time.sleep(1.0)
            wait_for(lambda: all(ready(n) for n in roles), 180, "waiting for full clients")
            # Leave room for the simultaneous first build of every ragdoll.
            report["build_mib"] = available()
            guard(report["build_mib"], len(roles) * (192 + 28 * players))
            for role in roles:
                (scratch / role / "start").touch()
                if role == "server":
                    wait_for(lambda: "LEAGUE_READY" in logs[role], 60, "server start")
                    check("local_only=true" in logs[role], "server is not loopback")
                elif role != roles[-1]:
                    wait_for(lambda: f"STATE {role} queued" in logs[role], 25, f"{role} sign-in")
                print(f"Admitted {role}", flush=True)
                time.sleep(0.35)
            wait_for(lambda: len(report["results"]) == len(roles), 460 if players == 8 else 340, "rounds")
            verify(players, arena, report["results"], report["evidence"])
        finally:
            for proc, _ in children.values():
                if proc.poll() is None:
                    proc.terminate()
            for name, (proc, path) in children.items():
                proc.wait(timeout=15)
                (output / (name + ".log")).write_text(log_text(path), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--clients", type=int, choices=(4, 6, 8), nargs="+", default=[4])
    parser.add_argument("--arena", choices=("lake", "library", "greenhouse", "alchemy_lab", "graveyard", "bell_market"), default="lake")
    parser.add_argument("--logs", type=Path, help="existing parent directory for a new report folder")
    parser.add_argument("--wait", type=int, default=0, help="wait up to N seconds for stable memory before boot")
    args = parser.parse_args()
    if args.wait != 0 and not 5 <= args.wait <= 3600:
        parser.error("--wait is 0 or 5 to 3600 seconds")
    if sys.platform != "win32" or ctypes.sizeof(ctypes.c_void_p) != 8:
        parser.error("requires Windows and 64-bit Python for commit monitoring")
    project = Path(__file__).resolve().parents[1]
    exe = Path(os.environ.get("GODOT", ""))
    if not exe.is_absolute() or not exe.is_file() or not (project / "project.godot").is_file():
        parser.error("set GODOT to an absolute executable and use an imported project")
    if args.logs and not args.logs.is_dir():
        parser.error("--logs must be an existing directory")
    logs = Path(tempfile.mkdtemp(prefix="full-friends-", dir=args.logs)).resolve()
    print(f"Reports in {logs}", flush=True)
    estimate = ESTIMATE
    for count in sorted(set(args.clients)):
        folder = logs / str(count)
        folder.mkdir()
        report = {"passed": False, "status": "interrupted"}
        started = time.monotonic()
        rc = 1
        try:
            run_group(project, exe, folder, count, args.arena, estimate, report, args.wait)
            report.update(passed=True, status="passed")
            estimate = max(estimate, math.ceil(max(report["peaks_mib"].values()) * 1.2 + 64))
            rc = 0
        except Deferred as err:
            report.update(status="deferred", error=str(err))
            rc = 3
        except (OSError, ValueError, KeyError, TypeError, RuntimeError, subprocess.SubprocessError) as err:
            report.update(status="failed", error=str(err))
        finally:
            report["seconds"] = round(time.monotonic() - started, 2)
            (folder / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
            print(f"{count} clients {report['status']} in {report['seconds']}s", report.get("error", ""), flush=True)
        if rc:
            return rc
    return 0


if __name__ == "__main__":
    sys.exit(main())
