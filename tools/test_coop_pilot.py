import json
import unittest

import coop_pilot


class PilotEvidence(unittest.TestCase):
    def setUp(self):
        self.head = dict(source="scripted_controller", arena="library", difficulty=2, seed=29, players=1, physics_hz=120)
        self.result = dict(self.head, passed=True, cleared=list(range(1, 11)), winner=0, score=[10],
                           bosses={"5": "forgotten_lecturer", "10": "open_tome"}, hits=3,
                           cause="survived", casts=1, walked=True, invalid_casts=0)
        self.events = ["EXPEDITION_START " + json.dumps(self.head), 'EXPEDITION_CAST {"school":"earth"}']
        self.events.extend("EXPEDITION_EVENT " + json.dumps(dict(event=dict(what="cleared", wave=i)))
                           for i in self.result["cleared"])

    def check_run(self, rc=0):
        log = self.events + ["EXPEDITION_RESULT " + json.dumps(self.result)]
        return coop_pilot.assess("\n".join(log), "library", 2, 29, rc)

    def test_complete_route_and_distinct_boss(self):
        self.assertTrue(self.check_run()["passed"])
        self.result["bosses"]["10"] = "moth_mother"
        with self.assertRaises(ValueError):
            self.check_run()

    def test_unearned_final_score_is_rejected(self):
        self.events.pop()
        with self.assertRaises(ValueError):
            self.check_run()

    def test_crashes_and_duplicate_casts_are_not_evidence(self):
        self.events.append("ERROR: script failed")
        with self.assertRaises(ValueError):
            self.check_run()
        self.events[-1] = self.events[1]
        with self.assertRaises(ValueError):
            self.check_run()

    def test_failures_remain_failures(self):
        self.result.update(passed=False, winner=-1, score=[4], cleared=[1, 2, 3, 4], cause="wipe")
        self.events = self.events[:6]
        self.assertFalse(self.check_run(1)["passed"])
        with self.assertRaises(ValueError):
            self.check_run(0)

    def test_mismatched_run_or_missing_input_cannot_pass(self):
        for changes in (dict(seed=30), dict(walked=False), dict(hits=0), dict(source="person")):
            before = self.result.copy()
            self.result.update(changes)
            with self.assertRaises(ValueError):
                self.check_run()
            self.result = before
