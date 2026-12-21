"""Resume isolated Ordan Phase 6 local simulations. Default smoke is NOT 50 games per mode."""
from __future__ import annotations

import argparse
import contextlib
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
MODES = ("duel", "teams", "open", "coop", "cup")
MARK = "SOAK_RESULT "
PAIR = "PAIR_RESULT "


def now():
    return dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds")


def fingerprint(project):
    files = [project / "project.godot", project / "tools/phase6_soak.py"]
    for folder in ("scripts", "scenes", "data", "tests", "native"):
        files.extend(p for p in (project / folder).rglob("*")
                     if p.suffix in {".gd", ".tscn", ".tres", ".json", ".gdextension", ".dll", ".so"})
    digest = hashlib.sha256()
    for path in sorted(files):
        digest.update(path.relative_to(project).as_posix().encode("utf8") + b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def plan(profile, count, seed):
    def local(mode, kind, i):
        value = seed + 100000 * MODES.index(mode) + (90000 if kind == "fault" else i)
        return {"id": f"{kind}-{mode}-{i+1:03}", "kind": kind, "mode": mode, "index": i, "seed": value}

    jobs = [local(m, "fault", 0) for m in MODES]
    # Fixed by tests/duel_pair_probe.gd, independent of the local job seeds.
    jobs.append({"id": "net-rejoin", "kind": "net", "mode": "duel", "seed": 12, "index": 0})
    for i in range(count):
        jobs.extend(local(m, profile, i) for m in MODES)
    return jobs


def summarize(state):
    rows = state["jobs"]
    full = {m: sum(j["kind"] == "full" and j["mode"] == m and j["status"] == "ok"
                   for j in rows) for m in MODES}
    flagged = [j["id"] for j in rows if any(a["status"] == "failed" for a in j["attempts"])]
    abrupt = [j["id"] for j in rows if any(a.get("unclean_exit") for a in j["attempts"])]
    counts = {s: sum(j["status"] == s for j in rows)
              for s in ("ok", "failed", "interrupted", "running", "pending")}
    return {"jobs": counts, "full_games": full, "ever_failed": flagged, "unclean_exit": abrupt,
            "finished": counts["ok"] == len(rows),
            "all_local_checks_clean_50": counts["ok"] == len(rows) and not (flagged or abrupt) and min(full.values()) >= 50,
            "scope": "automated_local_simulation_only"}


def save(path, state):
    state["summary"] = summarize(state)
    state["updated_utc"] = now()
    temp = path.with_suffix(".tmp")
    with temp.open("w", encoding="utf8") as stream:
        json.dump(state, stream, allow_nan=False, separators=(",", ":"))
        stream.write("\n")
        stream.flush()
        os.fsync(stream.fileno())
    os.replace(temp, path)


@contextlib.contextmanager
def exclusive(path):
    # An OS lock is released on process death. A stale marker must never
    # require deleting a file or guessing whether a PID was recycled.
    with path.open("a+b") as handle:
        if handle.tell() == 0:
            handle.write(b"\0")
            handle.flush()
        handle.seek(0)
        try:
            if os.name == "nt":
                import msvcrt
                msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError as exc:
            raise RuntimeError("Another writer holds this run directory") from exc
        yield


def load(path, config):
    jobs = plan(config["profile"], config["games"], config["seed"])
    if not path.exists():
        return {"config": config, "created_utc": now(), "engine_sha256": "",
                "jobs": [dict(job, status="pending", attempts=[]) for job in jobs]}
    state = json.loads(path.read_text("utf8"))
    if state["config"] != config or len(jobs) != len(state["jobs"]):
        raise RuntimeError("Different build or plan. Select another --out directory.")
    for row, expected in zip(state["jobs"], jobs):
        if any(row[k] != v for k, v in expected.items()):
            raise RuntimeError("Unexpected job identity in checkpoint")
        if row["status"] == "running":
            row["status"] = "interrupted"
            row["attempts"][-1].update(status="interrupted", unclean_exit=True,
                                       error="Previous process stopped before checkpoint")
    return state


def start_child(exe, root, home, arguments, network):
    home.mkdir()
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith("ORDAN_")}
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME",
                "TMP", "TEMP", "TMPDIR", "ORDAN_SOAK_HOME"):
        env[key] = str(home)
    if network:
        env["ORDAN_DUEL_RESULTS"] = str(home / "reports")
    command = [exe, "--path", str(root), "--headless", "--single-threaded-scene",
               "--max-fps" if network else "--fixed-fps", "120", "--", "--probe", *arguments]
    with (home / "output.txt").open("wb") as log:
        return subprocess.Popen(command, env=env, cwd=root, stdout=log, stderr=subprocess.STDOUT,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))


def output(home):
    path = home / "output.txt"
    if path.stat().st_size > 4 * 1024 * 1024:
        raise RuntimeError(f"{home.name} exceeded the probe log budget")
    text = path.read_text(encoding="utf8", errors="replace")
    if "ERROR:" in text or "SCRIPT ERROR" in text or "FATAL:" in text:
        raise RuntimeError(f"{home.name} engine error\n{text[-1800:]}")
    return text


def record(home, rc, marker):
    text = output(home)
    hits = [line[len(marker):] for line in text.splitlines() if line.startswith(marker)]
    if len(hits) != 1:
        raise RuntimeError(f"{home.name} exit {rc}, {len(hits)} results\n{text[-1800:]}")
    result = json.loads(hits[0])
    if rc != 0 or result["passed"] is not True:
        detail = result.get("error") or result.get("reason") or text[-1600:]
        raise RuntimeError(f"{home.name} exit {rc}, {detail}")
    return result


def verify_network(folder, rows):
    host, guest = rows["host"], rows["guest"]
    if (not host["host"] or guest["host"] or not guest["reveal_restored"]
            or guest["post_drop_frames"] <= 5 or host["reason"] != guest["reason"]
            or host["round"] != guest["round"] or guest["impacts"] < 1):
        raise RuntimeError("Reconnect missing or peers disagree")
    reports = []
    for role in ("host", "guest"):
        row = rows[role]
        if row["bans"] != ["water", "earth"] or row["draft_rounds"] != row["round"]:
            raise RuntimeError("Draft failed to survive reconnect")
        files = list((folder / role / "reports").glob("Ordan_*.json"))
        if not files:
            raise RuntimeError(f"{role} report missing")
        report = json.loads(max(files, key=lambda p: p.stat().st_mtime_ns).read_text("utf8"))
        if not report["finished"] or report["evidence"]["source"] != "simulation":
            raise RuntimeError("Unfinished or mislabeled network report")
        reports.append({k: report[k] for k in ("session", "winner", "rounds", "score", "ward_hits")})
    if reports[0] != reports[1]:
        raise RuntimeError("Different guest and host reports")
    return {"rtt_ms_requested": 120, "rounds": guest["round"], "score": reports[0]["score"],
            "reveal_restored": True, "post_drop_frames": guest["post_drop_frames"], "impacts": guest["impacts"]}



def execute(exe, job, folder, timeout):
    network = job["kind"] == "net"
    children, results = {}, {}
    deadline = time.monotonic() + timeout
    try:
        if network:
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
                sock.bind(("127.0.0.1", 0))
                port = str(sock.getsockname()[1])
            base = [port, "120", "--rejoin"]
            # Real time for peer synchronization, no accelerated physics.
            children["host"] = start_child(exe, ROOT, folder / "host",
                                          ["duel_pair_probe", "host", *base, "--draft"], True)
            while "Waiting for a duelist" not in output(folder / "host"):
                if children["host"].poll() is not None or time.monotonic() >= deadline:
                    raise RuntimeError("Host did not open\n" + output(folder / "host")[-1200:])
                time.sleep(0.15)
            children["guest"] = start_child(exe, ROOT, folder / "guest",
                                           ["duel_pair_probe", "guest", *base], True)
        else:
            args = ["phase6_soak", job["mode"], job["kind"], str(job["seed"]), str(job["index"])]
            children["local"] = start_child(exe, ROOT, folder / "local", args, False)
        while len(results) < len(children):
            for role, proc in children.items():
                if role in results:
                    continue
                home = folder / role
                rc = proc.poll()
                if rc is not None:
                    results[role] = record(home, rc, PAIR if network else MARK)
                elif time.monotonic() >= deadline:
                    raise RuntimeError(f"{role} wall timeout at {timeout}s\n" + output(home)[-1200:])
                else:
                    output(home)
            if len(results) < len(children):
                time.sleep(0.25 if network else 0.5)
        if network:
            return verify_network(folder, results)
        row = results["local"]
        if any(row[key] != job[key] for key in ("mode", "kind", "seed", "index")):
            raise RuntimeError("Different local job returned")
        return row["stats"]
    finally:
        for proc in children.values():
            if proc.poll() is None:
                proc.kill()
            proc.wait()


def run_job(path, state, job, exe, args):
    timeout = args.timeout or (240 if job["kind"] == "net" else
                               3600 if job["kind"] != "full" else
                               43200 if job["mode"] == "cup" else 10800)
    started = time.monotonic()
    attempt = {"started_utc": now(), "status": "running", "timeout_s": timeout}
    job["attempts"].append(attempt)
    job["status"] = "running"
    save(path, state)
    print(f"{job['id']} seed={job['seed']} attempt={len(job['attempts'])}", end=" ", flush=True)
    try:
        with tempfile.TemporaryDirectory(prefix="o6-") as temp:
            attempt["result"] = execute(exe, job, Path(temp).resolve(), timeout)
        if fingerprint(ROOT) != state["config"]["source_sha256"]:
            raise RuntimeError("Source changed during the job. Use another --out directory.")
        attempt["status"] = "ok"
    except KeyboardInterrupt:
        attempt["status"] = "interrupted"
        raise
    except Exception as exc:
        attempt.update(status="failed", error=f"{type(exc).__name__}: {str(exc)[-2000:]}")
    finally:
        job["status"] = attempt["status"]
        attempt.update(elapsed_s=round(time.monotonic() - started, 2), ended_utc=now())
        save(path, state)
        print(job["status"], attempt["elapsed_s"], "s", flush=True)
        if "error" in attempt:
            print(attempt["error"], file=sys.stderr)


def run(args, path):
    config = {"schema": 1, "profile": "full" if args.full else "smoke",
              "seed": args.seed, "games": args.games or (50 if args.full else 1),
              "source_sha256": fingerprint(ROOT)}
    state = load(path, config)
    if args.job and args.job not in {row["id"] for row in state["jobs"]}:
        raise RuntimeError("No such --job in this plan")
    save(path, state)
    if args.plan_only:
        print(path, json.dumps(state["summary"]))
        return 0
    exe = shutil.which(args.godot)
    if not exe or exe.lower().endswith(".console.exe"):
        raise RuntimeError("Set GODOT to the engine executable, not the .console.exe wrapper")
    exe = str(Path(exe).resolve())
    binary = hashlib.sha256()
    with open(exe, "rb") as engine:
        for block in iter(lambda: engine.read(1048576), b""):
            binary.update(block)
    if state["engine_sha256"] not in ("", binary.hexdigest()):
        raise RuntimeError("Engine changed. Use another --out directory.")
    state["engine_sha256"] = binary.hexdigest()
    attempted = 0
    for row in state["jobs"]:
        if args.job and row["id"] != args.job:
            continue
        if row["mode"] not in args.modes or (args.skip_network and row["kind"] == "net"):
            continue
        if args.faults_only and row["kind"] not in ("net", "fault"):
            continue
        if row["status"] == "ok" or (row["status"] == "failed" and not args.retry_failed):
            continue
        run_job(path, state, row, exe, args)
        attempted += 1
        if row["status"] == "failed" and not args.keep_going:
            break
        if args.limit and attempted >= args.limit:
            break
    print(path, json.dumps(state["summary"]), flush=True)
    return int(state["summary"]["jobs"]["failed"] > 0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True, type=Path, help="persistent run directory outside the project")
    profile = parser.add_mutually_exclusive_group()
    profile.add_argument("--smoke", action="store_true", help="shortened cases and injected outcomes (default)")
    profile.add_argument("--full", action="store_true", help="unmodified games, default 50 per mode")
    parser.add_argument("--games", type=int, help="games per mode (default 1 smoke or 50 full)")
    parser.add_argument("--seed", type=int, default=604021)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--timeout", type=int, help="override wall seconds per job")
    parser.add_argument("--modes", choices=MODES, nargs="+", default=MODES)
    parser.add_argument("--faults-only", action="store_true", help="departures, no-shows and reconnect")
    parser.add_argument("--skip-network", action="store_true", help="leave the real host/guest job pending")
    parser.add_argument("--job", help="run a particular pending job, e.g. full-cup-007 or net-rejoin")
    parser.add_argument("--retry-failed", action="store_true", help="retry failures, retaining their history")
    parser.add_argument("--keep-going", action="store_true", help="continue after a failed attempt")
    parser.add_argument("--limit", type=int, help="stop after N attempts, resume with the same plan")
    parser.add_argument("--plan-only", action="store_true", help="create or validate a checkpoint without Godot")
    parser.add_argument("--status", action="store_true", help="print summary without acquiring the writer lock")
    args = parser.parse_args()
    if not 1 <= args.seed <= 2_000_000_000 or (args.games is not None and not 1 <= args.games <= 5000):
        parser.error("seed must be 1..2000000000 and games 1..5000")
    if any(v is not None and v <= 0 for v in (args.timeout, args.limit)):
        parser.error("timeout and limit must be positive")
    out = args.out.resolve()
    path = out / "phase6.json"
    if args.status:
        state = json.loads(path.read_text("utf8"))
        print(json.dumps(state["summary"]))
        return 0
    if out == ROOT or ROOT in out.parents:
        parser.error("select a run directory outside the Godot project")
    out.mkdir(parents=True, exist_ok=True)
    with exclusive(out / "phase6.lock"):
        return run(args, path)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
    except (OSError, RuntimeError, ValueError, KeyError) as error:
        sys.exit(str(error))
