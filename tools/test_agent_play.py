"""Transport and isolation regression tests. No engine, network or real profiles."""
from contextlib import redirect_stdout
import io
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest import mock

import agent_play as lab


class TransportTests(unittest.TestCase):
    def test_input_limits(self):
        for action in [
            ["wait", 0], ["wait", True], ["tap", "f1"], ["tap", "F13"], ["key", "A", 0.5],
            ["move", 1600, 1, 1], ["delta", 0, -1801, 1], ["delta", 1, 1, 361],
            ["mouse", "left", "1"], ["mouse", "secret", 1], ["wheel", "left"], ["click", "right", 1],
            ["read", "user://save.json"], ["eval", "quit"], ["run", "script"], ["/scene", "change"],
            ["wait", float("nan")], None, [], {}, "ESC",
        ]:
            with self.subTest(action=action), self.assertRaises(ValueError):
                lab.packet(1, [["tap", "E"], action])
        for batch in ([], [["wait", 360], ["wait", 1]], [["tap", "W"]] * 97):
            with self.assertRaises(ValueError):
                lab.packet(1, batch)
        for value in (0, 10001, True):
            with self.assertRaises(ValueError):
                lab.packet(value, [["wait", 1]])
        with self.assertRaises(ValueError):
            lab.packet(1, [["tap", "A"]], close=True)

    def test_normal_steps(self):
        actions = [["tap", "ENTER"], ["key", "SHIFT", 1], ["tap", "F12"], ["key", "SHIFT", 0],
                   ["move", 1599, 899, 3], ["click", "left"], ["mouse", "right", 1],
                   ["delta", -3200, 1800, 5], ["mouse", "right", 0], ["wheel", "down"], ["wait", 16]]
        self.assertEqual(json.loads(lab.packet(19, actions)), {"step": 19, "actions": actions})
        self.assertEqual(lab.duration(["wait", 360]), 360)
        self.assertEqual(json.loads(lab.packet(20, [], close=True))["actions"], [])


class FileTests(unittest.TestCase):
    def setUp(self):
        self.scratch = tempfile.TemporaryDirectory(dir=Path(__file__).resolve().parent)
        self.addCleanup(self.scratch.cleanup)
        self.base = Path(self.scratch.name)
        self.root = self.base / "source"
        self.lab = self.base / "lab"
        for folder in lab.ROUTES:
            (self.root / folder).mkdir(parents=True)
            self.put(f"{folder}/marker", folder)
        for single in lab.SINGLE:
            self.put(single, "[autoload]" if single == "project.godot" else single)
        self.put("scripts/net/net.gd", "func _ready():\n\t_init_steam()\n\tpass\n")
        self.put("scripts/ordan/hub/lesson_slate.gd", "return Time.get_ticks_usec() / 1000000.0")
        self.original = "Input.mouse_mode = Input.MOUSE_MODE_CAPTURED\nInput.get_joy_axis(0, 0)\n"
        self.put("scripts/device.gd", self.original)
        self.put("override.cfg", "do not import")
        self.put("tests/test.avi", "movie")
        self.put(".godot/editor/state", "editor state")

    def put(self, relative, text):
        path = self.root / relative
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_text(text, encoding="utf8")

    def test_disposable_copy_only(self):
        with self.assertRaises(ValueError):
            lab.prepare(self.root, self.root / "lab")
        snapshot = lab.prepare(self.root, self.lab)
        self.assertNotIn("AgentDevices", (self.root / "project.godot").read_text())
        self.assertIn("AgentDevices", (snapshot / "project.godot").read_text())
        self.assertNotIn("_init_steam()", (snapshot / "scripts/net/net.gd").read_text())
        self.assertIn("AgentDevices.elapsed", (snapshot / "scripts/ordan/hub/lesson_slate.gd").read_text())
        self.assertEqual(self.original, (self.root / "scripts/device.gd").read_text())
        self.assertIn("AgentDevices.mouse_mode = Input.MOUSE_MODE_CAPTURED", (snapshot / "scripts/device.gd").read_text())
        for name in (".godot/editor", "override.cfg", "tests/test.avi"):
            self.assertFalse((snapshot / name).exists())
        for name in (".blind-qa", ".godot/imported/marker", "tests/agent_play.gd", "tests/agent_play_device.gd"):
            self.assertTrue((snapshot / name).is_file())
        with self.assertRaises(ValueError):
            lab.prepare(self.root, self.lab)
        with self.assertRaises(ValueError):
            lab.device_copy("scripts/new.gd", "Input.warp_mouse(Vector2.ZERO)")

    def test_separate_profiles_and_no_shell(self):
        lab.prepare(self.root, self.lab)
        for unsafe in ("", "../other", "a/b", "a\\b", "a..", "a & b", "a" * 33):
            with self.assertRaises(ValueError):
                lab.settings(self.lab, unsafe, sys.executable)
        with mock.patch.dict(os.environ, {"ORDAN_DUEL_ADDRESS": "example", "ORDAN_QA_CAPTURE": "person",
                                          "STEAM_APPID": "123", "NET_LAG": "50"}):
            one, argv, env = lab.settings(self.lab, "A", sys.executable)
            two, _, second = lab.settings(self.lab, "B", sys.executable)
        self.assertNotEqual(one, two)
        self.assertNotEqual(env["APPDATA"], second["APPDATA"])
        self.assertEqual(env.get("HOME"), os.getenv("HOME"))
        self.assertEqual(env.get("USERPROFILE"), os.getenv("USERPROFILE"))
        for var in ("APPDATA", "LOCALAPPDATA", "TMP", "TEMP", "ORDAN_PLAY_HOME"):
            self.assertEqual(env[var], env["APPDATA"])
        self.assertEqual(Path(env["APPDATA"]).parent, self.lab / "private")
        self.assertEqual(list(one.iterdir()), [])
        self.assertEqual(list(Path(env["APPDATA"]).iterdir()), [])
        for blocked in ("ORDAN_DUEL_ADDRESS", "ORDAN_QA_CAPTURE", "STEAM_APPID", "NET_LAG"):
            self.assertNotIn(blocked, env)
        self.assertEqual(argv[-3:], ["--", "--probe", "agent_play"])
        self.assertNotIn("--headless", argv)
        with self.assertRaises(FileExistsError):
            lab.settings(self.lab, "A", sys.executable)
        with mock.patch.object(lab.subprocess, "run") as run, redirect_stdout(io.StringIO()):
            lab.serve(self.lab, "C", sys.executable)
            self.assertFalse(run.call_args.kwargs["shell"])
            self.assertEqual(run.call_args.kwargs["stdin"], lab.subprocess.DEVNULL)
        (self.lab / "project/override.cfg").touch()
        with self.assertRaises(ValueError):
            lab.settings(self.lab, "D", sys.executable)

    def test_board_protocol_and_timeout_no_repeat(self):
        board = self.base / "boards" / "guest"
        board.mkdir(parents=True)
        for i in range(2):
            (board / f"frame{i}.png").write_bytes(b"example")
        status = board / "status.json"
        status.write_text('{"step":0,"status":"ready"}')
        self.assertEqual(lab.observe(board), str(board / "frame0.png"))
        with self.assertRaises(ValueError):
            lab.observe(board, actions=[["script", 1]])
        self.assertFalse((board / "next.json").exists())
        actions = [["tap", "A"]]
        initial = {"step": 0, "status": "ready"}
        with mock.patch.object(lab, "wait_for", side_effect=[initial, ValueError("timeout")]):
            with self.assertRaisesRegex(ValueError, "timeout"):
                lab.observe(board, actions=actions)
        with self.assertRaisesRegex(ValueError, "still running"):
            lab.observe(board, actions=actions)
        requests = board / "next.json"
        self.assertEqual(json.loads(requests.read_text()), {"step": 1, "actions": actions})
        with mock.patch.object(lab, "wait_for", side_effect=[initial, {"step": 1, "status": "ready"}]) as wait:
            self.assertEqual(lab.observe(board), str(board / "frame1.png"))
            self.assertEqual(wait.call_args.args[1], 1)
        requests.unlink()
        status.write_text('{"step":1,"status":"ready"}')
        with mock.patch.object(lab, "wait_for", side_effect=[lab.read_status(board), {"step": 2, "status": "closed"}]):
            self.assertEqual(lab.observe(board, actions=[], close=True), "closed")
        self.assertEqual(json.loads(requests.read_text()), {"step": 2, "actions": []})
        status.write_text('{"step":2,"status":"ready","health":10}')
        with self.assertRaises(ValueError):
            lab.read_status(board)


if __name__ == "__main__":
    unittest.main()
