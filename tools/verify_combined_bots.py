"""Run once after import in a dedicated Linux checkout. Audit again with --audit DIR."""
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
AQ = "size+levitation,metal+size,size+psychic,psychic+size,size+metal,shadow+size".split(",")
AR = "arcane+size,life+size,size+shadow,size+life,size+blood,blood+size".split(",")
BOOK = {k for k in json.loads((ROOT / "data/pairs.json").read_text()) if "+" in k and not k.endswith("+")}
POOLS = {"onlyAQ": AQ, "onlyAR": AR, "full": [], "skipAQ": AQ, "skipAR": AR}
JOBS = [(name, 1, 12) for name in ("onlyAQ", "onlyAR", "full")]
JOBS += [(name, first, 4) for first in (1, 5, 9) for name in ("skipAQ", "skipAR")]


def active(name):
    orders = set(POOLS[name])
    return orders if name.startswith("only") else BOOK - orders


def run(job):
    name, first, count = job
    home = output / f"{name}-{first}"
    home.mkdir()
    env = os.environ.copy()
    for key in "HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_CONFIG_HOME APPDATA LOCALAPPDATA ORDAN_DUEL_RESULTS".split():
        (home / key).mkdir()
        env[key] = str(home / key)
    env["ORDAN_TEST_TRACE"] = "1"
    mode = "skip" if name.startswith("skip") else "only"
    selection = ",".join(POOLS[name]) or "all"
    cmd = [env.get("GODOT", "godot"), "--headless", "--single-threaded-scene", "--fixed-fps", "120",
           "--path", ".", "--log-file", str(home / "engine.log"), "--", "--probe", "duel_bot_batch",
           "5", str(first), "--pairs", f"--count={count}", f"--{mode}-pairs={selection}"]
    print("start", home.name, flush=True)
    start = time.monotonic()
    with (home / "output").open("x") as stream:
        rc = subprocess.call(cmd, env=env, stdout=stream, stderr=subprocess.STDOUT)
    meta = dict(command=cmd, rc=rc, seconds=round(time.monotonic() - start, 3))
    (home / "run.json").write_text(json.dumps(meta))
    print("exit", home.name, rc, meta["seconds"], flush=True)
    return rc


def launch():
    if len(AQ + AR) != len(set(AQ + AR)) or not set(AQ + AR) <= BOOK:
        sys.exit("Check registry")
    version = subprocess.check_output([os.getenv("GODOT", "godot"), "--version"], text=True)
    if not version.startswith("4.7.2.stable.official.ed1daf0bf"):
        sys.exit(version)
    workers = min(4, len(os.sched_getaffinity(0)))
    limit = Path("/sys/fs/cgroup/cpu.max")
    if limit.exists():
        quota, period = limit.read_text().split()
        if quota != "max":
            workers = min(workers, max(1, int(quota) // int(period)))
    override = ROOT / "override.cfg"
    with override.open("x") as cfg:
        cfg.write("[threading]\nworker_pool/max_threads=1\n")
    try:
        with ThreadPoolExecutor(workers) as pool:
            codes = list(pool.map(run, JOBS))
    finally:
        override.unlink()
    if any(codes):
        sys.exit("Probe failed, inspect logs")



def check(ok, context):
    if not ok:
        raise ValueError(context)


def read_job(job):
    name, first, count = job
    home = output / f"{name}-{first}"
    meta = json.loads((home / "run.json").read_text())
    check(meta["rc"] == 0, home)
    log = (home / "output").read_text()
    check(log == (home / "engine.log").read_text(), f"{home} logs differ")
    lines = [line for line in log.splitlines() if line.strip()]
    check(len(lines) == 2 + 2 * count and lines[0].startswith("Godot Engine v4.7.2.stable.official.ed1daf0bf")
          and lines[1].startswith("START "), f"{home} unexpected log")
    header = json.loads(lines[1][6:])
    check(sorted(header.pop("active_pairs")) == sorted(active(name)), f"{home} registry")
    check(header == dict(beginner=False, count=count, foe_tier=4, hz=120, pairs=True,
                         seconds=90, start=first, tier=5), f"{home} settings")
    games = []
    for seed, summary, line in zip(range(first, first + count), lines[2::2], lines[3::2], strict=True):
        check(summary.startswith(f"duel 5 / 4 seed {seed} t ") and line.startswith("RESULT "), summary)
        game = json.loads(line[7:])
        check(game["seed"] == seed and game["ended"] is True and game["winner_slot"] in (-1, 0, 1)
              and f' winner {game["winner_slot"]} ({game["cause"]}) ' in summary, (home, seed))
        for field in ("planned", "pairs", "pair_contacts"):
            check(len(game[field]) == 2, (home, seed, field))
            for seat in game[field]:
                for key, value in seat.items():
                    order, _, suffix = key.partition(" ")
                    check(order in active(name) and (not suffix or field == "pairs" and suffix in ("hits", "dmg"))
                          and (suffix == "dmg" or type(value) is int and value >= 0), (home, seed, key, value))
        games.append(game)
    return games


def counts(games, orders):
    plans, launches, hits = 0, 0, 0
    for game in games:
        for planned, pairs in zip(game["planned"], game["pairs"], strict=True):
            for order in orders:
                plans += planned.get(order, 0)
                launches += pairs.get(order, 0)
                hits += pairs.get(order + " hits", 0)
    return f"{plans}/{launches}/{hits}"


def audit(names):
    pools = {}
    for name in names:
        games = [g for job in JOBS if job[0] == name for g in read_job(job)]
        check([g["seed"] for g in games] == list(range(1, 13)), name)
        pools[name] = games
        wins = Counter(g["winner_slot"] for g in games)
        causes = Counter(g["cause"] for g in games)
        print(f"| {name} | {len(active(name))} | {len(games)} | {wins[0]}/{wins[1]}/{wins[-1]} |",
              counts(games, BOOK), "|", ", ".join(f"{k} {v}" for k, v in sorted(causes.items())), "|")
    for order in AQ + AR:
        print("|", order, "|", " | ".join(counts(games, [order]) if order in active(name) else "—"
                                         for name, games in pools.items()), "|")


if __name__ == "__main__":
    os.chdir(ROOT)
    if len(sys.argv) == 1:
        output = Path(tempfile.mkdtemp(prefix="combined-bots-", dir="/tmp"))
        print(output, flush=True)
        launch()
        audit(POOLS)
    elif len(sys.argv) == 3 and sys.argv[1] in ("--audit", "--restricted"):
        output = Path(sys.argv[2])
        audit(POOLS if sys.argv[1] == "--audit" else ("onlyAQ", "onlyAR"))
    else:
        sys.exit(__doc__)
