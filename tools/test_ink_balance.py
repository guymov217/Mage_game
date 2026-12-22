"""Synthetic receipts only. The real play smoke test is tests/test_ink_balance.gd."""
from contextlib import redirect_stdout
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

    def test_budget_resumes_and_rejects_mismatched_engine(self):
        with tempfile.TemporaryDirectory() as tmp, redirect_stdout(io.StringIO()), \
                patch.object(ib, "ROOT", Path(tmp) / "mock_game"), \
                patch.object(ib, "catalogue", return_value={179: SPELL}), \
                patch.object(ib, "manifest", return_value=META), patch.object(ib, "run_one") as play:
            args = ["ink_balance.py", "--out", tmp, "--cases", "179", "--seeds", "4-5", "--budget", "1"]
            play.side_effect = [round_row(4), round_row(5) | {"engine": "different"}, round_row(5)]
            with patch("sys.argv", args):
                ib.main()
                with self.assertRaises(ValueError):
                    ib.main()
                ib.main()
                ib.main()
            with patch("sys.argv", ["ink_balance.py", "--review", tmp]):
                ib.main()
            self.assertEqual([c.args[3] for c in play.call_args_list], [4, 5, 5])
            self.assertEqual(ib.read(Path(tmp) / "summary.json")["rounds"], 2)


if __name__ == "__main__":
    unittest.main()
