"""Checks for the diagnostic wrapper. No game install or player save required."""
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import recheck_pair as rc


class RecheckTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        base = root / "tests"
        base.mkdir()
        (base / "test_demo.gd").write_text("func test_ok(): pass\nfunc test_late(): pass\n", encoding="utf8")
        self.args = SimpleNamespace(draw=[], first=[], include=[], log=[])
        self.log = root / "test.log"
        owner = patch.object(rc, "ROOT", root)
        owner.start()
        self.addCleanup(owner.stop)

    def test_failed_draw_keeps_the_same_id_form_and_seed(self):
        good = dict(id="demo", form="nova", seed=12, exact=True, paid=True, launched=True)
        miss = dict(good, seed=24, exact=False)
        self.log.write_text("".join("TRIAL " + json.dumps(row) + "\n" for row in (good, miss, miss)),
                            encoding="utf8")
        self.args.log = [self.log]
        self.assertEqual(rc.plan(self.args)[0], [("demo", "nova", "24")])

    def test_replay_must_be_paid_and_have_no_official_row(self):
        wanted = [("demo", "nova", "12")]
        result = dict(id="demo", form="nova", seed=12, exact=True, paid=True, launched=True)
        row = "DIAG_ONLY " + json.dumps(result)
        self.assertTrue(rc.confirm_draws([row], wanted))
        for key in ("paid", "exact", "launched"):
            self.assertFalse(rc.confirm_draws(["DIAG_ONLY " + json.dumps(dict(result, **{key: False}))], wanted))
        self.assertFalse(rc.confirm_draws([row, "TRIAL {}"], wanted))
        self.assertFalse(rc.confirm_draws([row, row], wanted))
        self.assertFalse(rc.confirm_draws([row], [("demo", "nova", "24")]))

    def test_no_passing_summary_with_skipped_or_duplicated_case(self):
        self.log.write_text("FAIL test_demo.test_late (83 ms)\n", encoding="utf8")
        self.args.log = [self.log]
        _, priority, suites, expected = rc.plan(self.args)
        self.assertEqual(suites, ["test_demo"])
        self.assertEqual(priority, ["test_demo.test_late"])
        lines = ["ok   test_demo.test_late (3 ms)", "ok   test_demo.test_ok (2 ms)", "2 passed, 0 failed"]
        self.assertTrue(rc.confirm_cases(lines, expected, priority))
        self.assertFalse(rc.confirm_cases([lines[0], "1 passed, 0 failed"], expected, priority))
        self.assertFalse(rc.confirm_cases([lines[0], *lines[:2], "3 passed, 0 failed"], expected, priority))
        self.assertFalse(rc.confirm_cases([lines[1], lines[0], lines[2]], expected, priority))

    def test_invalid_input_fails_closed(self):
        for bad in ("test_demo.test_absent", "test_demo", "test_../unsafe.test_x"):
            self.args.first = [bad]
            with self.assertRaises(ValueError):
                rc.plan(self.args)
        self.args.first = []
        self.args.draw = [("demo", "nova", "0")]
        with self.assertRaises(ValueError):
            rc.plan(self.args)

    def test_no_empty_success(self):
        with self.assertRaises(ValueError):
            rc.plan(self.args)
        self.args.log = [self.log]
        self.log.write_text("FAIL test_demo.gd setup\n", encoding="utf8")
        with self.assertRaises(ValueError):
            rc.plan(self.args)


if __name__ == "__main__":
    unittest.main()
