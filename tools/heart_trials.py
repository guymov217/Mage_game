"""Reproduce the chapter two HUD-only trial and retain every result.

Run after importing the project. Pass a fresh folder outside the checkout.
No networking, save edits, replay injection or per-seed tuning.
"""
import argparse
import concurrent.futures
import json
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SEEDS = range(1, 13)
LIMIT = 180


def collect(folder, seed):
    log = (folder / "run.log").read_text("utf8", errors="replace").splitlines()

    def rows(tag):
        return [json.loads(line[len(tag):]) for line in log if line.startswith(tag)]

    starts = rows("POT_START ")
    results = rows("POT_RESULT ")
    if len(starts) != 1 or len(results) != 1:
        raise ValueError(f"seed {seed} needs one start and one result")
    start, row = starts[0], results[0]
    casts = rows("CAMPAIGN_CAST ")
    hints = rows("POT_HINT ")
    if any(line.startswith(("SCRIPT ERROR:", "ERROR:")) for line in log):
        raise ValueError(f"Godot errors in seed {seed}")
    if not (start["live_hud"] and start["page"] == 6 and start["seed"] == row["seed"] == seed
            and start["limit"] == row["limit_s"] == LIMIT and start["hz"] == row["hz"] == 120
            and len(casts) == row["casts"] and row["gestures"] > 0 and hints
            and start["limit_includes_tab"] and row["tabs"] == len(rows("POT_TAB ")) > 0
            and row["ticks"] + row["tab_ticks"] == row["total_ticks"]
            and all(abs(row[k] / row["hz"] - row[s]) <= 0.001 for k, s in (
                ("total_ticks","total_s"), ("ticks","elapsed_s"), ("tab_ticks","tab_s")))):
        raise ValueError(f"invalid trial evidence in seed {seed}")
    row["hint_changes"] = sum(b["goal"] != a["goal"] for a, b in zip(hints, hints[1:]))
    return row


def run(args, seed):
    folder = args.folder / (args.prefix + str(seed))
    if not args.verify_only:
        folder.mkdir(parents=True, exist_ok=False)
        env = os.environ.copy()
        for key in ("SHOW_TAB", "FILM", "AFTER", "PLAIN", "SCALE_3D"):
            env.pop(key, None)
        env.update(SEED=str(seed), SECONDS=str(LIMIT), BOSS="pot_heart")
        for key in ("APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "HOME"):
            env[key] = str(folder / key)
        with (folder / "run.log").open("wb") as log:
            subprocess.run([args.godot, "--headless", "--single-threaded-scene", "--path", ".",
                            "--fixed-fps", "120", "--", "--probe", "pot_input"],
                           cwd=ROOT, env=env, stdout=log, stderr=subprocess.STDOUT,
                           creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                           timeout=900, check=True)
    row = collect(folder, seed)
    print(f"{seed:2}  {row['outcome']}  {row['total_s']} s", flush=True)
    return row


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--godot", default=os.getenv("GODOT", "godot"))
    parser.add_argument("--jobs", type=int, default=2, choices=range(1, 7))
    parser.add_argument("--prefix", default="seed_")
    parser.add_argument("--verify-only", action="store_true")
    args = parser.parse_args()
    args.folder = args.folder.resolve()
    if ROOT == args.folder or ROOT in args.folder.parents or not args.prefix.replace("_", "").isalnum():
        parser.error("Choose a folder outside the checkout and a simple trial prefix.")
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        results = list(pool.map(lambda seed: run(args, seed), SEEDS))
    wins = sum(r["outcome"] == "win" for r in results)
    passed = wins >= 8 and all(r["outcome"] in ("win", "loss") and 0 < r["total_s"] <= LIMIT
                               and 0 < r["ticks"] <= r["total_ticks"] <= r["hz"] * LIMIT for r in results)
    report = {"boss": "pot_heart", "input": "keyboard and mouse via Godot viewport",
              "policy": "visible HUD and marked target", "wins": wins, "limit_s": LIMIT,
              "longest_s": max(r["total_s"] for r in results), "passed": passed, "trials": results}
    text = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    name = args.folder / (args.prefix + "results.json")
    if not name.exists():
        name.write_text(text, encoding="utf8")
    elif name.read_text("utf8") != text:
        raise ValueError("Results already exist and disagree with the logs.")
    print(f"{wins}/12 wins. Longest {report['longest_s']} s. Pass = {passed}")
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
