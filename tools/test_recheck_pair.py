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
        self.args = SimpleNamespace(draw=[], first=[], include=[], log=[], only_first=False)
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

    def test_all_priority_groups_and_complete_inventory_required(self):
        cases = ["test_a.test_late", "test_b.test_late"]
        names = [cases[0], "test_a.test_ok", cases[1], "test_b.test_ok"]

        def confirm(order):
            log = [f"ok   {k} (3 ms)" for k in order] + [f"{len(order)} passed, 0 failed"]
            return rc.confirm_cases(log, set(names), cases)

        self.assertTrue(confirm(names))
        self.assertFalse(confirm(names[:2] + names[2:][::-1]))
        self.assertFalse(confirm(names[2:] + names[:2]))
        self.assertFalse(confirm(names + ["test_c.test_unrelated"]))
        self.assertFalse(confirm(names + names[:1]))

    def test_mixed_rerun_needs_both_signals_in_one_process(self):
        row = dict(id="demo", form="nova", seed=24, exact=True, paid=True, launched=True)
        self.log.write_text("DIAG_ONLY " + json.dumps(dict(row, launched=False))
                            + "\nFAIL test_demo.test_late (2 ms)\n", encoding="utf8")
        self.args.log = [self.log]
        self.args.godot = "demo-godot"
        self.args.timeout = 50
        drawing = ["DIAG_ONLY " + json.dumps(row)]
        suites = ["ok   test_demo.test_late (1 ms)", "ok   test_demo.test_ok (2 ms)", "2 passed, 0 failed"]
        with patch.object(rc, "run") as run:
            rc.replay(self.args)
            run.assert_called_once()
            exe, args, first, verify, limit = run.call_args.args
            self.assertEqual((exe, first, limit), ("demo-godot", ["test_demo.test_late"], 50))
            self.assertEqual(args, ["--test", "test_demo.gd", "--replay-draws",
                                    "demo", "nova", "24"])
            self.assertTrue(verify(drawing + suites))
            self.assertFalse(verify(drawing))
            self.assertFalse(verify(suites))

    def test_raw_engine_diagnostics_precede_ok_and_preserve_failure_order(self):
        log = ("[test] test_demo.test_late call\n"
               "ERROR: late transform\n   at: scene/3d/node.cpp\n"
               "[test] test_demo.test_late cleanup\nSCRIPT ERROR: detached\n"
               "ok   test_demo.test_late (8 ms)\n"
               "[test] test_demo.test_ok reset save\n[test] test_demo.test_ok call\n"
               "FAIL test_demo.test_ok (2 ms)\n1 passed, 1 failed\n")
        self.log.write_text(log, encoding="utf-8-sig")
        self.args.log = [self.log, self.log]
        draws, cases, suites, _ = rc.plan(self.args)
        self.assertEqual((draws, cases, suites), ([], ["test_demo.test_late", "test_demo.test_ok"], ["test_demo"]))

    def test_fatal_can_end_trace_before_result(self):
        self.log.write_text("[test] test_demo.test_ok call\nFATAL: abort\n", encoding="utf8")
        self.args.log = [self.log]
        self.assertEqual(rc.plan(self.args)[1], ["test_demo.test_ok"])

    def test_clean_neighbour_not_selected_and_files_do_not_share_state(self):
        self.log.write_text("[test] test_demo.test_late call\nok   test_demo.test_late (1 ms)\n"
                            "[test] test_demo.test_ok call\nERROR: detached\n", encoding="utf8")
        self.args.log = [self.log]
        self.assertEqual(rc.plan(self.args)[1], ["test_demo.test_ok"])
        other = self.log.with_name("other.log")
        other.write_text("ERROR: no context\n", encoding="utf8")
        self.args.log.append(other)
        with self.assertRaises(ValueError):
            rc.plan(self.args)

    def test_stray_or_ambiguous_raw_error_fails_even_with_an_explicit_case(self):
        self.args.first = ["test_demo.test_ok"]
        self.args.log = [self.log]
        call = "[test] test_demo.test_late call\n"
        for prefix in ("", "[test] test_demo.test_late reset save\n", "[test] test_demo.test_late cleanup\n",
                       call + "ok   test_demo.test_late (5 ms)\n", call + "FAIL test_demo.test_late (5 ms)\n",
                       call + "1 passed, 0 failed\n", call + "[test] test_demo.test_ok call\n",
                       call + "[test] test_demo.test_ok cleanup\n", call + "ok   test_demo.test_ok (2 ms)\n",
                       "[test] test_demo.test_missing call\n"):
            with self.subTest(prefix=prefix), self.assertRaises(ValueError):
                self.log.write_text(prefix + "ERROR: cannot attribute\n", encoding="utf8")
                rc.plan(self.args)

    def test_only_first_runs_one_partial_process_and_cannot_pass_for_full(self):
        other = rc.ROOT / "tests/test_extra.gd"
        other.write_text("func test_busy(): pass\nfunc test_more(): pass\n", encoding="utf8")
        a, b = "test_demo.test_late", "test_extra.test_more"
        self.args.first = [a, b, a]
        self.args.only_first = True
        self.args.godot, self.args.timeout = "demo-godot", 30
        wanted = ["DIAG_METHODS_ONLY", f"DIAG_OK {a} (81 ms)", f"DIAG_OK {b} (44 ms)", "DIAG_TOTAL ok=2 failures=0"]
        ordinary = [f"ok   {a} (81 ms)", f"ok   {b} (44 ms)", "2 passed, 0 failed"]
        with patch.object(rc, "run") as run:
            rc.replay(self.args)
            run.assert_called_once()
            _, request, first, verify, _ = run.call_args.args
            self.assertEqual(request, ["--test", "test_demo.gd,test_extra.gd", "--diag-cases-only"])
            self.assertEqual(first, [a, b])
            self.assertTrue(verify(wanted))
            self.assertFalse(verify(ordinary))
            self.assertFalse(rc.confirm_cases(wanted, {a, b}, first))
            self.assertFalse(rc.confirm_cases(wanted + ordinary, {a, b}, first))
            for rows in (wanted + ordinary, wanted[:2] + wanted[1:], wanted[1:], wanted[:-1],
                         wanted[:-1] + ["DIAG_TOTAL ok=2 failures=1"], wanted + wanted[-1:],
                         wanted[:1] + [wanted[2], wanted[1]] + wanted[-1:], wanted[:2] + wanted[-1:],
                         wanted[:2] + ["DIAG_OK test_extra.test_busy (5 ms)"] + wanted[-1:],
                         wanted[:2] + [wanted[1]] + wanted[-1:], wanted + ["TRIAL {}"], wanted + ["ERROR: bad"]):
                with self.subTest(rows=rows):
                    self.assertFalse(verify(rows))

    def test_diagnostic_order_groups_interleaved_requests_without_repeating_any(self):
        first = ["test_x.test_second", "test_y.test_one", "test_x.test_first"]

        def results(order):
            return ["DIAG_METHODS_ONLY", *(f"DIAG_OK {first[i]} (1 ms)" for i in order),
                    "DIAG_TOTAL ok=3 failures=0"]

        self.assertTrue(rc.confirm_selected(results([2, 0, 1]), first))
        for order in ([1, 2, 0], [2, 1, 0], [2, 2, 1], [], [2, 0, 1, 1]):
            self.assertFalse(rc.confirm_selected(results(order), first))

    def test_diagnostics_still_require_the_draw_and_original_test_method(self):
        row = dict(id="demo", form="nova", seed=24, exact=True, paid=True, launched=True)
        self.args.draw = [("demo", "nova", "24")]
        self.args.godot, self.args.timeout = "demo-godot", 30
        self.args.only_first = True
        with patch.object(rc, "run") as run:
            with self.assertRaises(ValueError):
                rc.replay(self.args)
            self.args.first = ["test_demo.test_ok"]
            self.args.include = ["test_demo"]
            with self.assertRaises(ValueError):
                rc.replay(self.args)
            run.assert_not_called()
            self.args.include = []
            rc.replay(self.args)
            run.assert_called_once()
            _, request, _, verify, _ = run.call_args.args
            self.assertEqual(request, ["--test", "test_demo.gd", "--replay-draws",
                                       "demo", "nova", "24", "--diag-cases-only"])
            ok = ["DIAG_METHODS_ONLY", "DIAG_OK test_demo.test_ok (4 ms)", "DIAG_TOTAL ok=1 failures=0"]
            draw = "DIAG_ONLY " + json.dumps(row)
            self.assertTrue(verify([draw, *ok]))
            self.assertFalse(verify([*ok, draw]))
            self.assertFalse(verify(ok))
            self.assertFalse(verify(["DIAG_ONLY " + json.dumps(dict(row, paid=False)), *ok]))

    def test_replay_a_mixed_partial_failure_log(self):
        self.log.write_text("DIAG_METHODS_ONLY\n[test] test_demo.test_late call\n"
                            "DIAG_OK test_demo.test_late (5 ms)\n[test] test_demo.test_ok call\n"
                            "FAIL test_demo.test_ok (6 ms)\nDIAG_TOTAL ok=1 failures=1\n", encoding="utf8")
        self.args.log = [self.log]
        self.assertEqual(rc.plan(self.args)[1], ["test_demo.test_ok"])

    def test_diagnostic_trace_error_ends_at_its_success_record(self):
        self.log.write_text("DIAG_METHODS_ONLY\n[test] test_demo.test_late call\n"
                            "ERROR: stale panel\nDIAG_OK test_demo.test_late (5 ms)\n"
                            "[test] test_demo.test_ok call\nDIAG_OK test_demo.test_ok (6 ms)\n"
                            "DIAG_TOTAL ok=2 failures=0\n", encoding="utf8")
        self.args.log = [self.log]
        self.assertEqual(rc.plan(self.args)[1], ["test_demo.test_late"])

    def test_unfinished_calls_do_not_disappear_behind_an_earlier_failure(self):
        self.args.log = [self.log]
        a, b = "test_demo.test_ok", "test_demo.test_late"
        first = f"[test] {a} call\nERROR: first\nFAIL {a} (3 ms)\n"
        # Even naming the second case explicitly cannot excuse a broken log.
        self.args.first = [b]
        for tail in ("", f"[test] {b} cleanup\n", "Godot exited with code 1 (limit 5s)\n",
                     "CrashHandlerException: Program crashed with signal 11\n",
                     "Godot Engine v4.7\n", "0 passed, 3 failed\n", "DIAG_TOTAL ok=0 failures=1\n",
                     "DIAG_METHODS_ONLY\n", "TRIAL {}\n", "DIAG_ONLY {}\n"):
            with self.subTest(tail=tail), self.assertRaisesRegex(ValueError, "Unfinished method"):
                self.log.write_text(first + f"[test] {b} call\n" + tail, encoding="utf8")
                rc.plan(self.args)
        self.args.first = []
        self.log.write_text(first + f"[test] {b} call\nFATAL: crash\n", encoding="utf8")
        self.assertEqual(rc.plan(self.args)[1], [a, b])

    def test_setup_must_reach_its_own_call(self):
        self.args.log = [self.log]
        self.args.first = ["test_demo.test_ok"]
        setup = "[test] test_demo.test_late replace world\n"
        for tail in ("", "[test] test_demo.test_ok call\nERROR: wrong attribution\n",
                     "ok   test_demo.test_late (1 ms)\n", "Godot Engine v4.7\n"):
            with self.subTest(tail=tail), self.assertRaises(ValueError):
                self.log.write_text(setup + tail, encoding="utf8")
                rc.plan(self.args)

    def test_unattributed_failed_summary_is_not_an_empty_replay(self):
        self.args.log = [self.log]
        case = "test_demo.test_late"
        first = f"FAIL {case} (4 ms)\n0 passed, 3 failed\n"  # Three assertions can fail in one method.
        self.log.write_text(first, encoding="utf8")
        self.assertEqual(rc.plan(self.args)[1], [case])
        for summary in ("0 passed, 1 failed", "DIAG_TOTAL ok=0 failures=1"):
            with self.subTest(summary=summary), self.assertRaises(ValueError):
                self.log.write_text(first + summary + "\n", encoding="utf8")
                rc.plan(self.args)
        miss = dict(id="demo", form="bolt", seed=12, paid=False, exact=True, launched=False)
        self.log.write_text("DIAG_ONLY " + json.dumps(miss)
                            + "\nDIAG_METHODS_ONLY\nDIAG_OK test_demo.test_ok (1 ms)\n"
                            + "DIAG_TOTAL ok=1 failures=1\n", encoding="utf8")
        self.assertEqual(rc.plan(self.args)[:2], ([("demo", "bolt", "12")], []))

    def test_draw_only_cannot_include_hidden_method_runs(self):
        self.args.draw = [("demo", "wall", "24")]
        self.args.godot, self.args.timeout = "demo-godot", 45
        row = "DIAG_ONLY " + json.dumps(dict(id="demo", form="wall", seed=24, paid=True,
                                             exact=True, launched=True))
        with patch.object(rc, "run") as run:
            rc.replay(self.args)
            verify = run.call_args.args[3]
            self.assertTrue(verify([row]))
            for line in ("[test] test_demo.test_ok call", "DIAG_METHODS_ONLY",
                         "DIAG_OK test_demo.test_ok (1 ms)", "DIAG_TOTAL ok=1 failures=0",
                         "ok   test_demo.test_ok (3 ms)", "1 passed, 0 failed", "TRIAL {}"):
                with self.subTest(line=line):
                    self.assertFalse(verify([row, line]))
                    self.assertFalse(verify([line, row]))

    def test_cli_requires_explicit_opt_in_to_partial_runs(self):
        with patch.object(rc, "replay", return_value=True) as replay:
            for short in ("--o", "--only", "--only-f"):
                argv = ["recheck", "--first", "test_demo.test_ok", short]
                with self.subTest(short=short), patch("sys.argv", argv), patch("sys.stderr"), \
                        self.assertRaises(SystemExit) as exc:
                    rc.main()
                self.assertEqual(exc.exception.code, 2)
            replay.assert_not_called()
            with patch("sys.argv", ["recheck", "--first", "test_demo.test_ok", "--only-first"]):
                self.assertEqual(rc.main(), 0)
                self.assertTrue(replay.call_args.args[0].only_first)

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
