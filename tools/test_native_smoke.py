"""Native smoke fixtures. Every process call is intercepted. No game required."""
import contextlib
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import native_smoke as smoke

pack = smoke.pack
CAT = {"schools": {"fire"}, "forms": {"bolt"}}
ROSTER = ["ink_drops", "fog"]
BANNER = f"Godot Engine v{pack.VERSION}.official\n".encode()


class LauncherTests(unittest.TestCase):
    def test_release_launches_from_game_folder_without_editor_path_overrides(self):
        menu = (smoke.ROOT / "tools/playtest_win/Ordan_Duel.cmd").read_text(encoding="utf-8")
        editor, entry = menu.split("\n:Ready\n")
        self.assertIn('--path "%GAME%" --import', editor)
        self.assertNotIn("--path", entry)
        self.assertIn('start "" /D "%GAME%" "%ENGINE%" -- %MODE%', entry)
        servers = [line for line in entry.splitlines() if "Start-Process" in line]
        self.assertGreaterEqual(len(servers), 3)
        for line in servers:
            self.assertEqual(line.count("Start-Process"), line.count("-WorkingDirectory $env:GAME"))


def events(mode, sid):
    rows = [dict(event="session", schema=1, id=sid, declared="script", automated=True)]
    if mode.receipt:
        start = dict(event="start", mode=mode.receipt, arena=mode.arena)
        if mode.room >= 0:
            start.update(room=mode.room, beat=-1)
        if mode.players > 1 or mode.receipt == "coop":
            start.update(players=mode.players, difficulty=mode.difficulty, network=False)
        rows.append(start)
        if mode.receipt == "coop":
            rows.append(dict(event="wave", number=1))
        rows.append(dict(event="result", outcome="left"))
    else:
        entry = mode.name.replace("-", "_")
        rows.append(dict(event="screen", entry=entry, screen="language" if entry in ("boot", "first_run", "demo") else entry))
    rows.append(dict(event="end"))
    return rows


def write_receipt(profile, rows):
    path = profile / "Ordan" / "qa_coverage" / ("session-" + rows[0]["id"] + ".jsonl")
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as out:
        for seq, row in enumerate(rows, 1):
            attempt = int(row["event"] not in ("session", "end", "script", "screen"))
            out.write(json.dumps(dict(seq=seq, attempt=attempt, ms=seq * 10, **row)) + "\n")
    return path


class NativeSmokeTests(unittest.TestCase):
    def setUp(self):
        stack = contextlib.ExitStack()
        self.addCleanup(stack.close)
        self.temp = Path(stack.enter_context(tempfile.TemporaryDirectory())).resolve()
        self.spawn = stack.enter_context(patch.object(smoke.subprocess, "run", side_effect=self.fake_child))
        stack.enter_context(patch.object(smoke, "HOST", "linux"))
        stack.enter_context(patch.object(smoke.platform, "machine", return_value="amd64"))
        stack.enter_context(patch.object(smoke, "trial_ids", return_value=ROSTER))
        stack.enter_context(patch.object(smoke.qa, "catalogue", return_value=CAT))
        stack.enter_context(patch.object(pack, "check_layout"))
        stack.enter_context(patch.object(smoke.os, "access", return_value=True))
        stack.enter_context(contextlib.redirect_stdout(io.StringIO()))
        stack.enter_context(contextlib.redirect_stderr(io.StringIO()))
        self.bundle = self.temp / "local bundle"
        self.bundle.mkdir()
        self.out = self.temp / "report"
        (self.bundle / "Ordan.pck").write_text("fixture", encoding="utf-8")
        self.manifest = self.bundle / pack.MANIFEST
        pack.write_json(self.manifest, dict(format=1, platform="linux", engine=pack.VERSION,
                                           files=pack.file_hashes(self.bundle), music=sorted(pack.TRACKS.values())))

    def fake_child(self, cmd, **kwargs):
        flags = tuple(cmd[cmd.index("--") + 1:])
        modes = smoke.SCENES + smoke.STARTUP + (smoke.Mode("trial-fog", ("--trials", "fog"), "trial", room=1),)
        mode = next(m for m in modes if m.flags == flags)
        kwargs["stdout"].write(BANNER)
        profile = Path(kwargs["env"]["APPDATA"])
        write_receipt(profile, events(mode, f"{self.spawn.call_count:024x}"))
        return subprocess.CompletedProcess(cmd, 0)

    def cli(self, *args):
        return smoke.main(["--bundle", str(self.bundle), "--out", str(self.out), *args])

    def report(self):
        return pack.read_json(self.out / "summary.json")

    def test_default_matrix_and_isolation(self):
        with patch.dict(os.environ, {"ORDAN_DUEL_ADDRESS": "ignored", "LD_PRELOAD": "ignored",
                                      "ORDAN_QA_CAPTURE": "person", "ORDAN_MAP": "ignored"}):
            self.assertEqual(self.cli(), 0)
        report = self.report()
        self.assertTrue(report["verified_again"])
        self.assertEqual([r["evidence"] for r in report["results"]], ["room_start"] * 10 + ["screen_ready"] * 7)
        self.assertEqual([(r["entry"], r["screen"]) for r in report["results"][10:]],
                         [("boot", "language"), ("first_run", "language"), ("title", "title"), ("maker", "maker"),
                          ("hub", "hub"), ("grimoire", "grimoire"), ("demo", "language")])
        self.assertEqual(report["results"][9]["wave"], 1)
        homes = set()
        for args, kwargs in self.spawn.call_args_list:
            cmd = args[0]
            self.assertTrue({"--headless", "--quit-after", "--fixed-fps"}.issubset(cmd))
            self.assertFalse({"--duel-host", "--duel-join", "--duel-queue", "--test", "--probe"}.intersection(cmd))
            self.assertEqual(kwargs["cwd"], self.bundle)
            self.assertEqual(kwargs["timeout"], 120)
            env = kwargs["env"]
            self.assertEqual(env["ORDAN_QA_CAPTURE"], "script")
            self.assertEqual(env["ORDAN_QA_SCREEN"], "1")
            self.assertFalse({"ORDAN_DUEL_ADDRESS", "LD_PRELOAD", "ORDAN_MAP"}.intersection(env))
            for key in ("APPDATA", "LOCALAPPDATA", "HOME", "XDG_DATA_HOME", "XDG_RUNTIME_DIR", "TEMP"):
                self.assertTrue(Path(env[key]).is_relative_to(self.out))
            homes.add(env["HOME"])
        self.assertEqual(len(homes), 17)

    def test_selected_windows_and_free_trials(self):
        manifest = pack.read_json(self.manifest)
        manifest["platform"] = "windows"
        pack.write_json(self.manifest, manifest)
        with patch.object(smoke, "HOST", "windows"):
            self.assertEqual(self.cli("--mode", "school-lab", "--all-trials"), 0)
        self.assertEqual(self.report()["requested"], ["school-lab", "trial-ink_drops", "trial-fog"])
        self.assertEqual(self.report()["results"][2]["trial"], "fog")
        self.assertEqual(Path(self.spawn.call_args.args[0][0]).name, "Ordan.exe")

    def test_preflight_blocks_bad_requests_and_transfers(self):
        self.assertEqual(self.cli("--trial", "unavailable"), 2)
        self.assertEqual(self.cli("--mode", "trial", "--trial", "ink_drops"), 2)
        self.assertEqual(self.cli("--timeout", "0"), 2)
        with patch.object(smoke, "HOST", "windows"):
            self.assertEqual(self.cli(), 2)
        with patch.object(smoke.os, "access", return_value=False):
            self.assertEqual(self.cli(), 2)
        (self.bundle / "Ordan.pck").write_bytes(b"changed")
        self.assertEqual(self.cli(), 2)
        self.spawn.assert_not_called()
        self.assertFalse(self.out.exists())

    def test_refuse_reused_or_nested_output(self):
        self.out.mkdir()
        self.assertEqual(self.cli(), 2)
        self.out = self.bundle / "sub"
        self.assertEqual(self.cli(), 2)
        self.spawn.assert_not_called()

    def test_foreign_track_rejected_before_launch(self):
        data = pack.read_json(self.manifest)
        data["music"][0] = "Wrecksmith"
        pack.write_json(self.manifest, data)
        self.assertEqual(self.cli(), 2)
        self.spawn.assert_not_called()

    def test_failure_timeout_and_continue(self):
        def effect(cmd, **kwargs):
            if self.spawn.call_count == 1:
                raise subprocess.TimeoutExpired(cmd, 2)
            if self.spawn.call_count == 2:
                return subprocess.CompletedProcess(cmd, 3)
            return self.fake_child(cmd, **kwargs)
        self.spawn.side_effect = effect
        self.assertEqual(self.cli("--mode", "trial", "--mode", "duel", "--mode", "title", "--timeout", "2"), 1)
        first, second, third = self.report()["results"]
        self.assertIn("Timed out", first["error"])
        self.assertIn("3", second["error"])
        self.assertEqual(third["evidence"], "screen_ready")
        self.assertEqual(third["screen"], "title")
        self.assertTrue(self.report()["verified_again"])

    def test_bundle_reverified_after_launch(self):
        def mutate(cmd, **kwargs):
            (self.bundle / "Ordan.pck").write_bytes(b"changed after preflight")
            return self.fake_child(cmd, **kwargs)
        self.spawn.side_effect = mutate
        self.assertEqual(self.cli("--mode", "lesson"), 2)
        self.assertFalse(self.report()["verified_again"])

    def test_clean_launch_and_shutdown_alone_never_certify_a_screen(self):
        def old_bundle(cmd, **kwargs):
            kwargs["stdout"].write(BANNER)
            rows = events(smoke.MODES["title"], f"{self.spawn.call_count:024x}")
            rows.pop(1)
            write_receipt(Path(kwargs["env"]["APPDATA"]), rows)
            return subprocess.CompletedProcess(cmd, 0)

        self.spawn.side_effect = old_bundle
        self.assertEqual(self.cli("--mode", "title", "--mode", "grimoire"), 1)
        self.assertTrue(self.report()["verified_again"])
        for result in self.report()["results"]:
            self.assertIn("screen evidence", result["error"])
            self.assertNotIn("evidence", result)

    def test_screen_evidence_needs_both_the_actual_route_and_the_destination(self):
        for mode in smoke.STARTUP:
            for other in smoke.STARTUP:
                if mode == other:
                    continue
                with self.subTest(mode=mode.name, wrong=other.name):
                    rows = events(other, "a" * 24)
                    write_receipt(self.temp, rows)
                    with self.assertRaises(ValueError):
                        smoke.receipt(self.temp, mode, CAT)
        for mode in smoke.STARTUP:
            with self.subTest(mode=mode.name):
                rows = events(mode, "a" * 24)
                rows[1]["screen"] = "hub" if rows[1]["screen"] != "hub" else "grimoire"
                write_receipt(self.temp, rows)
                with self.assertRaisesRegex(ValueError, "Expected"):
                    smoke.receipt(self.temp, mode, CAT)

    def test_wrong_evidence_and_unearned_results(self):
        for name, change in (
            ("title", lambda r: r.insert(1, r[1].copy())),
            ("grimoire", lambda r: r.pop()),
            ("boot", lambda r: r[1].update(entry="garbage")),
            ("maker", lambda r: r[1].update(screen="garbage")),
            ("hub", lambda r: r[1].update(detail="private")),
            ("lesson", lambda r: r.insert(1, dict(event="screen", entry="title", screen="title"))),
            ("practice", lambda r: r[0].update(declared="person")),
            ("lesson", lambda r: r[0].update(automated=False)),
            ("school-lab", lambda r: r[1].update(mode="party")),
            ("teams", lambda r: r[1].update(players=4)),
            ("open", lambda r: r[1].update(network=True)),
            ("duel", lambda r: r[1].update(arena="greenhouse")),
            ("practice", lambda r: r[2].update(outcome="won")),
            ("trial", lambda r: r[1].update(room=1)),
            ("coop", lambda r: r[1].update(difficulty=3)),
            ("coop", lambda r: r.pop(2)),
            ("coop", lambda r: r[2].update(number=2)),
            ("lesson", lambda r: r.insert(2, dict(event="draw"))),
            ("party", lambda r: r.insert(2, dict(event="release", subject="fire", order=["fire"], form="bolt"))),
            ("practice", lambda r: r.pop()),
            ("practice", lambda r: r.clear() or r.extend(events(smoke.MODES["title"], "a" * 24))),
            ("boot", lambda r: r.clear() or r.extend(events(smoke.MODES["trial"], "a" * 24))),
        ):
            with self.subTest(name=name):
                mode = smoke.MODES[name]
                rows = events(mode, "a" * 24)
                change(rows)
                write_receipt(self.temp, rows)
                with self.assertRaises(ValueError):
                    smoke.receipt(self.temp, mode, CAT)

    def test_no_partial_or_duplicate_evidence(self):
        mode = smoke.MODES["practice"]
        with self.assertRaises(ValueError):
            smoke.receipt(self.temp, mode, CAT)
        path = write_receipt(self.temp, events(mode, "a" * 24))
        with path.open("ab") as f:
            f.write(b'{"partial":')
        with self.assertRaises(ValueError):
            smoke.receipt(self.temp, mode, CAT)
        write_receipt(self.temp, events(mode, "b" * 24))
        with self.assertRaisesRegex(ValueError, "one new"):
            smoke.receipt(self.temp, mode, CAT)

    def test_clean_exit_requires_clean_logs(self):
        console = self.temp / "console.log"
        engine = self.temp / "engine.log"
        console.write_bytes(BANNER)
        engine.write_bytes(b"WARNING: fixture\nORDAN_SCORE theme_own at 0\n")
        self.assertEqual(smoke.read_logs(self.temp), {"traced_cues": ["theme_own"], "warning_lines": 1})
        for bad in ("SCRIPT ERROR: error", "ERROR: Invalid resource", "ObjectDB instances leaked at exit",
                    "Cannot open dynamic library", "WRECKSMITH", "ORDAN_SCORE legacy_track at 0"):
            engine.write_text(bad, encoding="utf-8")
            with self.assertRaises(ValueError):
                smoke.read_logs(self.temp)
        console.write_bytes(b"")
        engine.write_bytes(b"")
        with self.assertRaises(ValueError):
            smoke.read_logs(self.temp)


if __name__ == "__main__":
    unittest.main()
