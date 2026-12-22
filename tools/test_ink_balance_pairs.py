"""Synthetic archives only. No engine or player data needed."""
from contextlib import redirect_stdout
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import ink_balance as ib
import ink_balance_pairs as pairs
from test_ink_balance import META, SPELL, round_row


def sample(seed, shots, winner=0, lost=(20, 30), case=179):
    row = round_row(seed)
    template = row["bills"].pop()
    for i, (at, hit) in enumerate(shots):
        release = {"route": "lab", "id": i + 1, "at": at}
        bill = {**template, "release": release}
        if hit is None:
            del bill["contact"]
        else:
            bill["contact"] = {"target": hit, "guarded": False}
        row["bills"].append(bill)
    n = len(shots)
    row.update(case=case, issued=[n, 2], paid_events=n, exact=n, draws=n + 1,
               total_debt=2 * n, pool_debt=2 * n, winner=winner, cause="time", elapsed=45,
               direct=sum(hit is True for _, hit in shots), voxels_lost=list(lost))
    if case == 314:
        row.update({k: SPELL[k][::-1] for k in ("order", "symbols")})
    return row


class Matched(unittest.TestCase):
    def test_equal_counts_are_cut_per_seed_by_release_not_billing_order(self):
        a = sample(4, [(5, True), (3, True)], winner=1, lost=(120, 40))
        b = sample(4, [(6, True), (1, None), (2, False)], lost=(70, 130))
        b["bills"][-1]["contact"]["guarded"] = True
        b.update(blocked=1)
        # The extra release belongs to the other side on seed 7.
        result = pairs.compare({4: a, 7: sample(7, [(1, False), (3, True)])},
                               {4: b, 7: sample(7, [(2, True)]), 9: sample(9, [])})
        self.assertEqual(result["shared_seeds"], [4, 7])
        self.assertEqual(result["reference_only"], [9])
        self.assertEqual(result["status"], "inconclusive_small")
        self.assertEqual(result["case"]["equal_shots"]["direct"], 2)
        self.assertEqual(result["reference"]["equal_shots"], {
            "shots": 3, "direct": 1, "direct_rate": 1 / 3, "blocked": 1, "no_contact_record": 1})
        for side in ("case", "reference"):
            self.assertEqual(result[side]["extra_shots"]["direct"], 1)
        self.assertEqual(result["first_exact_caster_delta_s"], {"n": 2, "median": .5})
        self.assertEqual(result["equal_shot_median_gap_delta_s"], {"n": 1, "median": 1})
        self.assertEqual(result["first_exact_fight_delta_s"], {"n": 0, "median": None})
        self.assertEqual(result["paired_timeouts"]["margin_delta"]["median"], -70)
        self.assertEqual(result["paired_timeouts"]["lost_with_at_least_as_many_direct_as_reference_win"], [4])

    def test_zero_releases_and_missing_order_do_not_invent_exposure(self):
        a = sample(5, [(1, True), (1, False)])  # tie across the cut
        b = sample(6, [(None, True), (2, False)])
        left = {4: sample(4, []), 5: a, 6: b}
        right = {s: sample(s, [(1, True)]) for s in left}
        result = pairs.compare(left, right)
        self.assertEqual(result["unresolved_shot_seeds"], [5, 6])
        self.assertEqual(result["no_common_shot_seeds"], [4])
        self.assertEqual(result["reference"]["extra_shots"]["shots"], 1)
        self.assertIsNone(result["case"]["equal_shots"]["direct_rate"])
        self.assertEqual(result["equal_shot_rounds"], 0)
        self.assertEqual(result["case"]["rounds"], 3)
        self.assertEqual(pairs.compare(left, {})["status"], "untested")

    def test_clocks_stay_separate_and_only_two_timeout_scores_are_paired(self):
        a, b = sample(2, [(3, True)]), sample(2, [(1, True)])
        a["bills"][0]["release"]["round_s"] = 2
        b["cause"] = "fall"
        result = pairs.compare({2: a}, {2: b})
        self.assertIsNone(result["first_exact_fight_delta_s"]["median"])
        self.assertIsNone(result["paired_timeouts"]["margin_delta"]["median"])
        b["bills"][0]["release"]["round_s"] = 0
        self.assertEqual(pairs.compare({2: a}, {2: b})["first_exact_fight_delta_s"]["median"], 2)

    def test_screen_is_recomputed_on_the_intersection(self):
        left = {s: sample(s, [(1, True)]) for s in range(1, 22)}
        right = {s: sample(s, [(2, True)]) for s in range(2, 23)}
        self.assertEqual(pairs.compare(left, right)["status"], "descriptive")
        del right[2]
        self.assertEqual(pairs.compare(left, right)["status"], "inconclusive_small")
        left[4]["bills"][0]["paid"] = 0
        self.assertEqual(pairs.compare(left, right)["status"], "check_cost")

    def test_review_preserves_archive_and_rejects_incompatible_receipts(self):
        plan = {179: SPELL, 314: {**SPELL, "order": SPELL["order"][::-1], "symbols": SPELL["symbols"][::-1]}}
        with tempfile.TemporaryDirectory() as folder, patch.object(ib, "catalogue", return_value=plan), \
                patch.object(ib, "manifest", return_value=META | {"source": "later"}), \
                patch.object(ib, "run_one") as run:
            root = Path(folder)
            (root / "rows").mkdir()
            ib.write(root / "manifest.json", META)
            ib.write(root / "rows/179-1.json", sample(1, [(3, True)]))
            path = root / "rows/314-1.json"
            original = sample(1, [(2, False)], case=314)
            ib.write(path, original)
            before = {p: p.read_bytes() for p in root.rglob("*") if p.is_file()}
            args = ["pairs", "--review", folder, "--cases", "314", "--reference", "179"]
            with patch("sys.argv", args), redirect_stdout(io.StringIO()) as output:
                self.assertEqual(pairs.main(), 0)
            self.assertEqual(json.loads(output.getvalue())["comparisons"]["314"]["shared_seeds"], [1])
            self.assertEqual(before, {p: p.read_bytes() for p in root.rglob("*") if p.is_file()})
            for bad in ({"source": "wrong"}, {"engine": "other"}, {"tier": 4}, {"direct": 1}, {"smoke": True}):
                ib.write(path, original | bad)
                with self.assertRaises(ValueError):
                    pairs.load_archive(root, plan)
            run.assert_not_called()


if __name__ == "__main__":
    unittest.main()
