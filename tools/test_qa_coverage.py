"""Synthetic observer receipts for the local summarizer. No engine, save or network."""

import json
from pathlib import Path
import tempfile
import unittest

import qa_coverage as qa


CAT = {"schools": {"fire", "water"}, "forms": {"burst", "bolt"},
       "orders": {"fire>fire", "fire>water", "water>fire", "water>water"}}


class Feed:
    def __init__(self, source="agent", automated=False):
        self.rows = []
        self.n = 0
        self.put("session", schema=1, id="a"*24, automated=automated, declared=source)

    def put(self, event, **data):
        attempt = 0 if event in ("session", "end", "script") else self.n
        self.rows.append(dict(seq=len(self.rows)+1, event=event, attempt=attempt, ms=len(self.rows)*15, **data))

    def start(self, beat):
        self.n += 1
        if beat == 34:
            self.put("start", mode="rector", arena="great_hall", players=2)
        else:
            self.put("start", mode="story", arena="library", beat=beat)

    def cast(self, *order, event="release"):
        self.put("draw")
        self.put(event, subject=order[0], order=order or [], form="bolt")
        self.rows[-1]["order"] = list(order)

    def win(self, beat):
        self.start(beat)
        self.cast("fire")
        self.put("result", outcome="won")

    def as_session(self):
        return qa.parse(self.rows, CAT)

    def write(self, folder):
        path = folder / ("session-" + "a"*24 + ".jsonl")
        path.write_text("".join(json.dumps(row)+"\n" for row in self.rows), "utf-8")
        return path


class TestCoverage(unittest.TestCase):
    def test_screen_is_optional_and_never_a_room_or_an_action(self):
        self.assertIsNone(Feed("script", True).as_session()["screen"])
        f = Feed("script", True)
        f.put("screen", entry="first_run", screen="language")
        f.put("end")
        session = f.as_session()
        self.assertEqual(session["screen"], {"entry": "first_run", "screen": "language"})
        self.assertEqual(session["source"], "automation")
        self.assertFalse(session["runs"] or session["actions"] or session["spells"] or session["wins"])
        report = qa.summary([session], CAT)
        self.assertEqual(sum(info["starts"] for info in report["modes"].values()), 0)
        self.assertEqual(report["sessions_with_releases"], 0)

    def test_screen_requires_script_and_exact_record_fields(self):
        for source, automated in (("agent", True), ("person", False), ("script", False)):
            f = Feed(source, automated)
            f.put("screen", entry="maker", screen="maker")
            with self.assertRaises(ValueError):
                f.as_session()
        for change in ({"attempt": 1}, {"screen": "unknown"}, {"entry": "other"}, {"name": "extra"}):
            f = Feed("script", True)
            f.put("screen", entry="maker", screen="maker")
            f.rows[1].update(change)
            with self.assertRaises(ValueError):
                f.as_session()

    def test_seminar_is_separate_from_the_story(self):
        f = Feed()
        for stage in (0, 1, 1, 2):
            f.n += 1
            f.put("start", mode="seminar", arena="library", stage=stage, beat=-1)
            f.cast("fire")
            f.put("result", outcome="won")
        session = f.as_session()
        self.assertEqual(session["wins"], [])
        report = qa.summary([session], CAT)
        self.assertEqual([room["wins_with_local_release"] for room in report["seminar_rooms"]], [1, 2, 1])
        self.assertEqual(report["modes"]["story"]["starts"], 0)
        for change in ({"beat": 0}, {"arena": "lake"}, {"stage": -1}, {"stage": 3}, {"network": True}):
            row = f.rows[1].copy()
            f.rows[1].update(change)
            with self.assertRaises(ValueError):
                f.as_session()
            f.rows[1] = row

    def test_full_ordered_run_requires_rector_after_chapter_eight(self):
        f = Feed()
        f.start(0)
        f.put("result", outcome="lost")
        for i in range(34):
            f.win(i)
        self.assertEqual(qa.summary([f.as_session()], CAT)["story_and_rector_in_one_session"], 0)
        f.win(34)
        f.put("end")
        data = qa.summary([f.as_session()], CAT)
        self.assertEqual(data["story_and_rector_in_one_session"], 1)
        self.assertEqual(data["chapters"][1]["lost_attempts"], 1)
        self.assertEqual(data["chapters"][1]["first_beat_starts"], 2)
        self.assertEqual(data["chapters"][8]["complete_in_one_session"], 1)
        self.assertEqual(data["modes"]["rector"]["wins_with_local_release"], 1)

    def test_partial_sessions_cannot_be_spliced(self):
        first, second = Feed(), Feed()
        for i in range(35):
            (first if i % 2 else second).win(i)
        result = qa.summary([first.as_session(), second.as_session()], CAT)
        self.assertEqual(result["story_and_rector_in_one_session"], 0)
        self.assertEqual(result["chapters"][1]["missing_active_wins"], [])
        self.assertEqual(result["chapters"][1]["complete_in_one_session"], 0)

    def test_result_without_local_release_does_not_earn_active_win(self):
        f = Feed()
        f.start(34)
        f.put("result", outcome="won")
        f.start(2)
        f.put("result", outcome="left")
        f.start(3)
        data = qa.summary([f.as_session()], CAT)
        self.assertEqual(data["modes"]["rector"]["won"], 1)
        self.assertEqual(data["modes"]["rector"]["wins_with_local_release"], 0)
        self.assertEqual(data["beats"][2]["left"], 1)
        self.assertEqual(data["beats"][3]["unfinished"], 1)
        self.assertEqual(data["closed"], 0)

    def test_script_cannot_inflate_person_or_agent_results(self):
        for declared in ("agent", "person", "script"):
            for automated in (False, True):
                with self.subTest(declared=declared, automated=automated):
                    f = Feed(declared, automated)
                    f.win(0)
                    if not automated and declared != "script":
                        f.put("script")
                    self.assertEqual(f.as_session()["source"], "automation")

    def test_pairs_doubles_reversals_and_unearned_casts(self):
        f = Feed()
        f.cast("fire", "water")
        f.cast("water", "fire")
        f.cast("water", "water")
        f.cast("fire", "fire", event="backfire")
        f.cast("fire", "fire", event="echo")
        f.cast("fire", "fire", event="crumble")
        f.put("fizzle")
        f.put("unmatched")
        data = qa.summary([f.as_session()], CAT)
        self.assertEqual(data["ordered_pairs"]["unseen"], ["fire>fire"])
        self.assertEqual(data["reversed_pairs_both_observed"], 1)
        self.assertEqual(data["forms"]["counts"]["bolt"], 3)
        self.assertEqual(data["actions"]["backfire"], 1)

    def test_wave_evidence_must_be_observed(self):
        f = Feed()
        f.n += 1
        f.put("start", mode="coop", network=True, players=4, arena="lake", difficulty=3)
        for i in range(1, 11):
            f.put("wave", number=i)
            if i != 7:
                f.put("clear", number=i)
        f.put("result", outcome="won")
        data = qa.summary([f.as_session()], CAT)
        self.assertNotIn(7, data["waves_by_difficulty"][3]["cleared"])
        self.assertEqual(data["waves_by_difficulty"][3]["ten_in_one_match"], 0)
        self.assertEqual(data["room_sizes"]["network/coop/4"]["won"], 1)
        self.assertEqual(data["waves_by_difficulty"][1]["started"], [])

    def test_duplicate_and_conflicting_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            other = root / "copies"
            other.mkdir()
            f = Feed("person")
            f.win(2)
            f.write(root)
            f.write(other)
            summary = qa.collect([root, other], CAT)
            self.assertEqual(summary["duplicate_ids"], 1)
            self.assertEqual(summary["cohorts"]["declared_person"]["sessions"], 1)
            f.put("script")
            f.write(other)
            summary = qa.collect([root, other], CAT)
            self.assertEqual(summary["conflicting_ids_excluded"], 1)
            self.assertFalse(any(s["sessions"] for s in summary["cohorts"].values()))

    def test_invalid_sequence_and_foreign_fields_cannot_reach_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            f = Feed()
            f.win(1)
            f.rows[1]["mode"] = "untrusted-text"
            f.write(root)
            data = qa.collect([root], CAT)
            self.assertEqual(data["invalid_files"], 1)
            self.assertNotIn("untrusted-text", json.dumps(data))
            f.rows[1]["mode"] = "story"
            f.rows[-1]["seq"] += 1
            with self.assertRaises(ValueError):
                f.as_session()

    def test_second_result_for_same_room_is_rejected(self):
        f = Feed()
        f.win(4)
        f.put("result", outcome="won")
        with self.assertRaises(ValueError):
            f.as_session()

    def test_review_fields_have_no_automatic_grade(self):
        report = qa.collect([], CAT)
        self.assertTrue({"readability", "fun", "independent participants"} <= set(report["manual_review_required"]))
        self.assertNotIn("passed", report)


if __name__ == "__main__":
    unittest.main()
