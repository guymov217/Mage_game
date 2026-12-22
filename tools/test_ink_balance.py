"""Synthetic receipts only. The real play smoke test is tests/test_ink_balance.gd."""
from contextlib import redirect_stdout
import csv
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import ink_balance as ib


META = dict(tier=3, seconds=45, final_at=30, hz=120, source="source")
SPELL = dict(order=["lightning", "shadow"], symbols=["Z", "crescent"], route="lab")


def round_row(seed):
    bill = dict(ok=True, paid=10, expected_mana=12, quoted_mana=12, expected_paid=10,
                debt=2, quoted_debt=2, expected_debt=2, focus=0, expected_focus=0,
                release=dict(route="lab", id=1123, auto=False), contact=dict(target=True, guarded=False))
    return dict(**META, case=179, seed=seed, complete=True, lab=True, smoke=False,
                bowed=[True, True], engine="test", elapsed=23.1, winner=0, cause="fall",
                order=SPELL["order"], symbols=SPELL["symbols"], issued=[1, 1], hits_taken=[0, 1],
                guard_attempts=[0, 0], dodges=[0, 1], down_s=[0, 3], longest_down_s=[0, 2],
                voxels_lost=[1, 17], draws=2, cancelled=1, fizzles=0, refusals=0, exact=1,
                unlinked=0, paid_events=1, bills=[bill], other_paid={}, direct=1, blocked=0,
                total_debt=2, pool_debt=2)


class Evidence(unittest.TestCase):
    def test_select_across_roster(self):
        self.assertEqual(len(ib.selection("1-28,29-812", ib.TOTAL)), 812)
        for expr in ["0", "813", "2-4,3", "5-2", "1-"]:
            with self.assertRaises(ValueError):
                ib.selection(expr, ib.TOTAL)

    def test_parser_rejects_partial_corrupt_or_mixed_rounds(self):
        row = round_row(17)
        log = ib.PREFIX + json.dumps(row) + "\n"
        self.assertEqual(ib.parse(log), row)
        for output in ("", log + log, "SCRIPT ERROR: bad\n" + log):
            with self.assertRaises(ValueError):
                ib.parse(output)
        ib.validate(row, 179, 17, SPELL, META)
        for mismatch in (dict(case=174), dict(seed=9), dict(tier=2), dict(smoke=True),
                         dict(seconds=10), dict(lab=False), dict(complete=False), dict(bowed=[False, True]),
                         dict(order=SPELL["order"][::-1]), dict(direct=0), dict(bills=[])):
            with self.assertRaises(ValueError):
                ib.validate(row | mismatch, 179, 17, SPELL, META)

    def test_small_samples_and_failures_remain_visible(self):
        self.assertEqual(ib.summarize([])["status"], "untested")
        report = ib.summarize([round_row(17)])
        self.assertTrue(report["raw_over_60"])
        self.assertEqual(report["status"], "inconclusive_small")
        rows = [round_row(i) for i in range(1, 21)]
        self.assertEqual(ib.summarize(rows)["status"], "priority_high")
        self.assertAlmostEqual(ib.adjusted_tail(20, 20), 812 * 0.6 ** 20)
        for row in rows[:7]:
            row["winner"] = 1
        self.assertEqual(ib.summarize(rows)["status"], "review_high")
        rows[7]["winner"] = -1
        self.assertEqual(ib.summarize(rows)["status"], "no_high_signal")
        for row in rows[:5]:
            row["issued"][1] = 0
        report = ib.summarize(rows)
        self.assertEqual(report["status"], "inconclusive_exposure")
        self.assertEqual((report["rounds"], report["ties"], report["losses"]), (20, 1, 7))

    def test_billing_checks_both_actual_spend_and_pool(self):
        row = round_row(1)
        for key in ("debt", "paid", "quoted_mana", "quoted_debt", "focus"):
            bill = row["bills"][0]
            self.assertFalse(ib.bill_ok(bill | {key: bill[key] + 0.1}))
        row["pool_debt"] = 0
        self.assertEqual(ib.summarize([row])["status"], "check_cost")

    def test_low_rate_is_descriptive_and_uses_the_same_evidence_gates(self):
        rows = [round_row(i) for i in range(1, 21)]
        for row in rows[:12]:
            row["winner"] = 1
        report = ib.summarize(rows)
        self.assertFalse(report["raw_under_40"])  # exactly 40%
        self.assertEqual(ib.summarize(rows[:12])["status"], "inconclusive_small")
        rows[12]["winner"] = -1
        report = ib.summarize(rows)
        self.assertEqual((report["status"], report["win_rate"]), ("review_low", 0.35))
        self.assertIsNone(report["tail_x812"])
        for row in rows[:5]:
            row["issued"][1] = 0
        self.assertEqual(ib.summarize(rows)["status"], "inconclusive_exposure")
        rows[0]["pool_debt"] = 0
        self.assertEqual(ib.summarize(rows)["status"], "check_cost")

    def test_old_timestamps_and_missing_reasons_are_not_zeroes(self):
        old = round_row(1)
        old["bills"][0]["release"]["at"] = 3.5
        legacy = ib.summarize([old])
        self.assertIsNone(legacy["first_exact_s_mean"])
        self.assertEqual(legacy["first_exact_caster_s_mean"], 3.5)
        self.assertIsNone(legacy["cancel_reasons"])
        self.assertEqual(legacy["cancels_missing_reasons"], 1)
        now = round_row(2) | {"cancel_reasons": {"dash": 1}}
        now["bills"][0]["release"].update(round_s=1.5, at=2.5)
        now["bills"].append(now["bills"][0] | {"release": dict(route="lab", id=222, round_s=0.0, at=1.0)})
        now.update(exact=2, paid_events=2, direct=2, issued=[2, 3], total_debt=4, pool_debt=4)
        none = round_row(3) | dict(bills=[], exact=0, paid_events=0, direct=0, issued=[0, 2],
                                   total_debt=0, pool_debt=0, cancelled=0, cancel_reasons={})
        for row in (old, now, none):
            ib.validate(row, 179, row["seed"], SPELL, META)
        report = ib.summarize([old, now, none])
        self.assertEqual((report["first_exact_timed_rounds"], report["first_exact_s_median"]), (1, 0.0))
        self.assertEqual((report["first_exact_caster_rounds"], report["first_exact_caster_s_mean"]), (2, 2.25))
        self.assertEqual(report["no_exact_rounds"], 1)
        self.assertEqual(report["cancel_reasons_rounds"], 2)
        self.assertEqual(report["cancel_reasons"], {"dash": 1})
        self.assertEqual(report["cancels_missing_reasons"], 1)
        del now["bills"][1]["release"]["round_s"]
        self.assertIsNone(ib.summarize([now])["first_exact_s_mean"])

    def test_diagnostic_fields_are_checked_when_present(self):
        row = round_row(1)
        for reasons in ({}, {"dash": True}, {"round": 2}, {" ": 1}, ["round"]):
            with self.assertRaises(ValueError):
                ib.validate(row | {"cancel_reasons": reasons}, 179, 1, SPELL, META)
        for value in (-1, False, float("nan"), float("inf"), "5", 46):
            row["bills"][0]["release"]["round_s"] = value
            with self.assertRaises(ValueError):
                ib.validate(row, 179, 1, SPELL, META)

    def test_no_direct_wins_have_replay_seeds_and_causes(self):
        rows = [round_row(i) for i in (10, 2, 7, 8, 9)]
        for row in rows[:4]:
            row["direct"] = 0
            row["bills"][0]["contact"]["target"] = False
        rows[0]["cause"] = "time"
        rows[2]["winner"], rows[3]["winner"] = -1, 1
        report = ib.summarize(rows)
        self.assertEqual((report["wins"], report["wins_no_direct"]), (3, 2))
        self.assertEqual(report["wins_no_direct_seeds"], "2,10")
        self.assertEqual(report["wins_no_direct_causes"], {"time": 1, "fall": 1})

    def test_archived_report_is_separate_and_never_resumes_or_relaxes_validation(self):
        with tempfile.TemporaryDirectory() as tmp, redirect_stdout(io.StringIO()), \
                patch.object(ib, "ROOT", Path(tmp) / "mock_game"), \
                patch.object(ib, "catalogue", return_value={179: SPELL}), \
                patch.object(ib, "manifest", return_value=META | {"source": "new"}), \
                patch.object(ib, "run_one") as play:
            archive, dest = Path(tmp) / "old", Path(tmp) / "report"
            (archive / "rows").mkdir(parents=True)
            path = archive / "rows/179-1.json"
            ib.write(archive / "manifest.json", META)
            ib.write(path, round_row(1))
            args = ["ink_balance.py", "--review", str(archive)]
            with patch("sys.argv", args), self.assertRaises(ValueError):
                ib.main()
            with patch("sys.argv", args + ["--report-dir", str(dest)]):
                self.assertEqual(ib.main(), 0)
                summary = ib.read(dest / "summary.json")
                self.assertTrue(summary["review_only"])
                self.assertEqual((summary["source"], summary["reporter_source"]), ("source", "new"))
                self.assertIsNone(summary["cancel_reasons"])
                with (dest / "matrix.tsv").open(encoding="utf8") as f:
                    r = next(csv.DictReader(f, delimiter="\t"))
                self.assertEqual((r["first_exact_s_mean"], r["cancel_reasons"]), ("", ""))
                self.assertFalse((archive / "summary.json").exists())
                self.assertEqual(ib.read(path), round_row(1))
            with patch("sys.argv", args + ["--report-dir", str(archive / "child")]), self.assertRaises(ValueError):
                ib.main()
            ib.write(path, round_row(1) | {"source": "different"})
            with patch("sys.argv", args + ["--report-dir", str(dest.parent / "bad")]), self.assertRaises(ValueError):
                ib.main()
            play.assert_not_called()

    def test_budget_resumes_and_rejects_mismatched_engine(self):
        with tempfile.TemporaryDirectory() as tmp, redirect_stdout(io.StringIO()), \
                patch.object(ib, "ROOT", Path(tmp) / "mock_game"), \
                patch.object(ib, "catalogue", return_value={179: SPELL}), \
                patch.object(ib, "manifest", return_value=META), patch.object(ib, "run_one") as play:
            args = ["ink_balance.py", "--out", tmp, "--cases", "179", "--seeds", "4-5", "--budget", "1"]
            play.side_effect = [round_row(4) | {"cancel_reasons": {"dash": 1}},
                                round_row(5) | {"engine": "different"}, round_row(5)]
            with patch("sys.argv", args):
                ib.main()
                with self.assertRaises(ValueError):
                    ib.main()
                ib.main()
                ib.main()
            with patch("sys.argv", ["ink_balance.py", "--review", tmp]):
                ib.main()
            self.assertEqual([c.args[3] for c in play.call_args_list], [4, 5, 5])
            summary = ib.read(Path(tmp) / "summary.json")
            self.assertEqual(summary["rounds"], 2)
            self.assertEqual(summary["cancel_reasons"], {"dash": 1})
            self.assertEqual(summary["cancels_missing_reasons"], 1)
            with (Path(tmp) / "matrix.tsv").open(encoding="utf8") as f:
                row = next(csv.DictReader(f, delimiter="\t"))
                self.assertEqual(json.loads(row["cancel_reasons"]), {"dash": 1})


if __name__ == "__main__":
    unittest.main()
