"""Small synthetic fixtures. Never launch the engine or touch a game save."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import spell_route as route


PLAN = [["fire"], ["fire", "fire"], ["fire", "water"], ["blood", "water"],
        ["illusion"], ["illusion", "illusion"], ["illusion", "light"]]
ROSTER = {"fire": dict(symbol="M", mvp=True), "water": dict(symbol="wave", mvp=True),
          "blood": dict(symbol="drop", mvp=False), "illusion": dict(symbol="question", mvp=False),
          "light": dict(symbol="plus", mvp=False)}
CAT = {"schools": set(ROSTER), "forms": {"bolt", "burst"}}


class SpellRouteTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.folder = Path(self.tmp.name)
        self.events = []
        self.rows = []
        self.emit("session", 0, id="a"*24, schema=1, automated=True, declared="script")

    def emit(self, event, attempt, **kwargs):
        self.events.append(dict(event=event, attempt=attempt, seq=len(self.events)+1, ms=len(self.events)*10, **kwargs))

    def add(self, case, status="hit"):
        order = PLAN[case-1]
        n = len(self.rows)+1
        glyphs = [ROSTER[x]["symbol"] for x in order]
        row = dict(case=case, attempt=n, status=status, order=order, symbols=glyphs, read=order, glyphs=glyphs,
                   clean=True, forward=True, ending="bolt", form="bolt", subject=order[0], body=order[0],
                   payload=order[1] if len(order)>1 else "", copies=1, mix="steam", route="standard" if case==1 else "mix",
                   draw_s=1, draw_ticks=121, charged_at=2, fired_at=2.125, auto=False, travel_ticks=42,
                   mana_before=100, mana=11, debt=0, quoted_mana=11, quoted_debt=0, hit_target=True, ward=False,
                   part="torso", impulse_ns=20, applied_ns=15, contact_mps=23, accuracy=0.95, range_m=12,
                   voxels_lost=3, blood_loss=0.2, displacement_m=0.7)
        if case == 4:
            row.update(route="lab", reactions=order, strengths=[0.6, 0.4], mana=0, quoted_mana=0, debt=7, quoted_debt=7)
        if case >= 5:
            effect = {5: "decoy", 6: "echoes", 7: "dispelled"}[case]
            row.update(route="lab", impulse_ns=0, applied_ns=0, reactions=list(dict.fromkeys(order)),
                       strengths=[0.64, 0.36] if case == 7 else [1.0],
                       illusion=effect, decoy_m=0 if case == 7 else 1.35)
        self.rows.append(row)
        self.emit("start", n, mode="school_lab", arena="courtyard", players=2, network=False)
        if status != "denied":
            self.emit("draw", n)
            if status == "refused":
                self.emit("refused", n)
            else:
                self.emit("release", n, subject=order[0], order=order, form="bolt")
        self.emit("result", n, outcome="left")

    def verify(self, first=1, count=None):
        profile = self.folder / "profile"
        profile.mkdir(exist_ok=True)
        receipt = profile / ("session-" + "a"*24 + ".jsonl")
        receipt.write_text("".join(json.dumps(e)+"\n" for e in self.events), "utf-8")
        log = self.folder / "engine.log"
        log.write_text("".join(route.PREFIX + json.dumps(r)+"\n" for r in self.rows), "utf-8")
        return route.verify(self.folder, route.selected(first, count or len(self.rows)), PLAN, ROSTER, CAT)

    def test_selection(self):
        self.assertEqual(len(route.selected(1, None)), 812)
        self.assertEqual(list(route.selected(812, None)), [812])
        for first, count in [(0, 1), (1, 0), (811, 3), (813, None)]:
            with self.assertRaises(ValueError):
                route.selected(first, count)

    def test_same_glyph_pair_and_debt_are_real(self):
        for case in range(1, 5):
            self.add(case)
        self.emit("end", 0)
        result = route.summarize(self.verify())
        self.assertEqual(result["singles"]["hits"], 1)
        self.assertEqual(result["pairs"]["hits"], 3)
        self.assertEqual(result["pairs"]["routes"], {"mix": 2, "lab": 1})

    def test_range_starts_with_attempt_one_and_exposes_denials(self):
        self.add(2, "denied")
        self.add(3, "refused")
        self.add(4, "miss")
        self.emit("end", 0)
        report = route.summarize(self.verify(first=2))
        self.assertEqual(report["pairs"]["exact_releases"], 1)
        self.assertEqual(report["pairs"]["hits"], 0)
        for case, name in enumerate(("denied", "refused", "other"), 2):
            self.assertEqual(report[name][0]["case"], case)

    def test_mismatched_or_extra_release_rejected(self):
        self.add(3)
        self.emit("end", 0)
        for key, bad in [("subject", "water"), ("order", ["water", "fire"]), ("form", "burst"),
                         ("event", "backfire")]:
            with patch.dict(self.events[3], {key: bad}), self.assertRaises(ValueError):
                self.verify(first=3)
        self.events.insert(4, dict(self.events[3]))
        for i, event in enumerate(self.events):
            event["seq"] = i+1
        with self.assertRaises(ValueError):
            self.verify(first=3)

    def test_no_false_positive_from_clock_payment_or_scenery(self):
        self.add(3)
        self.emit("end", 0)
        for key, bad in [("hit_target", False), ("applied_ns", 0), ("ward", True), ("draw_ticks", 1),
                         ("auto", True), ("payload", ""), ("mana", 0), ("clean", False), ("forward", False),
                         ("attempt", 2), ("mix", ""), ("route", "lab")]:
            with patch.dict(self.rows[0], {key: bad}), self.assertRaises(ValueError):
                self.verify(first=3)

    def test_no_approval_for_incomplete_person_or_remote_session(self):
        self.add(1)
        with self.assertRaises(ValueError):
            self.verify()
        self.emit("end", 0)
        for i, key, bad in [(0, "declared", "person"), (0, "automated", False), (1, "network", True),
                            (1, "mode", "duel"), (4, "outcome", "won"), (1, "ms", 99999)]:
            with patch.dict(self.events[i], {key: bad}), self.assertRaises(ValueError):
                self.verify()
        with self.assertRaises(ValueError):
            self.verify(count=2)

    def test_phantom_is_a_verified_contact_without_a_blow(self):
        for case in (5, 6, 7):
            self.add(case, "phantom")
        self.emit("end", 0)
        report = route.summarize(self.verify(first=5))
        self.assertEqual(report["singles"]["hits"], 0)
        self.assertEqual(report["singles"]["verified_phantoms"], 1)
        self.assertEqual(report["pairs"]["verified_phantoms"], 2)
        self.assertFalse(report["other"])
        for i, key, bad in [(0, "decoy_m", 0), (1, "illusion", "decoy"), (2, "decoy_m", 1.35),
                            (0, "applied_ns", 1), (1, "impulse_ns", 1), (0, "status", "hit")]:
            with patch.dict(self.rows[i], {key: bad}), self.assertRaises(ValueError):
                self.verify(first=5)

    def test_old_phantom_receipts_prove_only_contact(self):
        self.add(5, "no_transfer")
        for key in ("illusion", "decoy_m", "applied_ns", "displacement_m"):
            del self.rows[0][key]
        self.emit("end", 0)
        report = route.summarize(self.verify(first=5))
        self.assertEqual(report["singles"]["contacts_only"], 1)
        self.assertEqual(report["singles"]["verified_phantoms"], 0)
        self.assertEqual(report["other"][0]["status"], "no_transfer")

    def test_delayed_bodies_require_order_ticket_timing_and_identity(self):
        self.add(4)
        plan, roster = route.orders(route.ROOT)
        for case, body, ticket in [(506, "water", "tide_cast"), (559, "beasts", "beast_ticket"),
                                   (775, "beasts", "beast_ticket")]:
            order = plan[case-1]
            symbols = [roster[name]["symbol"] for name in order]
            row = dict(self.rows[0], case=case, order=order, read=order, symbols=symbols, glyphs=symbols,
                       subject=order[0], payload=order[1], body=body, reactions=order,
                       launch_ticket=ticket, launch_serial=100000001, piece_serial=100000001, spawn_ticks=25)
            route.check_hit(row, order, roster)
            for key, bad in [("body", "space"), ("launch_ticket", "resonance"), ("spawn_ticks", 0),
                             ("spawn_ticks", 43), ("piece_serial", 100000002), ("launch_serial", 1.5),
                             ("reactions", order[::-1]), ("ward", True), ("applied_ns", 0)]:
                with self.subTest(case=case, key=key), self.assertRaises(ValueError):
                    route.check_hit(dict(row, **{key: bad}), order, roster)
            old = {k: v for k, v in row.items() if k not in route.LAUNCH_FIELDS}
            old["body"] = order[0]
            with self.assertRaises(ValueError):
                route.check_hit(old, order, roster)
            with self.assertRaises(ValueError):
                route.check_hit(dict(old, spawn_ticks=25), order, roster, archived=True)
            route.check_hit(old, order, roster, archived=True)
            self.assertTrue(old["legacy_subject_bolt"])

    def test_resonance_starts_at_release_and_requires_its_own_ticket(self):
        for subject, payload in (("time", "sound"), ("sound", "time")):
            order = [subject, payload]
            row = dict(case=1, body=subject, launch_ticket="resonance", launch_serial=7,
                       piece_serial=7, spawn_ticks=0, travel_ticks=67)
            route.check_primary(row, order, archived=False)
            for key, bad in [("body", payload), ("launch_ticket", "beast_ticket"),
                             ("piece_serial", 8), ("spawn_ticks", 1)]:
                with self.subTest(key=key), self.assertRaises(ValueError):
                    route.check_primary(dict(row, **{key: bad}), order, archived=False)
            with self.assertRaises(ValueError):
                route.check_primary(row, [subject], archived=True)

    def test_reaction_order_and_budget(self):
        self.add(4)
        self.emit("end", 0)
        for key, bad in [("strengths", [1, 1]), ("reactions", ["water", "blood"]), ("strengths", [])]:
            with patch.dict(self.rows[0], {key: bad}), self.assertRaises(ValueError):
                self.verify(first=4)

    @patch("spell_route.subprocess.run")
    def test_extra_gate_clearance_is_explicit_and_only_for_the_blink(self, run):
        for cases in (range(558, 560), range(559, 561), range(775, 776)):
            with self.assertRaises(ValueError):
                route.run_batch("dummy", self.folder, cases, 10, gate_space=True)
        self.assertFalse(run.called)
        route.run_batch("dummy", self.folder, range(559, 560), 10, gate_space=True)
        self.assertEqual(run.call_args.kwargs["env"]["ORDAN_ROUTE_GATE_SPACE"], "1")

    @patch("spell_route.subprocess.run")
    def test_isolated_script_configuration(self, fake_run):
        with patch.dict(route.os.environ, ORDAN_QA_CAPTURE="person", ORDAN_DUEL_ADDRESS="ignored", ORDAN_ROUTE_GATE_SPACE="1"):
            route.run_batch("dummy", self.folder, range(65, 69), 30)
        cmd = fake_run.call_args.args[0]
        env = fake_run.call_args.kwargs["env"]
        self.assertEqual(cmd[-3:], ["--", "--probe", "spell_route"])
        self.assertEqual(cmd[cmd.index("--fixed-fps")+1], "120")
        self.assertIn("--headless", cmd)
        self.assertIn("--single-threaded-scene", cmd)
        self.assertEqual(env["ORDAN_QA_CAPTURE"], "script")
        self.assertNotIn("ORDAN_DUEL_ADDRESS", env)
        self.assertNotIn("ORDAN_ROUTE_GATE_SPACE", env)
        self.assertEqual(env["ORDAN_ROUTE_FIRST"], "65")
        self.assertEqual(env["ORDAN_ROUTE_COUNT"], "4")
        for key in route.PROFILE_VARS:
            self.assertEqual(env[key], str(self.folder / "profile"))


if __name__ == "__main__":
    unittest.main()
