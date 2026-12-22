"""Run a local server and two independent players. Set GODOT to Godot 4.7.2.

All credentials, server data and player profiles are throwaway. Only sanitized
process logs survive. Scripted round verdicts cover the first two casual wins.
Both clients thaw and refreeze the lake before casual and ranked forfeits.
Party runs last, with no picks or player movement and no profile change.
Use --review for just one regular duel with fresh records, scripted verdicts
after real casts, and both clients returning from replay to the league lobby.
Use --friends 4 --teams or --friends 6 --teams for two complete team rounds.
Use --friends 8 --open for respawning free-for-all with a first-minute creature.
Use --friends 2 through 4 and --coop 1, 2 or 3 for a ten-wave co-op run and replay.
Use --friends 4 --coop 2 --arena lake --floe-proof for staged flooding and
automatic dry gate recovery on the real ice channel with four full clients.
Add --gallery [1|2] for independent spectators in friends rooms or Courtyard co-op.
For a shared Mother warning and its clearance, set ORDAN_MOTH_PROOF=1 with
  --friends 2 --coop 2 --arena courtyard --gallery 2
Small square with one viewer: --friends 4 --arena bell_market --gallery
Append --teams for doubles, or --open to exercise the 48 m version instead.
Optional Bell Market comparison of every accepted public frame:
  --friends 8 --open --lean 1 --arena bell_market --gallery --gallery-proof
  --friends 6 --teams --arena bell_market --gallery --gallery-proof
Add --lean [N] to keep N full clients. The other peers send inputs and
receive ENet snapshots without building ragdolls.
"""
import argparse
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time


ROLES = ("server", "alice", "bob")
RESULT = "LEAGUE_RESULT "
ROUNDS = [
    [1, 1, "courtyard"], [1, 2, "courtyard"],
    [2, 1, "library"], [2, 2, "library"],
    [3, 1, "lake"], [4, 1, "courtyard"], [5, 1, "lake"],
]


def sanitized(log):
    return re.sub(r"(?i)[0-9a-f]{32}", "[redacted]", log.read_text(encoding="utf-8", errors="replace"))


def launch(role, root, scratch, port, friends=0, arena="lake", teams=False, open_arena=False, lean=False, coop=0, gallery=False, review=False, proof=False, floe=False):
    user = scratch / role
    user.mkdir()
    env = os.environ.copy()
    keys = ("APPDATA", "LOCALAPPDATA") if os.name == "nt" else ("HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
    for key in keys:
        env[key] = str(user)
    env["ORDAN_LEAGUE_PROBE_DIR"] = str(scratch)
    env["ORDAN_DUEL_RESULTS"] = str(user / "reports")
    env["ORDAN_FRIENDS_PROBE"] = str(friends)
    env["ORDAN_PROBE_ARENA"] = arena
    env["ORDAN_PROBE_TEAMS"] = "1" if teams else "0"
    env["ORDAN_PROBE_OPEN"] = "1" if open_arena else "0"
    env["ORDAN_PROBE_LEAN"] = "1" if lean else "0"
    env["ORDAN_PROBE_COOP"] = str(coop)
    env["ORDAN_PROBE_GALLERY"] = "1" if gallery else "0"
    env["ORDAN_GALLERY_PROOF"] = "1" if proof and role in ("server", "viewer", "viewer2") else "0"
    probe = "coop_probe" if coop else "friends_probe" if friends else "league_probe"
    command = [env.get("GODOT", "godot"), "--path", str(root), "--headless", "--max-fps", "120",
               "--", "--probe", probe, role, str(port)]
    if floe:
        command += ["--floe-proof"]
    if review or proof or floe or (coop and gallery):
        # --friend suppresses Steam startup. --probe keeps the isolated test save.
        command += ["--review", "--friend"] if review else ["--friend"]
        for key in ("ORDAN_DUEL_ADDRESS", "ORDAN_DUEL_PASSWORD", "ORDAN_DUEL_LAUNCHER_PID",
                    "ORDAN_QA_CAPTURE", "NET_LAG", "NET_LOSS"):
            env.pop(key, None)
    if role in ("viewer", "viewer2") and not proof and not coop:
        command = command[:command.index("--")] + ["--", "--duel-watch", "127.0.0.1", str(port)]
    log = user / "run.log"
    with log.open("wb") as stream:
        process = subprocess.Popen(command, env=env, stdout=stream, stderr=subprocess.STDOUT)
    return process, log


def check(results):
    server = results["server"]
    if server["matches"] != 5 or server["casts"] != [4, 4] or server["verdicts"] != 4:
        return False
    if server["lake_casts"] != [2, 2] or not server["refrozen"] or len(set(server["thawed"])) != 2:
        return False
    rounds = server["rounds"]
    if [row[:3] for row in rounds] != ROUNDS:
        return False
    if any(sorted(row[3]) != (["earth", "water"] if row[0] < 5 else []) or not isinstance(row[4], int) for row in rounds):
        return False
    if rounds[0][3] != rounds[1][3] or rounds[2][3] != rounds[3][3]:
        return False
    if not math.isclose(server["pulse_time"], 4.0, abs_tol=0.05):
        return False
    for role in ROLES:
        pulled = results[role]["pulled"]
        if len(pulled) != 2 or not all(0.5 <= distance <= 6.0 for distance in pulled):
            return False
    for role in ROLES[1:]:
        client = results[role]
        if client["matches"] != 5 or client["casts"] != 4 or client["frames"] < 10:
            return False
        if client["lake_casts"] != 2 or client["rounds"] != rounds:
            return False
        if not client["refrozen"] or client["thawed"] != server["thawed"]:
            return False
        if client["outcomes"] != ([1, 0, 1, 0, 1] if role == "alice" else [0, 1, 0, 1, 0]):
            return False
        confirmed = server["profiles"][role]
        profile = client["profile"]
        for field in ("rating", "rd"):
            if not math.isclose(confirmed[field], profile[field], abs_tol=0.001):
                return False
        for field in ("placements", "games", "wins", "season", "eligible"):
            if confirmed[field] != profile[field]:
                return False
        wins = 11 if role == "alice" else 10
        if (profile["games"], profile["wins"], profile["placements"], profile["eligible"]) != (12, wins, 1, True):
            return False
    return results["alice"]["profile"]["rating"] < 1500 < results["bob"]["profile"]["rating"]


def check_review(results):
    server = results["server"]
    rounds = server["rounds"]
    if (server["matches"] != 1 or server["casts"] != [2, 2] or server["verdicts"] != 2
            or [r[:3] for r in rounds] != ROUNDS[:2] or rounds[0][3] != rounds[1][3]
            or sorted(rounds[0][3]) != ["earth", "water"]):
        return False
    if sorted(results[r]["seat"] for r in ROLES[1:]) != [0, 1]:
        return False
    for role in ROLES[1:]:
        client = results[role]
        profile = server["profiles"][role]
        win = int(role == "alice")
        if (client["matches"] != 1 or client["rounds"] != rounds or client["casts"] != 2
                or client["outcomes"] != [win] or client["profile"] != profile
                or (profile["games"], profile["wins"], profile["placements"], profile["rating"]) != (1, win, 0, 1500.0)
                or len(client["samples"]) != 2 or min(client["samples"]) < 2 or not client["returned"]):
            return False
    return True


def _observations(output, seats):
    records = {}
    last = 0
    for line in output.splitlines():
        if not line.startswith("PUBLIC_POSE "):
            continue
        seq, rnd, bodies, bells, cover = json.loads(line.partition(" ")[2])
        if (type(seq) is not int or seq <= last or rnd not in (1, 2)
                or len(bodies) != seats or len(bells) != seats or not 0 <= cover <= 2 * seats
                or any(len(body) != 6 or not all(type(v) is int for v in body[:4])
                       or not all(type(v) is bool for v in body[4:]) for body in bodies)
                or any(len(bell) != 3 or not all(type(v) is int for v in bell)
                       or bell[2] not in (0, 1, 2) for bell in bells)):
            raise ValueError("malformed or repeated observation")
        records[seq] = rnd, bodies, bells, cover
        last = seq
    return records


def check_gallery_proof(authority, viewer, receipt, seats, teams, opened):
    # The public stream uses unreliable snapshots. Dropped frames are
    # allowed, but every accepted sample must match the same server tick.
    sent = _observations(authority, seats)
    received = _observations(viewer, seats)
    if not sent or not received or len(received) != receipt["frames"]:
        raise ValueError("missing observations")
    phase = 0
    out_seen = back = False
    for seq, sample in received.items():
        if sent.get(seq) != sample:
            raise ValueError(f"server and spectator differ at sequence {seq}")
        rnd, bodies, bells, cover = sample
        if bodies[0][4]:
            out_seen = True
        elif out_seen and (opened or rnd == 2):
            back = True
        if rnd != 1 or phase == 3:
            continue
        pair = bells[0][2], bells[1][2]
        if pair == ((1, 0), (2, 1), (2, 0))[phase]:
            phase += 1
        elif pair[1] == 2:
            raise ValueError("second bell discharged before Water")
    if phase != 3:
        raise ValueError("missing first warning, discharge, second warning or Water cancellation")
    if not out_seen or not back:
        raise ValueError("the viewer missed seat A's elimination or return")
    winner = seats // 2 if teams else seats - 1
    score = [0] * winner + [1 if opened else 2] * (seats - winner)
    if receipt["winner"] != winner or receipt["score"] != score:
        raise ValueError("spectator verdict differs from the scripted match")
    return {"server_frames": len(sent), "matched_frames": len(received),
            "matched_bodies": seats * len(received), "matched_bells": seats * len(received),
            "discharge": True, "water_clear": True, "elimination_and_return": True}


def check_coop_viewer(authority, public, receipts, seats, moth):
    """Both sessions, real accepted gallery models and optional host-locked circle."""
    samples = [json.loads(line.partition(" ")[2]) for line in public.splitlines() if line.startswith("COOP_WATCH ")]
    if ("ERROR:" in public or "GALLERY_ERROR" in public or len(receipts) != 2 or len(samples) != 2
            or public.count(f"GALLERY_LIVE courtyard {seats}") != 2):
        raise ValueError("missing co-op spectator receipts")
    for i, (winner, score) in enumerate(((0, 10), (-1, 0))):
        receipt, sample = receipts[i], samples[i]
        waves = sample["waves"]
        if (receipt["winner"] != winner or receipt["score"] != [score] * seats
                or receipt["frames"] < 1 or receipt["models"] != receipt["frames"] or receipt["bell_samples"]
                or sample["session"] != i + 1 or not 0 < sample["bytes"] <= 1200
                or not waves or waves != sorted(set(waves)) or waves[0] != 1 or waves[-1] != (1 if i else 10)):
            raise ValueError("wrong spectator result, wave order or miniature")
        if (i or not moth) and (sample["cleared"] or sample["circle"]):
            raise ValueError("unexpected Mother fixture")
    if moth:
        prefix = "MOTH_PROOF server "
        proofs = [json.loads(line[len(prefix):]) for line in authority.splitlines() if line.startswith(prefix)]
        if len(proofs) != 1 or len(proofs[0]) != 9 or proofs[0][8] != 1:
            raise ValueError("missing authoritative Ward impact")
        if samples[0]["circle"] != [proofs[0][2], proofs[0][4], 340] or samples[0]["cleared"] is not True:
            raise ValueError("wrong visible circle or no later clear on a visible Mother")
    return samples


def run(root, logs, scratch, port, friends=0, arena="lake", teams=False, open_arena=False, full=None, coop=0, gallery=False, review=False, proof=False, floe=False):
    roles = ("server", "alice", "bob", "cara", "dan", "eve", "finn", "gia", "hugo")[:friends + 1] if friends else ROLES
    children = {}
    try:
        children["server"] = launch("server", root, scratch, port, friends, arena, teams, open_arena, coop=coop, gallery=gallery, review=review, proof=proof, floe=floe)
        server, log = children["server"]
        deadline = time.monotonic() + (210 if open_arena else 150)
        while "LEAGUE_READY" not in log.read_text(errors="replace"):
            if server.poll() is not None or "SCRIPT ERROR" in log.read_text(errors="replace") or time.monotonic() > deadline:
                print("League server failed to open", sanitized(log)[-1200:])
                return 1
            time.sleep(0.2)
        viewers = ("viewer", "viewer2")[:int(gallery)]
        for label in viewers:
            if coop:
                viewer, journal = launch(label, root, scratch, port, friends, arena, coop=coop, gallery=gallery)
            elif proof:
                viewer, journal = launch(label, root, scratch, port, friends, arena, teams, open_arena, gallery=gallery, proof=True)
            else:
                viewer, journal = launch(label, root, scratch, port)
            children[label] = viewer, journal
            while "GALLERY_READY" not in sanitized(journal):
                if viewer.poll() is not None or "ERROR" in sanitized(journal) or time.monotonic() > deadline:
                    print("Gallery unavailable", sanitized(journal)[-1000:])
                    return 1
                time.sleep(0.15)
        for i, role in enumerate(roles[1:]):
            children[role] = launch(role, root, scratch, port, friends, arena, teams, open_arena, full is not None and i >= full,
                                    coop, gallery=gallery if coop else False, review=review, proof=proof, floe=floe)
            if i == 0 and full is not None:
                # Seat zero exercises local body replacement on a full replica.
                proc, log = children[role]
                while "STATE alice queued" not in log.read_text(errors="replace"):
                    if proc.poll() is not None or "ERROR:" in sanitized(log) or time.monotonic() > deadline:
                        print("First full client failed to queue", sanitized(log)[-1200:])
                        return 1
                    time.sleep(0.1)
        deadline = time.monotonic() + (470 if open_arena else 350)
        results = {}
        while len(results) < len(roles):
            for role, (proc, log) in children.items():
                if role in viewers or role in results:
                    continue
                rc = proc.poll()
                output = sanitized(log)
                records = [line[len(RESULT):] for line in output.splitlines() if line.startswith(RESULT)]
                if rc is None and "ERROR:" not in output and time.monotonic() < deadline:
                    continue
                if rc != 0 or "ERROR:" in output or len(records) != 1:
                    print("Probe failed", role, "exit", rc, output[-1500:], flush=True)
                    return 1
                record = json.loads(records[0])
                print(record, flush=True)
                if record["role"] != role or not record["passed"]:
                    return 1
                results[role] = record
            time.sleep(0.25)
        expected = None
        for label in viewers:
            public = sanitized(children[label][1])
            receipts = [json.loads(line.partition(" ")[2]) for line in public.splitlines() if line.startswith("GALLERY_END ")]
            if coop:
                try:
                    samples = check_coop_viewer(sanitized(children["server"][1]), public, receipts, friends,
                                                os.environ.get("ORDAN_MOTH_PROOF") == "1")
                except (KeyError, TypeError, ValueError) as exc:
                    print("Co-op gallery failed", label, str(exc), public[-1100:])
                    return 1
                print("COOP_GALLERY", label, samples, flush=True)
                continue
            if ("ERROR:" in public or "GALLERY_ERROR" in public or len(receipts) != 1 or receipts[0]["frames"] < 1
                    or receipts[0].get("models") != receipts[0]["frames"]
                    or len(receipts[0]["score"]) != friends or f"GALLERY_LIVE {arena} {friends}" not in public):
                print("Missing spectator verdict", public[-850:])
                return 1
            # The CLI already excludes invalid rosters. The same
            # public warning must be seen on the triangle, square and rings.
            public_bells = arena == "bell_market" and not coop
            if receipts[0].get("bell_samples") != (receipts[0]["frames"] if public_bells else 0):
                print("Unexpected number of street bell samples", receipts[0])
                return 1
            if public_bells and (results["server"].get("fixture_at", -1) <= 0 or receipts[0].get("bell_cycle") is not True):
                print("Missing server contact or viewer warning followed by discharge", label, receipts[0])
                return 1
            if proof:
                try:
                    report = check_gallery_proof(sanitized(children["server"][1]), public, receipts[0], friends, teams, open_arena)
                except (KeyError, TypeError, ValueError) as exc:
                    print("Gallery comparison failed", label, str(exc))
                    return 1
                print("GALLERY_PROOF", label, json.dumps(report, sort_keys=True), flush=True)
            verdict = receipts[0]["score"], receipts[0]["winner"]
            if expected is not None and expected != verdict:
                print("Gallery verdict mismatch")
                return 1
            expected = verdict
            print("Gallery passed", label, receipts[0], flush=True)
        if coop:
            agreed = all(r["layouts"] == results["server"]["layouts"] and r["arena"] == arena
                         and r["difficulty"] == coop and r["out_seen"] and r["returned"]
                         and r["waves"] == list(range(1, 11)) and r["bosses"] == results["server"]["bosses"]
                         and r["outcomes"] == [10, 0] for r in results.values())
            occupied = all(sorted(results[r]["seats"][i] for r in roles[1:]) == list(range(friends))
                           for i in range(2))
            if not agreed or not occupied or not results["server"]["moved"]:
                print("Co-op clients disagree")
                return 1
            owner = next(results[r] for r in roles[1:] if results[r]["seats"][0] == 0)
            for side in (results["server"], owner):
                if (not side["moved"] or not side["released"] or not (0 < side["press_seq"] < side["release_seq"])
                        or not 0.12 <= side["travel"] < float("inf")):
                    print("New body failed to move and release", side)
                    return 1
            final = {"lake": "devouring_cloud", "library": "open_tome"}.get(arena, "moth_mother")
            if results["server"]["bosses"] != {"5": "forgotten_lecturer", "10": final}:
                print("Wrong co-op roster", results["server"]["bosses"])
                return 1
            if arena == "library":
                page = results["server"]["page_frame"]
                if (len(page) != 5 or not all(r["printed_page"] and r["page_frame"] == page for r in results.values())
                        or not all(results[r]["page_cells"] >= 100 for r in roles[1:])):
                    print("The committed page did not reach every Library HUD and world marker")
                    return 1
            if floe:
                ref = results["server"].get("floe")
                if (not ref or len(ref.get("gates", [])) != 2 or not 0 < len(ref.get("refrozen", [])) <= 8
                        or any(r.get("floe") != ref for r in results.values())):
                    print("Co-op thaw, repairs or support gates disagree")
                    return 1
                print("FLOE_PROOF", json.dumps(ref, sort_keys=True), flush=True)
            print(f"Co-op passed. {friends} players, {arena}, difficulty {coop}, KO and return, "
                  "bosses in waves 5 and 10, shared victory, replay and shared defeat.")
            return 0
        if friends:
            seats = sorted(results[r]["seat"] for r in roles[1:])
            if open_arena:
                intruder = results["server"]["intruder"]
                pulse = results["server"]["pulse"]
                agreed = all(r["rounds"] == results["server"]["rounds"] and r["arena"] == arena
                             and r["open_arena"] and r["out_seen"] and r["returned"] and r["dodged"]
                             and intruder and r["intruder"] == intruder and r["warning"] == pulse
                             and abs(r["impact_at"] - results["server"]["impact_at"]) < 0.001
                             and abs(r["fixture_at"] - results["server"]["fixture_at"]) < 0.001
                             for r in results.values())
                replicas = sum(not results[r]["lean"] for r in roles[1:])
                if seats != list(range(friends)) or not agreed or replicas != (full or friends) or (full and results["alice"]["seat"] != 0):
                    print("Open arena clients disagree")
                    return 1
                print(f"Open arena passed. {friends} clients ({replicas} full), {arena}, "
                      f"all seats cast, KO, return, dodge, {pulse}, {intruder} strike and timed result.")
                return 0
            agreed = all(r["rounds"] == results["server"]["rounds"] and r["holes"] == results["server"]["holes"]
                         and r["out_seen"] and r["arena"] == arena and r["teams"] == teams and r["pulse"] == results["server"]["pulse"]
                         and r["dodge_m"] > 1.0 for r in results.values())
            if seats != list(range(friends)) or not agreed:
                print("Friends room clients disagree")
                return 1
            if teams:
                width = friends // 2
                print(f"{width}v{width} passed. {friends} clients, {arena}, all seats cast, partner survival, reset, dodge and 0-2 team result.")
            else:
                print(f"Party passed. {friends} clients, {arena}, all seats cast, pull, {results['server']['pulse']}, knockout, reset, dodge and shared result.")
            return 0
        if review:
            if not check_review(results):
                print("Replay receipts disagree")
                return 1
            print("League replay passed. Loopback, one unranked match, two scripted round verdicts after four casts, "
                  "both players reviewed both rounds and returned to the lobby. Reopened ledger agrees.")
            return 0
        if not check(results):
            print("League results disagree")
            return 1
        print("League passed. Seven rounds, both ice cells, ranked ratings and a party pull without profile changes.")
        return 0
    finally:
        for role, (proc, log) in children.items():
            if proc.poll() is None:
                proc.kill()
                proc.wait()
            (logs / (role + ".log")).write_text(sanitized(log), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=27695)
    parser.add_argument("--logs", type=Path)
    parser.add_argument("--review", action="store_true", help="one regular unranked 1v1 replay over loopback")
    parser.add_argument("--friends", type=int, choices=range(2, 9), default=0, help="run a private group instead of league")
    parser.add_argument("--coop", type=int, choices=(1, 2, 3), default=0, help="co-op difficulty with --friends 2 through 4")
    parser.add_argument("--open", action="store_true", help="respawning free-for-all with --friends 4 through 8")
    parser.add_argument("--lean", type=int, nargs="?", const=2, metavar="N", help="use N full clients in --open (default 2)")
    parser.add_argument("--teams", action="store_true", help="play 2v2 or 3v3 with --friends 4 or 6")
    parser.add_argument("--arena", choices=("courtyard", "lake", "library", "alchemy_lab", "greenhouse", "graveyard", "bell_market"), default="lake", help="friends room map")
    parser.add_argument("--gallery", type=int, nargs="?", const=1, default=0, choices=(1, 2), help="attach one or two spectators")
    parser.add_argument("--gallery-proof", action="store_true", help="compare ENet public poses and verify two scripted bell responses in Bell Market")
    parser.add_argument("--floe-proof", action="store_true", help="stage flooding before wave ten and check all four Lake replicas")
    args = parser.parse_args()
    if args.floe_proof and (args.friends != 4 or args.coop != 2 or args.arena != "lake" or args.gallery
                            or args.review or args.open or args.teams or args.lean is not None or args.gallery_proof
                            or os.environ.get("ORDAN_MOTH_PROOF") == "1"):
        parser.error("--floe-proof requires only --friends 4 --coop 2 --arena lake and no Mother fixture")
    if args.gallery_proof and (not args.gallery or args.arena != "bell_market"):
        parser.error("--gallery-proof requires --arena bell_market and --gallery")
    if args.review and (args.friends or args.coop or args.teams or args.open or args.gallery or args.lean is not None
                        or args.arena != "lake"):
        parser.error("--review runs only the first regular 1v1 queue match. Omit friends and arena options.")
    if args.gallery and (not args.friends or (args.coop and args.arena != "courtyard")):
        parser.error("--gallery probe requires a private party, teams, open room or Courtyard co-op")
    if not 1024 <= args.port < 65536:
        parser.error("--port must be between 1024 and 65535")
    if args.coop and (args.friends not in (2, 3, 4) or args.teams or args.open):
        parser.error("--coop requires --friends 2 through 4 without --teams or --open")
    if args.coop and args.arena == "bell_market":
        parser.error("Bell Market requires a party or team room")
    if not args.coop and (args.friends == 2 or args.arena == "courtyard"):
        parser.error("two private seats and the courtyard require --coop")
    if args.teams and args.friends not in (4, 6):
        parser.error("--teams requires --friends 4 or 6")
    if args.open and (args.teams or args.friends < 4):
        parser.error("--open requires --friends 4 through 8 without --teams")
    if args.lean is not None and (not args.open or not 1 <= args.lean <= args.friends):
        parser.error("--lean requires --open and 1 to --friends full clients")
    if args.friends > 4 and not (args.teams or args.open):
        parser.error("more than four players requires --open or --teams")
    root = Path(__file__).resolve().parents[1]
    logs = (args.logs or Path(tempfile.mkdtemp(prefix="ordan_league_"))).resolve()
    logs.mkdir(exist_ok=True, parents=True)
    print("League logs", logs, flush=True)
    with tempfile.TemporaryDirectory(prefix="run-", dir=logs) as folder:
        scratch = Path(folder).resolve()
        if scratch.parent != logs:
            raise RuntimeError("Temporary profiles outside log folder")
        return run(root, logs, scratch, args.port, args.friends, args.arena, args.teams, args.open, args.lean, args.coop, args.gallery, review=args.review, proof=args.gallery_proof, floe=args.floe_proof)


if __name__ == "__main__":
    sys.exit(main())
