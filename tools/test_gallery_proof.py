"""Run python -B tools/test_gallery_proof.py. Synthetic public logs only."""
from contextlib import redirect_stderr
import io
import json
import unittest
from unittest.mock import patch

import league_probe as probe


def samples(seats=4, opened=False):
    # Two frames carry the first warning so one may be dropped. Seat A
    # returns in round two, or in the same round for a respawning room.
    rows = []
    states = [(0, 0), (1, 0), (1, 0), (2, 1), (2, 0), (2, 0), (0, 0)]
    for seq, pair in enumerate(states, 1):
        # The game logs integer centimetres, byte yaw and two boolean flags.
        bodies = [[-2 * seq, 10 * i, 165, 255, i == 0 and seq == 6, False] for i in range(seats)]
        bells = [[100 * i, -20, pair[i] if i < 2 else 0] for i in range(seats)]
        rows.append([seq, 2 if seq == 7 and not opened else 1, bodies, bells, 2 * seats])
    return rows


def journal(rows):
    return "\n".join("PUBLIC_POSE " + json.dumps(row) for row in rows)


def compare(sent, seen, *, teams=False, opened=False, winner=3, score=(0, 0, 0, 2), frames=None):
    receipt = dict(winner=winner, score=list(score), frames=len(seen) if frames is None else frames)
    return probe.check_gallery_proof(journal(sent), journal(seen), receipt, len(score), teams, opened)


class GalleryProofTests(unittest.TestCase):
    def test_loss_is_allowed_when_all_events_survive(self):
        for teams, opened, winner, score in (
                (False, False, 2, [0, 0, 2]), (False, False, 3, [0, 0, 0, 2]),
                (True, False, 3, [0, 0, 0, 2, 2, 2]), (False, True, 7, [0] * 7 + [1])):
            with self.subTest(seats=len(score)):
                rows = samples(len(score), opened)
                result = compare(rows, rows[:2] + rows[3:], teams=teams, opened=opened,
                                 winner=winner, score=score)
                self.assertEqual(result["server_frames"], 7)
                self.assertEqual(result["matched_frames"], 6)
                self.assertEqual(result["matched_bodies"], 6 * len(score))
                self.assertEqual(result["matched_bells"], 6 * len(score))

    def test_quantized_values_and_status_are_exact(self):
        for column, value in enumerate((-2, 32, 166, 254, True, True)):
            with self.subTest(column=column), self.assertRaisesRegex(ValueError, "differ at sequence 2"):
                seen = samples()
                seen[1][2][-1][column] = value
                compare(samples(), seen)

    def test_matching_invalid_types_still_fail(self):
        for column, value in ((2, 165.0), (4, 0)):
            with self.subTest(column=column), self.assertRaisesRegex(ValueError, "malformed"):
                rows = samples()
                rows[0][2][0][column] = value
                compare(rows, rows)

    def test_no_duplicate_sequences_or_extra_receipt_frames(self):
        rows = samples()
        duplicate = rows + rows[-1:]
        for sent, seen in ((rows, duplicate), (duplicate, rows)):
            with self.assertRaisesRegex(ValueError, "repeated"):
                compare(sent, seen)
        with self.assertRaisesRegex(ValueError, "missing observations"):
            compare(rows, rows, frames=8)

    def test_missing_warning_clear_elimination_or_return(self):
        rows = samples()
        for missing, error in (((2, 3), "warning"), ((4,), "warning"), ((5, 6), "cancellation"),
                               ((6,), "elimination"), ((7,), "return")):
            with self.subTest(missing=missing), self.assertRaisesRegex(ValueError, error):
                compare(rows, [row for row in rows if row[0] not in missing])
        rows[4][3][1][2] = 2
        with self.assertRaisesRegex(ValueError, "second bell discharged"):
            compare(rows, rows)

    def test_wrong_winner_or_score(self):
        rows = samples()
        for change in (dict(winner=2), dict(score=[0, 0, 0, 1])):
            with self.subTest(change=change), self.assertRaisesRegex(ValueError, "verdict"):
                compare(rows, rows, **change)

    def test_unsupported_proof_flags_stop_before_setup(self):
        for flags in ("--friends 4 --arena bell_market", "--friends 4 --gallery",
                      "--arena bell_market --gallery", "--friends 4 --coop 1 --arena bell_market --gallery"):
            with self.subTest(flags=flags), patch("sys.argv", ["probe", "--gallery-proof", *flags.split()]), \
                    patch.object(probe.tempfile, "mkdtemp", side_effect=AssertionError("started setup")), \
                    redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as error:
                probe.main()
            self.assertEqual(error.exception.code, 2)


if __name__ == "__main__":
    unittest.main()
