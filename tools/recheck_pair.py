"""Front-load a spell failure without changing the normal gate or the game's save."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
from threading import Timer

ROOT = Path(__file__).resolve().parents[1]
CASE = re.compile(r"test_[a-z0-9_]+\.test_[A-Za-z0-9_]+")
SUITE = re.compile(r"test_[a-z0-9_]+")
DRAW = re.compile(r"[a-z0-9_]+")
BAD = ("SCRIPT ERROR:", "ERROR:", "FATAL:", "FAIL ")


def plan(args):
    cases = list(args.first)
    draws = [tuple(row) for row in args.draw]
    for path in args.log:
        for line in path.read_text(encoding="utf-8-sig").splitlines():
            if line.startswith("FAIL "):
                case = line.split()[1]
                if not CASE.fullmatch(case):
                    raise ValueError(f"Cannot isolate a compile or setup error in {path}")
                cases.append(case)
            elif line.startswith(("TRIAL ", "DIAG_ONLY ")):
                row = json.loads(line.split(" ", 1)[1])
                if not all(row[k] is True for k in ("paid", "exact", "launched")):
                    draws.append((row["id"], row["form"], str(row["seed"])))
    draws = list(dict.fromkeys(draws))
    cases = list(dict.fromkeys(cases))
    if not (cases or draws):
        raise ValueError("No failed cases or drawings selected")
    for key, form, seed in draws:
        if not DRAW.fullmatch(key) or not DRAW.fullmatch(form) or seed not in ("12", "24", "36"):
            raise ValueError(f"Invalid replay {key} {form} {seed}")
    if not all(CASE.fullmatch(k) for k in cases):
        raise ValueError("Use test_suite.test_method for --first")
    suites = list(dict.fromkeys([c.split(".")[0] for c in cases] + args.include))
    expected = set()
    for name in suites:
        if not SUITE.fullmatch(name):
            raise ValueError(f"Invalid suite {name}")
        source = (ROOT / "tests" / (name + ".gd")).read_text("utf-8")
        methods = re.findall(r"(?m)^func (test_\w+)\(", source)
        if not methods:
            raise ValueError(f"Empty suite {name}")
        expected.update(name + "." + method for method in methods)
    missing = set(cases) - expected
    if missing:
        raise ValueError(f"Unknown cases {sorted(missing)}")
    return draws, cases, suites, expected


def run(exe, request, first, verify, timeout):
    with tempfile.TemporaryDirectory(prefix="ordan-recheck-") as tmp:
        env = dict(os.environ, APPDATA=tmp, LOCALAPPDATA=tmp, XDG_DATA_HOME=tmp,
                   XDG_CACHE_HOME=tmp, ORDAN_TEST_TRACE="1", ORDAN_TEST_FIRST=",".join(first))
        cmd = [exe, "--headless", "--single-threaded-scene", "--path", str(ROOT),
               "--fixed-fps", "120", "--", *request]
        start = time.monotonic()
        lines = []
        with subprocess.Popen(cmd, cwd=ROOT, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              text=True, encoding="utf-8", errors="replace",
                              creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)) as proc:
            timer = Timer(timeout, proc.kill)
            timer.start()
            try:
                for line in proc.stdout:
                    line = line.rstrip()
                    lines.append(line)
                    print(line, flush=True)
                    if line.startswith("DIAG_ONLY ") or (
                            line.startswith(("ok   ", "FAIL ")) and line.split()[1] in first):
                        print(f"Feedback after {time.monotonic() - start:.2f}s", flush=True)
                proc.wait()
            finally:
                timer.cancel()
                timer.join()
        print(f"Completed in {time.monotonic() - start:.2f}s", flush=True)
        if proc.returncode != 0:
            print(f"Godot exited with code {proc.returncode} (limit {timeout}s)", file=sys.stderr)
            return False
        return not any(s.startswith(BAD) for s in lines) and verify(lines)


def confirm_draws(lines, requested):
    rows = [json.loads(s[10:]) for s in lines if s.startswith("DIAG_ONLY ")]
    return ([(q["id"], q["form"], str(q["seed"])) for q in rows] == requested
            and all(q[k] is True for q in rows for k in ("exact", "paid", "launched"))
            and not any(s.startswith("TRIAL ") for s in lines))


def confirm_cases(lines, expected, priority):
    ran = [s.split()[1] for s in lines if s.startswith("ok   ")]
    if not ran or len(ran) != len(expected) or set(ran) != expected:
        return False
    suites = list(dict.fromkeys(name.split(".")[0] for name in priority))
    order = list(dict.fromkeys(name.split(".")[0] for name in ran))
    if order[:len(suites)] != suites:
        return False
    for suite in suites:
        names = [name for name in ran if name.startswith(suite + ".")]
        wanted = {name for name in priority if name.startswith(suite + ".")}
        if set(names[:len(wanted)]) != wanted:
            return False
    summaries = [s for s in lines if re.fullmatch(r"\d+ passed, \d+ failed", s)]
    return summaries == [f"{len(ran)} passed, 0 failed"]


def replay(args):
    draws, cases, suites, expected = plan(args)
    files = ",".join(k + ".gd" for k in suites)
    if draws:
        req = ["--probe", "pair_first_once", *(v for row in draws for v in row)]
        if suites:
            req.extend(["--then-suites", files])
    else:
        req = ["--test", files]

    def verify(lines):
        return (confirm_draws(lines, draws)
                and (not suites or confirm_cases(lines, expected, cases)))

    return run(args.godot, req, cases, verify, args.timeout)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--draw", nargs=3, action="append", default=[], metavar=("ID", "FORM", "SEED"))
    ap.add_argument("--first", action="append", default=[], help="test_suite.test_method")
    ap.add_argument("--include", action="append", default=[], help="additional full test suite")
    ap.add_argument("--log", type=Path, action="append", default=[], help="read failed attempts from a Godot log")
    ap.add_argument("--timeout", type=int, default=3200, help="wall time limit for this Godot process in seconds")
    args = ap.parse_args()
    if args.timeout < 1:
        ap.error("timeout must be positive")
    try:
        return 0 if replay(args) else 1
    except (OSError, KeyError, ValueError, IndexError, TypeError) as exc:
        print(f"Cannot verify replay. {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
