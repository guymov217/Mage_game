"""Synthetic checks of the report validator. No Godot or network activity."""

import unittest
from unittest.mock import patch
import full_friends as full


def sample(n):
    opened = n == 8
    roles = full.NAMES[:n+1]
    server = roles[0]
    roster = list(range(2, n+2))
    rows, proof = {}, {}
    for index, role in enumerate(roles):
        rows[role] = {
            "role": role, "seat": max(0, index-1), "lean": False, "passed": True,
            "arena": "lake", "open_arena": opened, "teams": not opened,
            "out_seen": True, "returned": opened, "dodged": True, "holes": 3,
            "warning": "whirl", "pulse": "whirl", "intruder": "frog", "impact_at": 60.1,
            "fixture_at": -1.0, "dodge_m": 2.5, "rounds": [147] if opened else [147, 842],
            "casts": list(range(n)) if role == server else [],
        }
        proof[role] = {
            "role": role, "pid": index+101, "players": n, "peer": index+1,
            "roster": roster if role == server else [], "poses": {"1": 5, "2": 8},
            "score": [0]*7 + [1] if opened else [0]*(n//2) + [2]*(n//2),
        }
    return rows, proof


class Coverage(unittest.TestCase):
    def test_supported_sizes(self):
        for n in (4, 6, 8):
            full.verify(n, "lake", *sample(n))

    def test_peer_coverage(self):
        for key, value in (("pid", 101), ("peer", 7), ("players", 4), ("poses", {"1": 0}),
                           ("score", [0]*8)):
            with self.subTest(key=key):
                rows, evidence = sample(8)
                evidence["alice"][key] = value
                with self.assertRaises(ValueError):
                    full.verify(8, "lake", rows, evidence)

    def test_team_transition(self):
        rows, evidence = sample(6)
        evidence["finn"]["poses"].pop("2")
        with self.assertRaises(ValueError):
            full.verify(6, "lake", rows, evidence)

    def test_no_lightweight_or_missing_cast(self):
        for role, key, value in (("bob", "lean", True), ("server", "casts", [0, 1, 2]),
                                 ("alice", "seat", 1), ("cara", "out_seen", False)):
            with self.subTest(role=role):
                rows, evidence = sample(4)
                rows[role][key] = value
                with self.assertRaises(ValueError):
                    full.verify(4, "lake", rows, evidence)

    def test_open_world(self):
        for key, value in (("returned", False), ("dodged", False), ("intruder", ""),
                           ("warning", "leap"), ("impact_at", 65.0), ("rounds", [469])):
            with self.subTest(key=key):
                rows, evidence = sample(8)
                rows["hugo"][key] = value
                with self.assertRaises(ValueError):
                    full.verify(8, "lake", rows, evidence)

    def test_reserve_and_estimate_both_count(self):
        for low in ("physical", "commit"):
            memory = dict(physical=20000, commit=20000)
            memory[low] = full.RESERVE+100
            full.guard(memory, 100)
            with self.assertRaises(full.Deferred):
                full.guard(memory, 101)
            memory[low] = full.RESERVE-1
            with self.assertRaises(full.Deferred):
                full.guard(memory)

    def test_admission_wait_resets_after_low_sample(self):
        ample = {"physical": 17000, "commit": 17000}
        low = {"physical": 17000, "commit": full.RESERVE}
        with patch.object(full, "available", side_effect=[ample, ample, low, ample, ample, ample]) as sample, \
                patch.object(full.time, "sleep"):
            self.assertEqual(full.capacity(5000, 60), ample)
            self.assertEqual(sample.call_count, 6)

    def test_duplicate_receipt(self):
        with self.assertRaises(ValueError):
            full.record("FULL_EVIDENCE {}\nFULL_EVIDENCE {}", "FULL_EVIDENCE ")


if __name__ == "__main__":
    unittest.main()
