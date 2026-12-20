"""Run a two-process Ordan duel on loopback only. Set GODOT to a Godot 4.7.2 executable."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--port", type=int, default=27642)
    p.add_argument("--rtt", type=int, default=120)
    p.add_argument("--logs", type=Path)
    p.add_argument("--natural", action="store_true", help="Use real 18-second timeouts and damage verdicts")
    p.add_argument("--rejoin", action="store_true", help="Rejoin during round one and, with --draft, during the reveal")
    p.add_argument("--ward", action="store_true", help="Fire at a raised Ward from each seat")
    p.add_argument("--draft", action="store_true", help="Host opens a blind two-seat draft before the duel")
    args = p.parse_args()
    if args.ward and (args.natural or args.rejoin or args.draft):
        p.error("--ward runs a separate exchange")
    probe = "duel_ward_peer_probe" if args.ward else "duel_pair_probe"
    root = Path(__file__).resolve().parents[1]
    logs = (args.logs or Path(tempfile.mkdtemp(prefix="ordan_pair_"))).resolve()
    print("Pair logs", logs, flush=True)
    children = []
    try:
        for role in ("host", "guest"):
            user = logs / role
            user.mkdir(parents=True, exist_ok=True)
            env = dict(os.environ, APPDATA=str(user), ORDAN_DUEL_RESULTS=str(user / "reports"), XDG_DATA_HOME=str(user), XDG_CONFIG_HOME=str(user))
            command = [env.get("GODOT", "godot"), "--path", str(root), "--headless", "--max-fps", "120",
                       "--", "--probe", probe, role, str(args.port), str(args.rtt)]
            if args.natural:
                command.append("--natural")
            if args.rejoin:
                command.append("--rejoin")
            if args.draft and role == "host":
                command.append("--draft")
            log = user / "run.log"
            with log.open("wb") as dst:
                proc = subprocess.Popen(command, stdout=dst, stderr=subprocess.STDOUT, env=env)
            children.append((proc, log))
            if role == "host":
                for _ in range(1200):
                    if "Waiting for a duelist" in log.read_text(errors="replace"):
                        break
                    if proc.poll() is not None or "SCRIPT ERROR" in log.read_text(errors="replace"):
                        print(log.read_text(errors="replace")[-1000:])
                        return 1
                    time.sleep(0.1)
                else:
                    print("Host never opened the room")
                    return 1
        ok = True
        both = []
        for proc, log in children:
            rc = proc.wait(timeout=180)
            output = log.read_text(errors="replace")
            results = [json.loads(s[12:]) for s in output.splitlines() if s.startswith("PAIR_RESULT ")]
            if rc or "ERROR:" in output or len(results) != 1 or not results[0]["passed"]:
                ok = False
                print(output[-1400:])
            else:
                both.append(results[0])
                print(results[0])
        if ok and not args.ward:
            ok = both[0]["reason"] == both[1]["reason"] and both[0]["round"] == both[1]["round"]
            if not ok:
                print("Duel verdicts diverged")
            if args.draft and args.rejoin and not both[1]["reveal_restored"]:
                print("Draft reveal did not survive reconnect")
                return 1
            for result in both:
                expected = ["water", "earth"] if args.draft else []
                if result["bans"] != expected or result["draft_rounds"] != (result["round"] if args.draft else 0):
                    print("Draft mismatch", result)
                    return 1
            reports = []
            for role in ("host", "guest"):
                files = list((logs / role / "reports").glob("Ordan_*.json"))
                if not files:
                    print("Missing local duel report", role)
                    return 1
                reports.append(json.loads(max(files, key=lambda x: x.stat().st_mtime_ns).read_text("utf-8")))
                if reports[-1].get("evidence", {}).get("source") != "simulation":
                    print("Automated game marked as human", role)
                    return 1
            for key in ("session", "score", "winner", "rounds", "ward_hits"):
                if reports[0][key] != reports[1][key] or not all(r["finished"] for r in reports):
                    print("Report mismatch", key)
                    return 1
        return 0 if ok else 1
    finally:
        for proc, _ in children:
            if proc.poll() is None:
                proc.kill()
                proc.wait()


if __name__ == "__main__":
    sys.exit(main())
