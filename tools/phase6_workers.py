"""Opt-in local Phase 6 workers. See docs/tech/phase6_soak_he.md. No game changes."""
from __future__ import annotations

import argparse
from collections import Counter, defaultdict
import ctypes
import hashlib
import json
import os
from pathlib import Path
import shutil
import statistics
import sys
import tempfile
import time

import phase6_soak as base

SCHEDULER = hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
RESERVE = 4096  # MiB left for the desktop and other applications
PER_ENGINE = 1536  # MiB of headroom per starting process, including ENet partners


def windows_headroom():
    """Minimum of physical and commit available MiB, as in full_friends."""
    if os.name == "nt":
        status = (ctypes.c_ulonglong * 8)()
        status[0] = ctypes.sizeof(status)
        try:
            if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
                return min(status[2], status[4]) // (1024 * 1024)
        except (AttributeError, OSError):
            pass
    return None


def capacity(workers, available, active, network):
    # The OS may not yet account for an engine we just started. Budget a
    # full allowance for every concurrent engine, even at a cold start.
    if network:
        if active:
            return False
        total = 2
    else:
        total = active + 1
        if total > workers:
            return False
    if available is None:
        return total <= 2
    return available >= RESERVE + PER_ENGINE * total


def diagnostics(state):
    """Read only successful full attempts. Never bless, merge or repair evidence."""
    timings = defaultdict(list)
    arenas, seats, endings = defaultdict(Counter), defaultdict(Counter), Counter()
    combinations, bosses, waves = set(), Counter(), Counter()
    slow, running, gaps = [], [], []
    for row in state["jobs"]:
        if row["status"] == "running":
            running.append({"id": row["id"], "since": row["attempts"][-1]["started_utc"]})
        if row["kind"] != "full" or row["status"] != "ok":
            continue
        attempt = row["attempts"][-1]
        if attempt["status"] != "ok":
            raise ValueError(f"Conflicting checkpoint for {row['id']}")
        r, mode, wall = attempt["result"], row["mode"], attempt["elapsed_s"]
        timings[mode].append(wall)
        seats[mode][r["players"]] += 1
        slow.append((wall, row["id"]))
        for bout in r.get("bouts", [r]):
            arenas[mode][bout["arena"]] += 1
        if mode == "coop":
            waves[r["wave"]] += 1
            combinations.add((r["players"], r["difficulty"], r["arena"]))
            for boss in r["bosses"].values():
                bosses[boss] += 1
        elif mode == "open":
            endings.update(r["causes"])
            if not r["creatures"] or not r["returns"]:
                gaps.append({"id": row["id"], "seconds": r["seconds"],
                             "creatures": r["creatures"], "returns": r["returns"]})
    times = {mode: {"jobs": len(values), "job_hours": round(sum(values) / 3600, 3),
                    "median_s": round(statistics.median(values), 2), "max_s": max(values)}
             for mode, values in timings.items()}
    return {"updated_utc": state["updated_utc"], "config": state["config"],
            "engine_sha256": state["engine_sha256"], "summary": base.summarize(state),
            "running_at_checkpoint": running, "full_only": {
                "wall_by_mode": times, "slowest_s_id": sorted(slow, reverse=True)[:5],
                "seats": seats, "arenas_cup_per_bout": arenas,
                "coop_wave_reached": waves, "coop_bosses_seen": bosses,
                "coop_distinct_seat_difficulty_arena": len(combinations),
                "open_endings": endings, "open_without_arrival_or_return": gaps}}


def eligible(state, args):
    if args.job and not any(j["id"] == args.job for j in state["jobs"]):
        raise ValueError("No such --job in this plan")
    selected = []
    for j in state["jobs"]:
        if j["status"] == "ok" or (j["status"] == "failed" and not args.retry_failed):
            continue
        if (args.job and j["id"] != args.job) or j["mode"] not in args.modes:
            continue
        if args.skip_network and j["kind"] == "net":
            continue
        if args.faults_only and j["kind"] not in ("net", "fault"):
            continue
        selected.append(j)
    return selected[:args.limit]


def checkpoint(path, state):
    # A concurrent status reader may briefly hold the old file on Windows.
    for retry in range(6):
        try:
            base.save(path, state)
            return
        except PermissionError:
            if retry == 5:
                raise
            time.sleep(0.1)


class Local:
    """One engine, one isolated profile, one attempt. Only the main loop writes."""
    def __init__(self, row, args, available):
        self.row = row
        self.proc = self.temp = None
        self.start_time = time.monotonic()
        timeout = args.timeout or (3600 if row["kind"] != "full" else
                                   43200 if row["mode"] == "cup" else 10800)
        self.attempt = {"started_utc": base.now(), "status": "running", "timeout_s": timeout,
                        "scheduler_sha256": SCHEDULER, "workers_requested": args.workers,
                        "available_mib": available}
        row["attempts"].append(self.attempt)
        row["status"] = "running"

    def start(self, exe):
        r = self.row
        self.temp = tempfile.TemporaryDirectory(prefix="o6-")
        self.home = Path(self.temp.name).resolve() / "local"
        args = ["phase6_soak", r["mode"], r["kind"], str(r["seed"]), str(r["index"])]
        self.proc = base.start_child(exe, base.ROOT, self.home, args, False)
        print(f"{r['id']} seed={r['seed']} attempt={len(r['attempts'])} pid={self.proc.pid}", flush=True)

    def poll(self):
        rc = self.proc.poll()
        if rc is None:
            text = base.output(self.home)
            if time.monotonic() - self.start_time >= self.attempt["timeout_s"]:
                raise RuntimeError("Local wall timeout\n" + text[-1200:])
            return False
        receipt = base.record(self.home, rc, base.MARK)
        if any(receipt[key] != self.row[key] for key in ("mode", "kind", "seed", "index")):
            raise RuntimeError("Different local job returned")
        self.attempt["result"] = receipt["stats"]
        return True

    def finish(self, status, error=None):
        try:
            if self.proc is not None:
                if self.proc.poll() is None:
                    self.proc.kill()
                self.proc.wait()
            if self.temp is not None:
                self.temp.cleanup()
        except OSError as exc:
            status, error = "failed", f"{error or ''} cleanup: {exc}"
        a = self.attempt
        self.row["status"] = status
        a.update(status=status, elapsed_s=round(time.monotonic()-self.start_time, 2), ended_utc=base.now())
        if error is not None:
            a["error"] = str(error)[-2000:]
        print(self.row["id"], status, a["elapsed_s"], "s", a.get("error", ""), flush=True)


def schedule(path, state, exe, args):
    waiting = eligible(state, args)
    active = []
    halt = unknown = False
    low_since = None
    try:
        while active or (waiting and not halt):
            for item in active.copy():
                stale = False
                try:
                    if not item.poll():
                        continue
                    stale = True
                    if ((base.ROOT / "override.cfg").exists()
                            or base.fingerprint(base.ROOT) != state["config"]["source_sha256"]):
                        raise RuntimeError("Source changed during the job. Use another --out directory.")
                    stale = False
                    item.finish("ok")
                except Exception as exc:
                    item.finish("failed", f"{type(exc).__name__}: {exc}")
                active.remove(item)
                checkpoint(path, state)
                if stale:
                    raise RuntimeError("Stopped scheduling on source verification failure")
                if item.row["status"] == "failed" and not args.keep_going:
                    halt = True
            if not halt and waiting and len(active) < args.workers:
                row = waiting[0]
                network = row["kind"] == "net"
                room = windows_headroom()
                if room is None and not unknown:
                    print("No Windows RAM measurement. At most two engines.", flush=True)
                    unknown = True
                if capacity(args.workers, room, len(active), network):
                    if (base.ROOT / "override.cfg").exists():
                        raise RuntimeError("Local engine overrides detected, stopping")
                    waiting.pop(0)
                    low_since = None
                    if network:
                        # Standalone, real-time host and guest, never beside a local match.
                        base.run_job(path, state, row, exe, args)
                        if row["status"] == "failed":
                            halt = not args.keep_going
                            if base.fingerprint(base.ROOT) != state["config"]["source_sha256"]:
                                raise RuntimeError("Source changed during the network job")
                    else:
                        item = Local(row, args, room)
                        active.append(item)
                        checkpoint(path, state)
                        try:
                            item.start(exe)
                        except Exception as exc:
                            item.finish("failed", f"{type(exc).__name__}: {exc}")
                            active.remove(item)
                            checkpoint(path, state)
                            halt = not args.keep_going
                    continue
                if not active:
                    if low_since is None:
                        low_since = time.monotonic()
                        print(f"Waiting for available RAM and commit ({room} MiB)", flush=True)
                    if time.monotonic()-low_since >= args.memory_wait:
                        print("Deferred for memory. Resume this checkpoint.", file=sys.stderr)
                        return 75
                    time.sleep(2)
                    continue
            if active:
                time.sleep(0.5)
    finally:
        if active:
            for item in active:
                item.finish("interrupted")
            checkpoint(path, state)
    return int(any(j["status"] == "failed" for j in state["jobs"]))


def run(path, args):
    if not (base.ROOT / "project.godot").is_file() or (base.ROOT / "override.cfg").exists():
        raise ValueError("Use an imported project without override.cfg")
    config = {"schema": 1, "profile": "full" if args.full else "smoke",
              "seed": args.seed, "games": args.games or (50 if args.full else 1),
              "source_sha256": base.fingerprint(base.ROOT)}
    state = base.load(path, config)
    eligible(state, args)
    if args.plan_only:
        checkpoint(path, state)
        print(path, json.dumps(state["summary"]))
        return 0
    exe = shutil.which(args.godot)
    if not exe or exe.lower().endswith(".console.exe"):
        raise ValueError("Set GODOT to the engine executable, not the .console.exe wrapper")
    exe = str(Path(exe).resolve())
    digest = hashlib.sha256()
    with open(exe, "rb") as engine:
        for block in iter(lambda: engine.read(1048576), b""):
            digest.update(block)
    if state["engine_sha256"] not in ("", digest.hexdigest()):
        raise ValueError("Engine changed. Use another --out directory.")
    state["engine_sha256"] = digest.hexdigest()
    checkpoint(path, state)
    result = schedule(path, state, exe, args)
    print(path, json.dumps(state["summary"]), flush=True)
    return result


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--project", type=Path, help="optional frozen copy with the same phase6_soak.py")
    profile = parser.add_mutually_exclusive_group()
    profile.add_argument("--full", action="store_true")
    profile.add_argument("--smoke", action="store_true")
    parser.add_argument("--workers", type=int, choices=range(1, 5), default=2)
    parser.add_argument("--memory-wait", type=int, default=180, help="seconds before deferring for RAM")
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--games", type=int)
    parser.add_argument("--seed", type=int, default=604021)
    parser.add_argument("--timeout", type=int)
    parser.add_argument("--modes", choices=base.MODES, nargs="+", default=base.MODES)
    parser.add_argument("--job")
    parser.add_argument("--limit", type=int)
    for name in ("status", "plan-only", "faults-only", "retry-failed", "keep-going", "skip-network"):
        parser.add_argument("--" + name, action="store_true")
    args = parser.parse_args(argv)
    out = args.out.resolve()
    path = out / "phase6.json"
    if args.status:
        print(json.dumps(diagnostics(json.loads(path.read_text("utf8"))), indent=2))
        return 0
    if not (args.full or args.smoke):
        parser.error("choose --smoke or --full explicitly")
    if not 1 <= args.seed <= 2_000_000_000 or (args.games is not None and not 1 <= args.games <= 5000):
        parser.error("seed must be 1..2000000000 and games 1..5000")
    if args.memory_wait < 0 or any(v is not None and v <= 0 for v in (args.timeout, args.limit)):
        parser.error("timeout and limit must be positive, memory-wait nonnegative")
    if args.project:
        project = args.project.resolve()
        if (project / "tools/phase6_soak.py").read_bytes() != Path(base.__file__).read_bytes():
            raise ValueError("Frozen runner differs from the installed phase6_soak.py")
        base.ROOT = project
    if out == base.ROOT or base.ROOT in out.parents or Path(__file__).resolve().parents[1] in (out, *out.parents):
        parser.error("select a run directory outside the Godot projects")
    out.mkdir(parents=True, exist_ok=True)
    with base.exclusive(out / "phase6.lock"):
        return run(path, args)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
    except (OSError, RuntimeError, ValueError, KeyError) as error:
        sys.exit(str(error))
