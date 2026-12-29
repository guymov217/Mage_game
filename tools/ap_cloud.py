"""Run AP checks on Linux after godot --headless --path . --import."""
import concurrent.futures
import itertools
import json
import os
from pathlib import Path
import re
import shlex
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
IDS = "bone_porter,behemoth,waxing,felled_tree,spark_fork,hanging_lens"
ORDERS = "necromancy+size,size+necromancy,size+blades,lightning+size,size+lightning,levitation+size"
FORMS = "bolt burst beam wall nova rune raise imbue".split()
STAGES = {
    "guards": "ordan_music_catalog,pairs_ap_remaining",
    "draw": None,
    "bones": "pairs_behemoth,pairs_bone_porter",
    "shared": "pairs_ap_provenance,necromancy_pose,pairs_wave3ap",
    "logic": None,
    "spark": "pairs_felled_tree,pairs_spark_fork",
    "lens": "pairs_hanging_lens,pairs_waxing",
    "control": "duel_controller,spell_wall,blade_wall,duel_pose",
    "bots": "pair_bot,duel_bot,bot_mixed_defense",
    "only": None, "all": None, "skip": None,
}


def arguments(stage):
    if stage == "logic":
        return ["--script", "res://tests/run_suites.gd"]
    if STAGES[stage]:
        return ["--", "--test", ",".join("test_" + s + ".gd" for s in STAGES[stage].split(","))]
    if stage == "draw":
        return ["--", "--probe", "pair_first_draw", IDS, "3"]
    pool = "--only-pairs=all" if stage == "all" else f"--{stage}-pairs={ORDERS}"
    return ["--", "--probe", "duel_bot_batch", "5", "1", "--pairs", "--count=12", pool]


def verify(stage, log):
    def rows(tag):
        return [json.loads(line[len(tag):]) for line in log.splitlines() if line.startswith(tag)]

    if stage == "draw":
        trials = rows("TRIAL ")
        expected = set(itertools.product(IDS.split(","), FORMS, [12, 24, 36]))
        actual = {(r["id"], r["form"], r["seed"]) for r in trials if r["launched"] and r["paid"] and r["exact"]}
        return len(actual), actual == expected and len(trials) == 144
    if stage == "logic":
        count = len(re.findall(r"^  ok   ", log, re.M))
        return count, count > 0 and f"{count} tests, 0 failed" in log
    if STAGES[stage]:
        expected = []
        for name in STAGES[stage].split(","):
            suite = "test_" + name
            source = (ROOT / "tests" / (suite + ".gd")).read_text()
            expected.extend(suite + "." + m for m in re.findall(r"^func (test_\w+)\(", source, re.M))
        actual = re.findall(r"^ok +([\w.]+) ", log, re.M)
        return len(actual), sorted(actual) == sorted(expected) and f"{len(actual)} passed, 0 failed" in log
    games = rows("RESULT ")
    headers = rows("START ")
    if len(headers) != 1:
        return len(games), False
    header = headers[0]
    active = set(header["active_pairs"])
    ap = set(ORDERS.split(","))
    registry = json.loads((ROOT / "data/pairs.json").read_text())
    wide = {key for key in registry if "+" in key and not key.endswith("+")}
    expected = {"only": ap, "all": wide, "skip": wide - ap}[stage]
    pool_ok = active == expected and len(header["active_pairs"]) == len(expected)
    settings = dict(tier=5, foe_tier=4, hz=120, start=1, count=12, pairs=True)
    pool_ok = pool_ok and settings.items() <= header.items()
    return len(games), pool_ok and [g["seed"] for g in games if g["ended"]] == list(range(1, 13)) and len(games) == 12


def run(stage):
    home = output / stage
    home.mkdir()
    env = os.environ.copy()
    for key in "HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_CONFIG_HOME APPDATA LOCALAPPDATA ORDAN_DUEL_RESULTS".split():
        env[key] = str(home / key)
        Path(env[key]).mkdir()
    env["ORDAN_TEST_TRACE"] = "1"
    cmd = [env.get("GODOT", "godot"), "--headless", "--single-threaded-scene", "--fixed-fps", "120",
           "--path", ".", "--log-file", str(home / "engine.log"), *arguments(stage)]
    print(stage, shlex.join(cmd), flush=True)
    start = time.monotonic()
    path = home / "output"
    with path.open("w") as stream:
        rc = subprocess.call(cmd, env=env, stdout=stream, stderr=subprocess.STDOUT)
    log = path.read_text(errors="replace")
    errors = [line for line in log.splitlines() if "ERROR:" in line or line.startswith("FAIL")]
    try:
        count, ok = verify(stage, log)
    except (KeyError, ValueError, TypeError) as exc:
        count, ok = 0, False
        errors.append(f"Invalid probe output: {exc}")
    result = dict(stage=stage, command=cmd, seconds=round(time.monotonic()-start, 3),
                  count=count, rc=rc, errors=errors, passed=ok and not rc and not errors)
    (home / "result.json").write_text(json.dumps(result, indent=2))
    print(stage, count, result["seconds"], result["passed"], flush=True)
    return result["passed"]


if __name__ == "__main__":
    os.chdir(ROOT)
    stages = sys.argv[1:] or list(STAGES)
    if len(set(stages)) != len(stages) or not set(stages) <= STAGES.keys():
        sys.exit("Choose distinct stages from " + ", ".join(STAGES))
    output = Path(tempfile.mkdtemp(prefix="ap-", dir=ROOT / ".godot"))
    print(output, flush=True)
    override = Path("override.cfg")
    with override.open("x") as cfg:
        cfg.write("[threading]\nworker_pool/max_threads=1\n")
    try:
        with concurrent.futures.ThreadPoolExecutor(4) as workers:
            results = list(workers.map(run, stages))
    finally:
        override.unlink()
    sys.exit(0 if all(results) else 1)
