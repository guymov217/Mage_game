"""Private cup over loopback. Set GODOT to the local Godot 4.7.2 executable.

Run one referee and one to four independent clients. Each invocation creates
a new run directory under --logs, including isolated profiles and run logs.
Only the test referee supplies knockouts. Both humans and bots use the same
duel court and input path as a real private tournament.
"""

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time
from uuid import uuid4


ROLES = ("server", "alice", "bob", "cara", "dan")
RESULT = "CUP_RESULT "


def launch(role, root, run_dir, args):
    user = run_dir / role
    user.mkdir()
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "HOME"):
        env[key] = str(user)
    env.update(ORDAN_CUP_DIR=str(run_dir), ORDAN_CUP_HUMANS=str(args.humans), ORDAN_CUP_SIZE=str(args.size),
               ORDAN_DUEL_RESULTS=str(user / "reports"), ORDAN_DUEL_PASSWORD="", ORDAN_DUEL_LAUNCHER_PID="")
    command = [env.get("GODOT", "godot"), "--path", str(root), "--headless", "--max-fps", "120",
               "--", "--probe", "cup_probe", role, str(args.port)]
    log = user / "run.log"
    with log.open("xb") as stream:
        process = subprocess.Popen(command, env=env, stdout=stream, stderr=subprocess.STDOUT,
                                   creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    return process, log


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def check(results, humans, size):
    host = results["server"]
    guests = [results[key] for key in ROLES[1:humans + 1]]
    tree = host["tree"]
    rows = tree["bouts"]
    require((tree["size"], tree["humans"], tree["index"], tree["champion"]) == (size, humans, size - 1, 0)
            and len(rows) == size - 1, "wrong bracket size, last round or champion")
    require(sorted(g["me"] for g in guests) == list(range(humans)), "duplicate human seat")
    require(host["bot_drew"], "no bot started a real stroke")
    require(sorted(v for b in rows[:size // 2] for v in (b["a"], b["b"])) == list(range(size)),
            "missing or duplicate entrant")
    live = []
    for index, row in enumerate(rows):
        pair = [row["a"], row["b"]]
        if index >= size // 2:
            source = 2 * (index - size // 2)
            require(pair == [rows[source]["winner"], rows[source + 1]["winner"]], f"bad advancement at {index}")
        require(row["winner"] in pair and row["arena"] in ("courtyard", "library"), f"invalid bout {index}")
        if min(pair) >= humans:
            require(row["reason"] == "simulated", f"unresolved CPU bout {index}")
            continue
        live.append(index)
        target = 3 if index == size - 2 else 2
        winner = pair.index(min(pair))
        require(row["reason"] == "played" and row["winner"] == min(pair), f"wrong outcome at {index}")
        require(row["score"][winner] == target and row["score"][1 - winner] == 0, f"bad score at {index}")
        # Both humans and probe bots veto the Library. A double veto
        # must leave the Courtyard, including the solo training case.
        require(row["arena"] == "courtyard", f"two identical map vetoes ignored at {index}")
    require(live and live[-1] == size - 2, "missing live final")
    # At four humans in a bracket of eight, every first-round pair has a
    # human. With our scripted winners every subsequent duel has two.
    require((len(live) == len(rows)) == (humans * 2 == size), "unexpected simulation count")
    expected = [(i, n, rows[i]["arena"]) for i in live for n in range(1, 4 if i == size - 2 else 3)]
    require([tuple(r[:3]) for r in host["rounds"]] == expected and host["knockouts"] == len(expected),
            "unexpected live round sequence")
    for guest in guests:
        me = guest["me"]
        own = [i for i in live if me in (rows[i]["a"], rows[i]["b"])]
        wins = sum(row["winner"] == me for row in rows)
        require(guest["tree"] == tree and guest["points"] == wins, f"bracket or points differ for {me}")
        require(guest["vetoes"] == own and guest["drafts"] == own, f"missing or extraneous picks by {me}")
        require(guest["rounds"] == [r for r in host["rounds"] if r[0] in own], f"court mismatch for {me}")
        other = set(live) - set(own)
        require(set(guest["watched"]) == other, f"wrong spectator scoreboard updates for {me}")
    print(f"Cup passed. {humans} human clients, {size} entrants, {len(live)} live duels, "
          f"{len(rows) - len(live)} simulated duels, {len(expected)} rounds, real bot stroke, "
          "map vetoes, school bans, shared bracket and best-of-five final.")


def run(args):
    root = Path(__file__).resolve().parents[1]
    logs = args.logs.resolve()
    logs.mkdir(exist_ok=True, parents=True)
    run_dir = logs / ("run-" + uuid4().hex)
    run_dir.mkdir()
    print("Cup profiles and logs", run_dir, flush=True)
    roles = ROLES[:args.humans + 1]
    children = {}
    try:
        children["server"] = launch("server", root, run_dir, args)
        server, log = children["server"]
        deadline = time.monotonic() + 180
        while True:
            output = log.read_text(encoding="utf-8", errors="replace")
            require(server.poll() is None and "ERROR:" not in output and time.monotonic() < deadline,
                    "server startup failed\n" + output[-1500:])
            if "CUP_READY" in output:
                break
            time.sleep(0.25)
        for role in roles[1:]:
            children[role] = launch(role, root, run_dir, args)
        deadline = time.monotonic() + 750
        results = {}
        while len(results) < len(roles):
            for role, (proc, log) in children.items():
                if role in results:
                    continue
                code = proc.poll()
                output = log.read_text(encoding="utf-8", errors="replace")
                require("ERROR:" not in output and time.monotonic() < deadline,
                        f"{role} error or timeout\n" + output[-1800:])
                if code is None:
                    continue
                records = [line[len(RESULT):] for line in output.splitlines() if line.startswith(RESULT)]
                require(code == 0 and len(records) == 1, f"{role} exit {code}\n" + output[-1800:])
                record = json.loads(records[0])
                require(record["role"] == role and record["passed"], f"{role} failed: {record['reason']}")
                results[role] = record
            time.sleep(0.25)
        check(results, args.humans, args.size)
    finally:
        for proc, _ in children.values():
            if proc.poll() is None:
                proc.kill()
                proc.wait()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=27719)
    parser.add_argument("--humans", type=int, choices=range(1, 5), default=2)
    parser.add_argument("--size", type=int, choices=(8, 16), default=8)
    parser.add_argument("--logs", type=Path, required=True)
    args = parser.parse_args()
    if not 1024 <= args.port <= 65535:
        parser.error("--port must be between 1024 and 65535")
    try:
        run(args)
    except (RuntimeError, OSError, ValueError, KeyError, TypeError, IndexError) as exc:
        print("Cup probe failed:", exc, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
