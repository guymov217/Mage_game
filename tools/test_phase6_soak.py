"""Run via python -B tools/test_phase6_soak.py. No Godot, profiles or sockets."""
from contextlib import redirect_stderr, redirect_stdout
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import phase6_soak as soak


class CheckpointTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.path = Path(self.temp.name) / "phase6.json"
        self.config = {"schema": 1, "profile": "full", "games": 50, "seed": 123, "source_sha256": "a"}
        self.state = soak.load(self.path, self.config)

    def run_first(self):
        with redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()):
            soak.run_job(self.path, self.state, self.state["jobs"][0], "", type("Args", (), {"timeout": 1}))

    def test_selection_and_scope(self):
        jobs = self.state["jobs"]
        self.assertEqual(len(jobs), 256)
        self.assertEqual(len(set(row["id"] for row in jobs)), 256)
        self.assertEqual(len(set(row["seed"] for row in jobs)), 256)
        for row in jobs:
            if row["kind"] == "full":
                row["status"] = "ok"
        summary = soak.summarize(self.state)
        self.assertEqual(set(summary["full_games"].values()), {50})
        self.assertFalse(summary["all_local_checks_clean_50"])
        for row in jobs:
            row["status"] = "ok"
        self.assertTrue(soak.summarize(self.state)["all_local_checks_clean_50"])
        smoke = soak.load(self.path, dict(self.config, profile="smoke"))
        for row in smoke["jobs"]:
            row["status"] = "ok"
        self.assertEqual(set(soak.summarize(smoke)["full_games"].values()), {0})

    def test_configuration_and_identity(self):
        soak.save(self.path, self.state)
        for field, value in (("seed", 124), ("source_sha256", "b"), ("games", 51), ("profile", "smoke")):
            with self.assertRaises(RuntimeError):
                soak.load(self.path, dict(self.config, **{field: value}))
        self.state["jobs"][8]["seed"] += 1
        soak.save(self.path, self.state)
        with self.assertRaises(RuntimeError):
            soak.load(self.path, self.config)

    def test_retry_preserves_evidence(self):
        with patch.object(soak, "fingerprint", return_value="a"), patch.object(
                soak, "execute", side_effect=[RuntimeError("timeout"), {"score": [1, 0]}]):
            self.run_first()
            self.state = soak.load(self.path, self.config)
            self.run_first()
        saved = json.loads(self.path.read_text("utf8"))
        first = saved["jobs"][0]
        self.assertEqual(first["status"], "ok")
        self.assertEqual([a["status"] for a in first["attempts"]], ["failed", "ok"])
        self.assertEqual(saved["summary"]["ever_failed"], [first["id"]])

    def test_ctrl_c_and_unclean_shutdown(self):
        with patch.object(soak, "execute", side_effect=KeyboardInterrupt):
            with self.assertRaises(KeyboardInterrupt):
                self.run_first()
        self.state = soak.load(self.path, self.config)
        job = self.state["jobs"][0]
        self.assertEqual(job["status"], "interrupted")
        job["status"] = job["attempts"][-1]["status"] = "running"
        soak.save(self.path, self.state)
        recovered = soak.load(self.path, self.config)["jobs"][0]
        self.assertEqual(recovered["seed"], job["seed"])
        self.assertEqual(recovered["attempts"][-1]["status"], "interrupted")

    def test_false_pass_prevention(self):
        output = self.path.parent / "output.txt"
        marker = soak.MARK + '{"passed":true}\n'
        for content, code in ((marker, 1), ("", 0), (marker * 2, 0), ("SCRIPT ERROR: invalid\n" + marker, 0)):
            output.write_text(content, encoding="utf8")
            with self.assertRaises(RuntimeError):
                soak.record(output.parent, code, soak.MARK)
        output.write_text(marker, encoding="utf8")
        self.assertTrue(soak.record(output.parent, 0, soak.MARK)["passed"])


if __name__ == "__main__":
    unittest.main()
