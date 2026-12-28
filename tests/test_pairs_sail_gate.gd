extends "res://tests/sail_kit.gd"
const ID := "sail_gate"
const ORDER := "air+space"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await sail_bot(true)
	await friendly_flue(ID, ORDER)


func test_gust_to_an_entry_then_a_real_landing_beyond_the_wall() -> void:
	var m := await duel()
	await lane(m, 5.72, 5.0)
	var f := m.wizard(1).f
	var wall := flue_cover(m.court, foot_of(f) + Vector3(1.67, 1.36, 0.0), Vector3(0.19, 2.72, 3.36))
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ, func(): return notes.has("goal")), "the far floor fitted the complete rig"):
			var g: Dictionary = c.gates[0]
			var art := []
			c.paint(art)
			t.check(art.size() > 110 and notes.has("pressure") and g.passes == 0 and f.torso.global_position.x < wall.global_position.x, "live front and two visible mouths, still on this side")
			if t.check(await until(HZ, func(): return notes.has("passed")), "pushed through the actual mouth"):
				var q: Dictionary = c.trips[0]
				t.check(hits.size() == 1 and hits[0].h.point.x < wall.global_position.x, "pressure wound drained on the near side")
				t.check(g.passes == 1 and q.carry_mps > 0.0 and q.carry_mps <= Tuning.f("combo.max_push"), "one real bounded speed")
				t.check(f.torso.global_position.x > wall.global_position.x and absf(f.torso.global_position.y - q.y - Tuning.f("space.drop_height_m")) < 0.2, "body crosses the obstacle in one transit")
				t.check(not RuneTrap.claim_control(f, 0.1), "single control spent on this trip")
				if t.check(await until(HZ * 2, func(): return notes.has("landed")), "real far floor touchdown"):
					await Kit.steps(self, 4)
					t.check(f.alive and not f.has_meta(&"floor_door_cast") and not f.has_meta(&"freefall_first"), "all motion permissions cleared")
					t.check(q.done and q.foot.x > wall.global_position.x and notes.landed in RuneTrap.shins_of(f), "the foot takes the landing")
					if t.check(hits.size() == 2, "one blow, one landing"):
						t.check(hits[0].h.momentum() + hits[1].h.momentum() <= budget + 0.001, "one paid envelope")
	await Kit.close(self, m)


func test_mark_can_be_sealed_roofed_or_denied_by_prior_immunity() -> void:
	for mode: String in ["arcane", "cover", "immune", "brace"]:
		var m := await duel()
		await lane(m, 5.74, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("goal")), "preview before " + mode):
				var g: Dictionary = c.gates[0]
				match mode:
					"arcane":
						pairs_of(m).touch("arcane", "bolt", g.exit)
					"cover":
						flue_cover(m.court, g.exit + UP, Vector3(2.19, 0.19, 2.19))
					"immune":
						t.check(RuneTrap.claim_control(f, 1.2), "control already spent before entry")
					"brace":
						f.stoop = 1.0
				await Kit.steps(self, HZ)
				t.check(notes.has("pressure") and g.passes == 0 and not notes.has("passed") and not f.has_meta(&"floor_door_cast"), "no stale jump after " + mode)
				if mode != "brace":
					t.check(notes.has({"arcane":"closed", "cover":"unsafe", "immune":"immune"}[mode]), "specific stopping reason " + mode)
		await Kit.close(self, m)


func test_cover_in_front_blocks_the_pressure_itself() -> void:
	var m := await duel()
	await lane(m, 5.9, 5.0)
	var f := m.wizard(1).f
	flue_cover(m.court, Vector3(0.0, 1.39, 5.0), Vector3(0.24, 2.78, 4.82))
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not notes.has("pressure") and not notes.has("passed"), "a gate cannot turn a blocked cast into a hit")
	await Kit.close(self, m)


func test_backing_into_the_coat_gate_spends_it_instead_of_hitting_a_bystander() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 4.47, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue") and t.check(c.told.has("escape"), "a clear exit behind the wearer"):
		var notes: Dictionary = c.told
		var g: Dictionary = c.gates[0]
		m.inputs[0].move_axis = Vector2(0, -1)
		var did := await until(HZ, func(): return notes.has("self_pass"))
		m.inputs[0].move_axis = Vector2.ZERO
		if t.check(did, "a real backward step crossed the entry"):
			t.check(c.coat <= 0.0 and g.passes == 1 and not notes.has("returned"), "one escape consumes the reply")
			await Kit.steps(self, HZ * 2)
			t.check(notes.has("skid") and not notes.has("landed") and not me.has_meta(&"floor_door_cast") and me.alive, "the voluntary escape does no fall wound")
	await Kit.close(self, m)
