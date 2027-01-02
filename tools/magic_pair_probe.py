"""Two real instances of a friends' room over loopback: do the host and his guest see the same of the academy's spells?
Set GODOT to a Godot 4.7.2 executable. See tests/magic_pair_probe.gd."""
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
    p.add_argument("--port", type=int, default=27652)
    p.add_argument("--rtt", type=int, default=120)
    p.add_argument("--logs", type=Path)
    p.add_argument("--rejoin", action="store_true", help="the guest's line falls while the doors stand")
    args = p.parse_args()
    root = Path(__file__).resolve().parents[1]
    logs = (args.logs or Path(tempfile.mkdtemp(prefix="ordan_friends_"))).resolve()
    logs.mkdir(parents=True, exist_ok=True)
    plan = logs / "plan.bin"
    plan.unlink(missing_ok=True)
    children = []
    try:
        for role in ("host", "guest"):
            user = logs / role
            user.mkdir(parents=True, exist_ok=True)
            env = dict(os.environ, APPDATA=str(user), ORDAN_DUEL_RESULTS=str(user / "reports"), XDG_DATA_HOME=str(user), XDG_CONFIG_HOME=str(user))
            command = [env.get("GODOT", "godot"), "--path", str(root), "--headless", "--max-fps", "120", "--", "--probe", "magic_pair_probe",
                       role, str(args.port), str(args.rtt), str(plan)] + (["--rejoin"] if args.rejoin else [])
            log = user / "run.log"
            with log.open("wb") as dst:
                children.append((subprocess.Popen(command, stdout=dst, stderr=subprocess.STDOUT, env=env), log))
            if role == "host":
                for _ in range(1200):
                    if "Waiting for a duelist" in log.read_text(errors="replace"):
                        break
                    if children[0][0].poll() is not None:
                        break
                    time.sleep(0.1)
        rows, eyes, ok = [], [], True
        for proc, log in children:
            rc = proc.wait(timeout=240)
            text = log.read_text(errors="replace")
            result = [json.loads(s[12:]) for s in text.splitlines() if s.startswith("PAIR_RESULT ")]
            print(log.parent.name, "rc", rc, result)
            if rc or "SCRIPT ERROR" in text or not result or not result[0]["passed"]:
                ok = False
                print(text[-1500:])
            eyes.append([json.loads(s[4:]) for s in text.splitlines() if s.startswith("EYE ")])
            rows.append({r["k"]: r for r in (json.loads(s[5:]) for s in text.splitlines() if s.startswith("SNAP "))})
        host, guest = rows
        same = wrong = walked = 0
        worst = seat = 0.0
        for k, g in guest.items():
            around = [host.get(k + i) for i in (-1, 0, 1)]
            if None in around:
                continue
            seat = max(seat, min(dist(g["seat"], h["seat"]) for h in around))
            for part in ("doors", "boots"):
                if all(h[part] == around[1][part] for h in around):      # (nothing changed there just now)
                    if g[part] == around[1][part]:
                        same += 1
                    else:
                        wrong += 1
                        print("DIFFERENT at", k / 4, part, "host", around[1][part], "guest", g[part])
            for index, at in g["march"].items():
                there = [h["march"][index] for h in around if index in h["march"]]
                if there:
                    walked += 1
                    worst = max(worst, min(dist(at, h) for h in there))
        print(f"COMPARED {same} moments alike, {wrong} different; the walking table seen {walked} times, at most {worst:.2f} m off; seat 1 at most {seat:.2f} m off")
        aimed, eye, point = 0, 0.0, 0.0
        for g in eyes[1]:      # (each click of the guest's with the shot it became on the host)
            shot = min((h for h in eyes[0] if abs(h["t"] - g["t"]) < 1.0), key=lambda h: abs(h["t"] - g["t"]), default=None)
            print("AIM guest", g, "\n    host ", shot)
            if shot:
                aimed += 1
                eye, point = max(eye, dist(g["eye"], shot["eye"])), max(point, dist(g["at"], shot["at"]))
        print(f"AIMED {aimed} shots; the guest's eye at most {eye:.3f} m from the host's copy, his crosshair's point at most {point:.3f} m")
        ok = ok and aimed >= 3 and eye < 0.1 and point < 0.15
        flicks = [json.loads(s[6:]) for s in children[1][1].read_text(errors="replace").splitlines() if s.startswith("FLICK ")]
        for f in flicks:      # (mud on his arm, one quick turn: a second later both eyes stand the same)
            k = int((f["t"] + 1.0) * 4)
            behind = abs(host[k]["yaw"] - guest[k]["yaw"]) * 57.2958 if k in host and k in guest else 999.0
            print(f"MUD a mouse turn of 60 deg came to {f['deg']:.1f} deg on his own screen; the host's copy {behind:.2f} deg from it")
            ok = ok and behind < 0.5 and 30.0 < f["deg"] < 40.0
        ok = ok and len(flicks) == 1
        return 0 if ok and not wrong and same > 20 and walked > 0 and worst < 0.6 else 1
    finally:
        for proc, _ in children:
            if proc.poll() is None:
                proc.kill()
                proc.wait()


def dist(a, b):
    return sum((x - y) ** 2 for x, y in zip(a, b)) ** 0.5


if __name__ == "__main__":
    sys.exit(main())
