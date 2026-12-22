import copy
import json
import tempfile
import unittest
from pathlib import Path

import map_assessment as audit


def game(number=1, mirror=None, seats=4, arena="lake", run="a" * 24):
    row = {"v": 1, "number": number, "arena": arena, "seats": seats, "run": run,
           "status": "played", "winner": 0, "mirror_of": mirror,
           "half_turn": mirror is not None, "rounds": []}
    for n in (1, 2):
        row["rounds"].append({"round": n, "time_s": 8.2, "winner": 0, "cause": "hands",
                              "foe_m": [11.31] * seats, "obstacle_m": [1.8] * seats,
                              "release_s": [0.45, 0.49, 0.51, None][:seats],
                              "hit_s": [None, 1.21, 1.23, 1.22][:seats],
                              "hazard_pulses": [0] * seats, "thaws": 0, "refreezes": 0})
    return row


def excluded(number, status):
    row = game(number)
    row.update(winner=None, status=status, rounds=[])
    return row


class MapAssessmentTests(unittest.TestCase):
    def write(self, *items):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        path = Path(folder.name) / "local.jsonl"
        path.write_text("".join(json.dumps(r) + "\n" for r in items), encoding="utf-8")
        return path

    def test_no_missing_match_is_claimed(self):
        data = audit.summarize(audit.read([self.write(excluded(1, "forfeit"), game(2))]))
        self.assertEqual(len(data), 11)
        self.assertEqual(sum(m["played"] for m in data), 1)
        self.assertNotIn((4, "courtyard"), [(m["seats"], m["arena"]) for m in data])
        lake = next(m for m in data if m["played"])
        self.assertEqual(lake["excluded"], {"forfeit": 1})
        self.assertEqual(lake["swaps"], 0)
        self.assertEqual(lake["unpaired"], 1)
        self.assertEqual(sum(lake["paired_results"].values()), 0)

    def test_only_mirrored_scores_and_distinct_host_runs(self):
        a, b, c = game(), game(2, 1), game(3)
        b["winner"] = 1
        for r in b["rounds"]:
            r["winner"] = 1
        b["half_turn"] = False
        other = game(run="b" * 24)
        data = audit.summarize(audit.read([self.write(a, b, c), self.write(other)]))
        lake = next(m for m in data if m["played"])
        self.assertEqual(lake["paired_results"], {"A": 1, "B": 1, "draw": 0})
        self.assertEqual(lake["results"], {"A": 3, "B": 1, "draw": 0})
        self.assertEqual((lake["swaps"], lake["half_turns"], lake["unpaired"]), (1, 0, 2))

    def test_side_minimum_missing_timings_and_draw(self):
        row = game()
        a, b = row["rounds"]
        b.update(hit_s=[None] * 4, winner=1, thaws=3, refreezes=2)
        row["winner"] = -1
        row["rounds"].append(dict(b, round=3, thaws=0, refreezes=0, winner=-1))
        lake = next(m for m in audit.summarize(audit.read([self.write(row)])) if m["played"])
        self.assertEqual(lake["results"]["draw"], 1)
        self.assertEqual(lake["round_results"], {"A": 1, "B": 1, "draw": 1})
        self.assertEqual(lake["sides"]["A"]["hit"], {"rounds": 1, "median_s": a["hit_s"][1]})
        self.assertEqual(lake["sides"]["B"]["hit"], {"rounds": 1, "median_s": 1.22})
        self.assertEqual(lake["thaws"], 3)
        self.assertEqual(lake["refreezes"], 2)

    def test_no_duplicate_or_invalid_pairs(self):
        with self.assertRaises(ValueError):
            audit.read([self.write(game()), self.write(game())])
        for items in ([game(2)], [game(), game(2, 1, arena="library")], [game(), game(2, 1, seats=2)],
                      [game(), game(2, 1), game(3, 1)], [game(), game(2, 1), game(3, 2)],
                      [game(), game(2, 1, run="c" * 24)], [excluded(1, "cancelled"), game(2, 1)],
                      [game(mirror=1)], [game(arena="courtyard")], [game(arena="bell_market")]):
            with self.subTest(items=items), self.assertRaises(ValueError):
                audit.read([self.write(*items)])

    def test_reject_inconsistent_evidence(self):
        base = game()
        for changes in ({"status": "cancelled"}, {"winner": -1}, {"winner": False},
                        {"rounds": base["rounds"][:1]}, {"handle": "private"}, {"half_turn": True}):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                audit.read([self.write(dict(base, **changes))])
        for changes in ({"hit_s": [8.5] * 4}, {"release_s": [True] * 4}, {"foe_m": [0] * 3},
                        {"cause": "forfeit"}, {"hazard_pulses": [-1] * 4}, {"time_s": float("nan")}):
            row = copy.deepcopy(base)
            row["rounds"][0].update(changes)
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                audit.read([self.write(row)])

    def test_missing_side_samples_do_not_turn_into_zero(self):
        row = game(seats=2, arena="graveyard")
        row["rounds"][0].update(hazard_pulses=[1, 4], obstacle_m=[None, 0.4])
        data = audit.summarize(audit.read([self.write(row)]))
        sides = next(m["sides"] for m in data if m["played"])
        self.assertEqual(sides["A"]["hit"], {"rounds": 0, "median_s": None})
        self.assertEqual(sides["A"]["obstacle_m"], [1.8, 1.8])
        self.assertEqual(sides["B"]["hazard_pulses"], 4)
        self.assertEqual(sides["B"]["obstacle_m"], [0.4, 1.8])


if __name__ == "__main__":
    unittest.main()
