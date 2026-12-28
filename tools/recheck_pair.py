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
RAW_ERROR = ("SCRIPT ERROR:", "ERROR:", "FATAL:")
BAD = RAW_ERROR + ("FAIL ",)
TRACE = re.compile(rf"\[test\] ({CASE.pattern}) (reset save|replace world|release previous world|call|cleanup)")
SUMMARY = re.compile(r"\d+ passed, (\d+) failed")
DIAG_SUMMARY = re.compile(r"DIAG_TOTAL ok=\d+ failures=(\d+)")


def plan(args):
    cases = list(args.first)
    draws = [tuple(row) for row in args.draw]
    for path in args.log:
        setup = active = None
        reported = failed = False
        for number, line in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
            where = f"{path}:{number}"
            # A new session, drawing or summary must not hide a dead test.
            # The runner counts individual assertions, not failing methods.
            summary = SUMMARY.fullmatch(line) or DIAG_SUMMARY.fullmatch(line)
            if summary or line.startswith(("Godot Engine ", "DIAG_METHODS_ONLY", "TRIAL ", "DIAG_ONLY ")):
                if setup or (active and not reported):
                    raise ValueError(f"Unfinished method {setup or active} before {where}")
                active = None
                if summary or line.startswith("Godot Engine "):
                    if summary and int(summary[1]) and not failed:
                        raise ValueError(f"Unattributed failure summary at {where}")
                    failed = False
                    continue
            # Only a call opens a method. Setup errors are not its result.
            if line.startswith("[test]"):
                marker = TRACE.fullmatch(line)
                if not marker or (setup and setup != marker[1]):
                    raise ValueError(f"Invalid setup or trace at {where}")
                key, phase = marker.groups()
                if phase == "cleanup" and active == key:
                    continue
                if active or phase == "cleanup":
                    raise ValueError(f"Overlapping method traces at {where}")
                if phase == "call":
                    setup, active, reported = None, key, False
                else:
                    setup = key
            elif line.startswith(RAW_ERROR):
                if active is None:
                    raise ValueError(f"Cannot isolate an engine error at {where}")
                cases.append(active)
                reported = failed = True
            elif line.startswith(("FAIL ", "ok   ", "DIAG_OK ")):
                result = line.split()
                if len(result) < 2 or not CASE.fullmatch(result[1]):
                    raise ValueError(f"Cannot isolate a compile or setup error at {where}")
                if setup or (active and result[1] != active):
                    raise ValueError(f"Mismatched method result at {where}")
                active = None
                if result[0] == "FAIL":
                    cases.append(result[1])
                    failed = True
            elif line.startswith(("TRIAL ", "DIAG_ONLY ")):
                row = json.loads(line.split(" ", 1)[1])
                if not all(row[k] is True for k in ("paid", "exact", "launched")):
                    draws.append((row["id"], row["form"], str(row["seed"])))
                    # Only a mixed diagnostic adds a failed drawing to the runner.
                    if line.startswith("DIAG_ONLY "):
                        failed = True
        # A fatal engine error can terminate without a result. That precise
        # method must already have been captured from this invocation.
        if setup or (active and not reported):
            raise ValueError(f"Unfinished method {setup or active} in {path}")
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
        env.pop("ORDAN_QA_CAPTURE", None)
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
                            line.startswith(("ok   ", "DIAG_OK ", "FAIL ")) and line.split()[1] in first):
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


def confirm_draw_only(lines, requested):
    for line in lines:
        if line.startswith("DIAG_ONLY "):
            continue
        if line.startswith(BAD + ("DIAG_", "ok ", "[test]", "TRIAL ")) or SUMMARY.fullmatch(line):
            return False
    return confirm_draws(lines, requested)


def confirm_selected(lines, priority):
    """Require one strictly partial run, every selected case once and no full gate."""
    if not priority or any(s.startswith(BAD + ("ok   ", "TRIAL ")) or
                           re.fullmatch(r"\d+ passed, \d+ failed", s) for s in lines):
        return False
    records = [s for s in lines if s.startswith("DIAG_") and not s.startswith("DIAG_ONLY ")]
    if (len(records) != len(priority) + 2 or records[0] != "DIAG_METHODS_ONLY"
            or records[-1] != f"DIAG_TOTAL ok={len(priority)} failures=0"):
        return False
    if any(s.startswith("DIAG_ONLY ") for s in lines[lines.index(records[0]):]):
        return False
    ran = []
    for line in records[1:-1]:
        match = re.fullmatch(rf"DIAG_OK ({CASE.pattern}) \(\d+ ms\)", line)
        if not match:
            return False
        ran.append(match[1])
    # Group by first requested suite. Use the runner's normal discovery
    # order inside each suite, including when requests were interleaved.
    groups = [name.split(".", 1)[0] for name in priority]
    return (len(set(ran)) == len(priority) and set(ran) == set(priority)
            and [name.split(".", 1)[0] for name in ran] == sorted(groups, key=groups.index))


def confirm_cases(lines, expected, priority):
    if any(s.startswith(("DIAG_OK ", "DIAG_TOTAL ", "DIAG_METHODS_ONLY")) for s in lines):
        return False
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
    summaries = [s for s in lines if SUMMARY.fullmatch(s)]
    return summaries == [f"{len(ran)} passed, 0 failed"]


def replay(args):
    draws, cases, suites, expected = plan(args)
    if args.only_first and (not cases or args.include):
        raise ValueError("--only-first requires method names and excludes --include")
    files = ",".join(k + ".gd" for k in suites)
    strokes = [v for row in draws for v in row]
    if suites:
        req = ["--test", files]
        if strokes:
            req.extend(["--replay-draws", *strokes])
    else:
        req = ["--probe", "pair_first_once", *strokes]

    if args.only_first:
        req.append("--diag-cases-only")

    def verify(lines):
        if not suites:
            return confirm_draw_only(lines, draws)
        if args.only_first:
            return confirm_draws(lines, draws) and confirm_selected(lines, cases)
        return confirm_draws(lines, draws) and confirm_cases(lines, expected, cases)

    return run(args.godot, req, cases, verify, args.timeout)


def main():
    ap = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--draw", nargs=3, action="append", default=[], metavar=("ID", "FORM", "SEED"))
    ap.add_argument("--first", action="append", default=[], help="test_suite.test_method")
    ap.add_argument("--only-first", action="store_true",
                    help="diagnostic only, run the selected methods without the rest of each suite")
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
