#!/usr/bin/env python3
"""Smoke-test a trusted local Ordan portable bundle on its native host. Python 3.10+."""
from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import os
from pathlib import Path
import platform
import re
import subprocess
import sys

import portable_build as pack
import qa_coverage as qa


ROOT = Path(__file__).resolve().parents[1]
HOST = {"linux": "linux", "win32": "windows"}.get(sys.platform)
BOT = ("--duel-bot", "1", "7")
# The bow ends after three seconds. The co-op gate opens two seconds later.
FIGHT = 420
WAVE_ONE = 690


@dataclass(frozen=True)
class Mode:
    name: str
    flags: tuple[str, ...]
    receipt: str | None = None
    arena: str = "courtyard"
    players: int = 1
    frames: int = 60
    room: int = -1
    difficulty: int = 0


def duel(name, options, mode, arena, players):
    return Mode(name, BOT + options + ("--duel-map", arena), mode, arena, players, FIGHT)


# All user-supplied names select a fixed offline command, never extra flags.
SCENES = (
    Mode("practice", ("--lab",), "practice", frames=120),
    Mode("lesson", ("--lesson",), "lesson", frames=120),
    Mode("spell-practice", ("--spell-practice",), "spell_practice"),
    Mode("trial", ("--trials", "ink_drops"), "trial", room=0),
    duel("duel", (), "duel", "courtyard", 2),
    duel("school-lab", ("--duel-party", "--school-lab"), "school_lab", "library", 2),
    duel("party", ("--duel-party", "--duel-friends", "4"), "party", "greenhouse", 4),
    duel("teams", ("--duel-teams", "--duel-friends", "6"), "teams", "alchemy_lab", 6),
    duel("open", ("--duel-open", "--duel-friends", "8"), "open_arena", "graveyard", 8),
    Mode("coop", ("--duel-coop", "2", "--duel-map", "lake"), "coop", "lake", 1, WAVE_ONE, difficulty=2),
)
# Launch route and observed screen are checked independently. Fresh ordinary
# and forced first runs both open on the language picker.
EXPECTED_SCREENS = {"boot": "language", "first-run": "language", "title": "title",
                    "maker": "maker", "hub": "hub", "grimoire": "grimoire", "demo": "language"}
STARTUP = tuple(Mode(name, () if name == "boot" else ("--" + name,)) for name in EXPECTED_SCREENS)
MODES = {mode.name: mode for mode in SCENES + STARTUP}
require = pack.require


def trial_ids(root):
    ids = [row["id"] for row in pack.read_json(root / "data/creatures/encounters.json")["encounters"]]
    require(ids and ids[0] == "ink_drops" and len(set(ids)) == len(ids)
            and all(re.fullmatch("[a-z][a-z0-9_]*", name) for name in ids), "Unexpected trial catalogue")
    return ids


def select(names, trials, all_trials, roster):
    modes = [MODES[name] for name in (names or [])]
    if not modes and not trials and not all_trials:
        modes = list(SCENES + STARTUP)
    for id_ in (roster if all_trials else trials or []):
        require(id_ in roster, f"Unknown trial {id_}")
        modes.append(Mode("trial-" + id_, ("--trials", id_), "trial", room=roster.index(id_)))
    require(len({m.flags for m in modes}) == len(modes), "Duplicate mode or trial requested")
    return modes


def preflight(bundle, out):
    require(HOST is not None and platform.machine().lower() in {"x86_64", "amd64"},
            "Use Windows or Linux x86-64 on the target machine")
    require(not out.exists() and not out.is_relative_to(bundle) and not out.is_relative_to(ROOT),
            "Choose a new report folder outside the project and bundle")
    manifest = pack.read_json(bundle / pack.MANIFEST)
    require(manifest["platform"] == HOST, f"Use the {HOST} bundle on this host")
    # Reuse the complete transfer check: release executable, library, PCK,
    # credits, no extras, declared music list and all file digests.
    pack.verify(bundle)
    exe = bundle / pack.ENGINE[HOST][2]
    require(os.access(exe, os.X_OK), f"Missing executable permission on {exe.name}")
    return exe, manifest


def private_env(profile):
    # No parent ORDAN settings, debug options, Steam IDs, test lobbies,
    # music substitutions, loader overrides or previous player's profile.
    keep = {"SYSTEMROOT", "WINDIR", "SYSTEMDRIVE", "COMSPEC", "PATH", "PATHEXT", "LANG", "LC_ALL", "TZ"}
    env = {k: v for k, v in os.environ.items() if k.upper() in keep}
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME",
                "XDG_CACHE_HOME", "XDG_STATE_HOME", "TMPDIR", "TEMP", "TMP"):
        path = profile / key
        path.mkdir(parents=True, exist_ok=False)
        env[key] = str(path)
    if HOST == "linux":
        runtime = profile / "runtime"
        runtime.mkdir(mode=0o700)
        env["XDG_RUNTIME_DIR"] = str(runtime)
    env.update(ORDAN_QA_CAPTURE="script", ORDAN_QA_SCREEN="1", ORDAN_MUSIC_TRACE="1")
    return env


def read_logs(folder):
    lines = set()
    for path in folder.rglob("*.log"):
        require(not path.is_symlink() and path.stat().st_size <= 16 * 1024 * 1024, "Invalid engine log")
        lines.update(path.read_text("utf-8", errors="replace").splitlines())
    cues = set()
    for line in lines:
        require(not re.search(r"\b(?:ERROR|FATAL|PANIC):|SCRIPT ERROR|CRASH HANDLER|segmentation fault|"
                              r"cannot open (?:dynamic|shared) library|failed to load (?:resource|extension)|"
                              r"ObjectDB instances leaked|WRECKSMITH|art/audio/music", line, re.I),
                "Engine or asset error, inspect the mode's logs")
        if "ORDAN_SCORE" in line:
            match = re.search(r"\bORDAN_SCORE\s+(\S+)\s+at\s+", line)
            require(match and match.group(1) in pack.MUSIC, "Unexpected music trace")
            cues.add(match.group(1))
    require(any(f"Godot Engine v{pack.VERSION}" in line for line in lines),
            "Missing expected engine banner in the native logs")
    return {"traced_cues": sorted(cues), "warning_lines": sum("WARNING:" in line for line in lines)}


def receipt(profile, mode, catalogue):
    paths = list(profile.rglob("session-*.jsonl"))
    require(len(paths) == 1 and paths[0].parent.name == "qa_coverage", "Expected one new QA receipt")
    path = paths[0]
    require(path.resolve().is_relative_to(profile.resolve()), "QA receipt outside fresh profile")
    session = qa.read_session(path, catalogue)
    # qa.read_session can summarize incomplete field sessions. Here require
    # the entire file and the observer's explicit end record, no partial tail.
    raw = path.read_bytes()
    require(raw.endswith(b"\n"), "Truncated QA receipt")
    events = [json.loads(line) for line in raw.splitlines()]
    require(events[0]["declared"] == "script" and events[0]["automated"] is True
            and session["source"] == "automation" and session["ended"] and events[-1]["event"] == "end",
            "Incomplete or non-script session")
    require(not session["actions"] and not session["spells"] and not session["wins"],
            "Unexpected player input or progress during smoke run")
    sequence = [e["event"] for e in events if e["event"] != "script"]
    proof = {"session": session["id"]}
    if mode.receipt is None:
        require(sequence == ["session", "screen", "end"] and not session["runs"],
                "Missing or unexpected screen evidence. Use a bundle with the current QA observer")
        expected = {"entry": mode.name.replace("-", "_"), "screen": EXPECTED_SCREENS[mode.name]}
        require(session["screen"] == expected,
                f"Expected {expected['entry']} to open {expected['screen']}, got {session['screen']}")
        return {**proof, "evidence": "screen_ready", **expected}

    expected = ["session", "start"] + (["wave"] if mode.receipt == "coop" else []) + ["result", "end"]
    require(sequence == expected and len(session["runs"]) == 1, "Missing or unexpected room events")
    run = session["runs"][0]
    require(run["mode"] == mode.receipt and run["arena"] == mode.arena and run["size"] == mode.players
            and not run["network"] and run["difficulty"] == mode.difficulty and run["result"] == "left"
            and not run["played"] and not run["releases"], "Unexpected room, participant count or result")
    start = next(e for e in events if e["event"] == "start")
    if mode.room >= 0:
        require(start.get("room") == mode.room and start.get("beat") == -1, "Wrong free trial")
        proof["trial"] = mode.flags[-1]
    if mode.players > 1 or mode.receipt == "coop":
        require(start.get("network") is False and start.get("players") == mode.players, "Missing offline seat proof")
    if mode.receipt == "coop":
        require(run["waves"] == {1} and not run["cleared"], "Expected first co-op wave only")
        proof.update(wave=1, difficulty=mode.difficulty)
    proof.update(evidence="room_start", mode=mode.receipt, arena=mode.arena, players=mode.players)
    return proof


def launch(exe, folder, mode, catalogue, timeout):
    profile = folder / "profile"
    folder.mkdir()
    env = private_env(profile)
    cmd = [str(exe), "--headless", "--single-threaded-scene", "--fixed-fps", "120",
           "--quit-after", str(mode.frames), "--log-file", str(folder / "engine.log"), "--", *mode.flags]
    with (folder / "console.log").open("xb") as console:
        proc = subprocess.run(cmd, cwd=exe.parent, env=env, timeout=timeout,
                              stdin=subprocess.DEVNULL, stdout=console, stderr=subprocess.STDOUT,
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    require(proc.returncode == 0, f"Native process exited with {proc.returncode}")
    log = read_logs(folder)
    return {**receipt(profile, mode, catalogue), **log}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle", required=True, type=Path, help="trusted windows/ or linux/ portable folder")
    parser.add_argument("--out", required=True, type=Path, help="new local report folder")
    parser.add_argument("--mode", choices=MODES, action="append", help="select an offline entry, repeatable")
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--trial", action="append", help="specific free trial id, repeatable")
    group.add_argument("--all-trials", action="store_true", help="test all free trials in the checkout catalogue")
    parser.add_argument("--timeout", type=int, default=120, help="wall seconds per process")
    args = parser.parse_args(argv)
    bundle = args.bundle.resolve()
    out = args.out.resolve()
    try:
        require(args.timeout > 0, "Timeout must be positive")
        modes = select(args.mode, args.trial, args.all_trials, trial_ids(ROOT))
        catalogue = qa.catalogue(ROOT)
        exe, manifest = preflight(bundle, out)
        out.mkdir(parents=True, exist_ok=False)
        report = {"platform": HOST, "engine": pack.VERSION, "pack_sha256": manifest["files"]["Ordan.pck"],
                  "manifest_music_count": len(manifest["music"]), "requested": [m.name for m in modes],
                  "scope": "offline automated room and UI state checks, no gameplay, rendering or audio assessment", "results": [],
                  "verified_again": False}
        summary = out / "summary.json"
        pack.write_json(summary, report)
        sessions = set()
        for mode in modes:
            print(f"Checking {mode.name}", flush=True)
            try:
                result = launch(exe, out / mode.name, mode, catalogue, args.timeout)
                require(result["session"] not in sessions, "Repeated session id")
                sessions.add(result["session"])
            except subprocess.TimeoutExpired:
                result = {"error": f"Timed out after {args.timeout} seconds"}
            except (OSError, ValueError, KeyError, TypeError, AttributeError, RecursionError) as exc:
                result = {"error": str(exc)}
            report["results"].append({"name": mode.name, **result})
            pack.write_json(summary, report)
            print(" ", result.get("error", result.get("evidence")), flush=True)

        require(pack.read_json(bundle / pack.MANIFEST) == manifest, "Manifest changed during the check")
        pack.verify(bundle)
        report["verified_again"] = True
        pack.write_json(summary, report)
        rooms = sum(item.get("evidence") == "room_start" for item in report["results"])
        screens = sum(item.get("evidence") == "screen_ready" for item in report["results"])
        failures = len(modes) - rooms - screens
        print(f"{rooms} room starts, {screens} screens ready, {failures} failures. {summary}")
        return int(failures > 0)
    except (OSError, ValueError, TypeError, KeyError, AttributeError, RecursionError) as exc:
        print(f"Smoke check failed. {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
