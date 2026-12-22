"""Offline orchestration tests. No Godot, sockets, native profile or engine needed."""
from contextlib import redirect_stderr, redirect_stdout
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import phase6_workers as workers

base = workers.base


class TestWorkers(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "game"
        self.root.mkdir()
        (self.root / "project.godot").touch()
        self.out = self.root.parent / "logs"
        self.out.mkdir()
        self.path = self.out / "phase6.json"
        self.config = {"schema": 1, "profile": "full", "games": 50,
                       "seed": 604021, "source_sha256": "frozen"}
        self.procs = []
        self.order = []
        self.peak = 0
        self.bad = {}
        self.interrupt = False
        self.logs = io.StringIO()
        for obj in (redirect_stdout(self.logs), redirect_stderr(self.logs)):
            obj.__enter__()
            self.addCleanup(obj.__exit__, None, None, None)

        def replace(target, attr, *args, **kwargs):
            stub = patch.object(target, attr, *args, **kwargs)
            self.addCleanup(stub.stop)
            return stub.start()

        replace(base, "ROOT", self.root)
        replace(base, "start_child", self.start)
        replace(base, "execute", self.network)
        self.spawn = replace(base.subprocess, "Popen", side_effect=AssertionError("Real process"))
        self.addCleanup(self.spawn.assert_not_called)
        self.identity = replace(base, "fingerprint", return_value="frozen")
        self.room = replace(workers, "windows_headroom", return_value=24000)
        replace(workers.shutil, "which", return_value=str(self.root / "project.godot"))
        replace(workers.time, "sleep", side_effect=self.sleep)

    def invoke(self, *flags):
        return workers.main(["--out", str(self.out), "--full", *flags])

    def checkpoint(self):
        return json.loads(self.path.read_text("utf8"))

    def sleep(self, _s):
        if self.interrupt:
            raise KeyboardInterrupt
        for p in self.procs:
            if not p.killed:
                p.done = True

    def network(self, _exe, job, _home, _timeout):
        self.assertEqual(job["id"], "net-rejoin")
        self.assertTrue(all(p.joined for p in self.procs))
        self.order.append("network")
        return {"post_drop_frames": 7}

    def start(self, _exe, root, home, args, network):
        self.assertFalse(network)
        self.assertEqual(root, self.root)
        self.assertEqual(args[0], "phase6_soak")
        _, mode, kind, seed, index = args
        row = {"mode": mode, "kind": kind, "seed": int(seed), "index": int(index)}
        key = f"{kind}-{mode}-{int(index)+1:03}"
        job = next(j for j in self.checkpoint()["jobs"] if j["id"] == key)
        self.assertEqual(job["status"], "running")
        self.assertEqual(job["attempts"][-1]["status"], "running")
        self.assertEqual(job["seed"], row["seed"])
        self.order.append(key)
        home.mkdir()
        stats = {"players": 4, "rounds": 1, "arena": "lake", "seconds": 480,
                 "causes": ["time"], "creatures": 7, "returns": 17}
        row.update(stats=stats, passed=True)
        row.update(self.bad.get(key, {}))
        (home / "output.txt").write_text(base.MARK + json.dumps(row), encoding="utf8")

        class Fake:
            pid = 123
            killed = joined = done = False
            folder = home

            def poll(self):
                return 0 if self.done else None

            def kill(self):
                self.killed = True

            def wait(self):
                self.joined = True

        self.procs.append(Fake())
        self.peak = max(self.peak, sum(not c.joined for c in self.procs))
        return self.procs[-1]

    def test_default_pool_reconnect_barrier_and_serial_resume(self):
        self.assertEqual(self.invoke("--limit", "8"), 0)
        self.assertEqual(self.peak, 2)
        self.assertEqual(self.order[5], "network")
        self.assertEqual(len({p.folder for p in self.procs}), 7)
        self.assertTrue(all(p.joined and not p.killed and not p.folder.exists() for p in self.procs))
        loaded = base.load(self.path, self.config)
        self.assertEqual(loaded["summary"]["jobs"]["ok"], 8)
        self.assertEqual(self.invoke("--workers", "1", "--limit", "1"), 0)
        self.assertEqual(self.order[-1], "full-open-001")
        self.assertEqual(self.checkpoint()["summary"]["jobs"]["ok"], 9)

    def test_status_is_readonly_while_two_jobs_are_running(self):
        self.invoke("--modes", "open", "--limit", "2")
        state = self.checkpoint()
        for job in state["jobs"][9:11]:
            job["status"] = "running"
            job["attempts"].append({"started_utc": "now", "status": "running"})
        base.save(self.path, state)
        before = self.path.read_bytes()
        self.logs.seek(0)
        self.logs.truncate()
        with patch.object(base, "exclusive", side_effect=AssertionError("Writer lock")):
            self.assertEqual(workers.main(["--out", str(self.out), "--status"]), 0)
        report = json.loads(self.logs.getvalue())
        self.assertEqual(len(report["running_at_checkpoint"]), 2)
        self.assertEqual(report["full_only"]["seats"]["open"], {"4": 1})
        self.assertEqual(self.path.read_bytes(), before)

    def test_low_ram_defers_without_attempt(self):
        self.room.return_value = 100
        self.assertEqual(self.invoke("--memory-wait", "0"), 75)
        self.assertFalse(self.order)
        self.assertEqual(self.checkpoint()["summary"]["jobs"]["pending"], 256)

    def test_memory_and_unknown_fallback_caps(self):
        self.room.return_value = 6800
        self.assertEqual(self.invoke("--workers", "4", "--limit", "3"), 0)
        self.assertEqual(self.peak, 1)
        self.assertEqual(self.invoke("--job", "net-rejoin", "--memory-wait", "0"), 75)
        self.room.return_value = None
        self.assertEqual(self.invoke("--workers", "4", "--skip-network", "--limit", "5"), 0)
        self.assertEqual(self.peak, 2)
        self.room.return_value = 20000
        self.assertEqual(self.invoke("--workers", "4", "--skip-network", "--limit", "5"), 0)
        self.assertEqual(self.peak, 4)

    def test_failed_receipt_drains_existing_work_then_retains_evidence(self):
        self.bad["fault-duel-001"] = {"seed": 9}
        self.assertEqual(self.invoke(), 1)
        self.assertEqual(len(self.order), 2)
        self.assertEqual(self.checkpoint()["jobs"][1]["status"], "ok")
        self.bad.clear()
        self.assertEqual(self.invoke("--retry-failed", "--limit", "1"), 0)
        state = self.checkpoint()
        self.assertEqual(state["summary"]["ever_failed"], ["fault-duel-001"])
        self.assertEqual([a["status"] for a in state["jobs"][0]["attempts"]], ["failed", "ok"])
        self.assertFalse(state["summary"]["all_local_checks_clean_50"])

    def test_interrupt_stops_only_owned_processes_and_preserves_seeds(self):
        self.interrupt = True
        with self.assertRaises(KeyboardInterrupt):
            self.invoke()
        self.assertEqual(len(self.procs), 2)
        self.assertTrue(all(p.killed and p.joined and not p.folder.exists() for p in self.procs))
        self.assertEqual(self.checkpoint()["summary"]["jobs"]["interrupted"], 2)
        self.interrupt = False
        self.assertEqual(self.invoke("--limit", "2"), 0)
        self.assertEqual(self.order[:2], self.order[2:])
        self.assertFalse(self.checkpoint()["summary"]["unclean_exit"])

    def test_different_project_and_engine_cannot_borrow_results(self):
        self.invoke("--limit", "1")
        self.identity.return_value = "different"
        with self.assertRaisesRegex(RuntimeError, "Different build"):
            self.invoke()
        self.identity.return_value = "frozen"
        (self.root / "project.godot").write_bytes(b"changed binary")
        with self.assertRaisesRegex(ValueError, "Engine changed"):
            self.invoke()
        self.assertEqual(len(self.procs), 1)

    def test_edit_during_match_stops_even_keep_going(self):
        self.identity.side_effect = ["frozen", "edited"]
        with self.assertRaisesRegex(RuntimeError, "source verification"):
            self.invoke("--keep-going")
        jobs = self.checkpoint()["summary"]["jobs"]
        self.assertEqual((jobs["failed"], jobs["interrupted"], jobs["ok"]), (1, 1, 0))
        self.assertEqual(len(self.procs), 2)

    def test_coverage_excludes_smoke_and_counts_full_boss_only_when_seen(self):
        state = base.load(self.path, self.config)
        for job in state["jobs"]:
            if job["id"] in ("fault-coop-001", "full-coop-001", "full-coop-002"):
                job["status"] = "ok"
                record = {"arena": "library", "players": 2, "difficulty": 2, "wave": 5,
                          "bosses": {"5": "forgotten_lecturer"}}
                job["attempts"].append({"status": "ok", "elapsed_s": 77, "result": record})
        base.save(self.path, state)
        state["jobs"].append(dict(state["jobs"][9], kind="smoke", id="smoke-coop-001"))
        coverage = workers.diagnostics(state)["full_only"]
        self.assertEqual(coverage["coop_bosses_seen"], {"forgotten_lecturer": 2})
        self.assertEqual(coverage["coop_distinct_seat_difficulty_arena"], 1)
        self.assertEqual(coverage["coop_wave_reached"], {5: 2})

    def test_frozen_source_and_override_guards(self):
        frozen = self.root.parent / "frozen"
        (frozen / "tools").mkdir(parents=True)
        (frozen / "project.godot").touch()
        helper = frozen / "tools/phase6_soak.py"
        helper.write_bytes(b"another runner")
        with self.assertRaisesRegex(ValueError, "Frozen runner"):
            self.invoke("--project", str(frozen), "--plan-only")
        helper.write_bytes(Path(base.__file__).read_bytes())
        self.assertEqual(self.invoke("--project", str(frozen), "--plan-only"), 0)
        self.assertEqual(base.ROOT, frozen)
        (frozen / "override.cfg").touch()
        with self.assertRaisesRegex(ValueError, "override.cfg"):
            self.invoke("--project", str(frozen), "--limit", "1")
        self.assertFalse(self.order)

    def test_late_error_in_output_must_not_become_a_pass(self):
        def inject(_s):
            for p in self.procs:
                with (p.folder / "output.txt").open("a", encoding="utf8") as log:
                    log.write("\nERROR: detached body\n")
        with patch.object(workers.time, "sleep", side_effect=inject):
            self.assertEqual(self.invoke("--limit", "1"), 1)
        self.assertTrue(self.procs[0].killed and self.procs[0].joined)
        self.assertEqual(self.checkpoint()["summary"]["ever_failed"], ["fault-duel-001"])

    def test_single_writer_and_plan_only(self):
        self.assertEqual(self.invoke("--plan-only"), 0)
        self.assertFalse(self.order)
        with base.exclusive(self.out / "phase6.lock"):
            with self.assertRaisesRegex(RuntimeError, "writer"):
                self.invoke("--limit", "1")
        self.assertFalse(self.order)


if __name__ == "__main__":
    unittest.main()
