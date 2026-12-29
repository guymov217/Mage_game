extends "res://tests/aperture_kit.gd"
const ID := "wrench"
const ORDER := "size+metal"


func test_wrench_polarity_changes_live_mass_radius_and_bare_impact() -> void:
	for back in [false, true]:
		var m := await lab_match(BOOK[ID])
		await lane(m, 10.61, 5.0)
		var f := m.wizard(1).f
		var at := f.torso.global_position
		var c := await small_cast(m, ID, at) if back else await cast_pair(m, BOOK[ID], "bolt", at)
		if windy_paid(c, ID, "bolt") and t.check(c.reverse == back and c.thrown.size() == 1, "one oriented shot"):
			var p: SolidPieces.Piece = c.thrown[0]
			var r := p.radius
			var kg := p.mass_kg
			var marks: Dictionary = c.told
			await Kit.steps(self, HZ / 6)
			t.check(p.in_flight() and (p.radius < r if back else p.radius > r), "physical radius follows polarity")
			t.check(p.mass_kg < kg if back else p.mass_kg > kg, "physical mass follows polarity")
			if t.check(await until(HZ, func(): return marks.has("pressure")), "bare target receives the iron"):
				t.eq(float(marks.scale_hit) > 1.54, not back, "distance applies at contact")
				t.check(marks.has("bare") and not marks.has("plate") and marks.drive <= Tuning.f("combo.max_push"), "bare impact without a false plate")
		await Kit.close(self, m)


func test_wrench_close_plate_control_lightning_and_retirement() -> void:
	for disrupt in [true, false]:
		var m := await duel()
		await lane(m, 3.1, 5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["lorica", "manica"])
		await Kit.steps(self, 6)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("tug")), "impulse on worn iron"):
				var q: Dictionary = c.tugs[0]
				t.check(c.tugs.size() == 1 and notes.scale_hit < c.cfg.fixture_scale, "one short-range plate")
				t.eq(q.tile.ad.forge_owner, c.get_instance_id(), "the actual plate is reserved")
				t.check(q.spent > 0 and q.spent <= c.cfg.pull_mps, "finite pull budget")
				if disrupt:
					pairs_of(m).touch("lightning", "burn", q.at)
					t.check(notes.has("scrambled"), "arc contact cancels the magnet")
				else:
					c.retire()
				t.check(c.tugs.is_empty() and not q.tile.ad.has("forge_owner"), "release on counter or retirement")
				t.check(not RuneTrap.claim_control(f, 0.1), "one claim preserves immunity")
		await Kit.close(self, m)


func test_wrench_queued_refusal_or_changed_side_cannot_pull() -> void:
	for deny in [true, false]:
		var m := await duel()
		await lane(m, 8.7, 5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["lorica"])
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "real travelling iron"):
			var p: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			var waiting: Dictionary = c._measure_hits.waiting
			var state := {}
			m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, hit: Dictionary):
				if p == piece and hit.get("fighter") == f and waiting.size() == 1:
					state["queued"] = true
					if deny:
						f.untouchable = true
					else:
						for body: Fighter in [f, m.wizard(0).f]:
							body.set_meta(&"duel_side", 0)
							body.set_meta(&"duel_players", 4))
			await Kit.steps(self, HZ)
			t.check(state.has("queued") and waiting.is_empty(), "contact expired or rejected")
			t.check(not notes.has("pressure") and not notes.has("plate") and not notes.has("wrenched"), "no follow-through on stale hostility or refused hit")
		await Kit.close(self, m)


func test_wrench_held_ray_spends_one_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "beam", f.torso.global_position)
	if windy_paid(c, ID, "beam"):
		var notes: Dictionary = c.told
		var ledger: Dictionary = c._given
		var cap: float = c.budget
		for i in 65:
			aim_at(m, f.torso.global_position)
			await Kit.steps(self, 1)
		var ci := m.court.caster
		ci.unpress(ci.wand_hand())
		await Kit.steps(self, 6)
		t.check(hits.size() >= 2 and notes.has("pulses"), "held beam has delivered follow-up contact")
		t.check(float(ledger.get(f.get_instance_id(), INF)) <= cap + 0.001, "one total momentum budget")
		t.check(not is_instance_valid(c) or c.jet.is_empty(), "beam ends on release")
	await Kit.close(self, m)


func test_wrench_scrambled_flight_keeps_mass_but_cannot_magnetise() -> void:
	var m := await duel()
	await lane(m, 8.7, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica"])
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one bolt"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var lens: Dictionary = p.get_meta(&"waxing_lens")
		var bright: Array = c._picture(0.1, p.vel.length(), lens)
		pairs_of(m).touch("lightning", "burn", p.pos)
		var cold: Array = c._picture(0.1, p.vel.length(), lens)
		t.check(bright.size() > cold.size() and cold.size() > 20, "filings disperse but the solid pellet remains")
		t.check(notes.has("scrambled") and p.in_flight(), "arc reached a physical projectile")
		t.check(await until(HZ, func(): return notes.has("pressure")), "ordinary blunt contact remains")
		t.check(not notes.has("plate") and not notes.has("wrenched") and not notes.has("tug"), "no residual pull")
	await Kit.close(self, m)


func test_wrench_does_not_transfer_a_grip_to_new_armour() -> void:
	var m := await duel()
	await lane(m, 3.1, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica"])
	await Kit.steps(self, 6)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("tug")), "acquired a live plate"):
			var q: Dictionary = c.tugs[0]
			var spent: float = q.spent
			f.set_armor_pieces([])
			f.set_armor_pieces(["lorica", "manica"])
			await Kit.steps(self, 3)
			t.check(c.tugs.is_empty() and not q.tile.ad.has("forge_owner"), "old plate released")
			t.eq(float(q.spent), spent, "new metal cannot inherit the impulse")
	await Kit.close(self, m)


func test_wrench_plate_answers_a_drawn_rival_bolt_once() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still", "pairs_both_seats":true})
	await lane(m, 1.61, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue"):
		var marks: Dictionary = c.told
		var replies := gravity_hits(m, f, ORDER)
		var attacks := gravity_hits(m, me, ORDER)
		var enemy := await rival_casts(m, BOOK[ID])
		if windy_paid(enemy, ID, "bolt"):
			t.check(enemy.source == f and enemy != c, "a separate paid rival spell")
			t.check(await until(HZ, func(): return marks.has("returned")), "plating responds after enemy contact")
			await Kit.steps(self, 12)
			t.check(attacks.size() == 1 and replies.size() == 1 and marks.get("returned") == f.get_instance_id(), "one real impact and a single reply")
	await Kit.close(self, m)
