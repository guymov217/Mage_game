extends "res://tests/pair_robe_kit.gd"
const BATCH := ["undertide"]


func test_every_form_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("undertide")


func test_ordinary_enemy_drawings_reach_the_player() -> void:
	await from_the_other_seat(BATCH)


func test_ward_stops_the_summoning_bolt() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.undertide)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "an actual paid drawing"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("rose"), "Ward catches the shot before it raises anything")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_no_bone_needed_one_gasp_and_no_slash_counter() -> void:
	var m := await duel()
	await lane(m, 4.7)
	var f := m.wizard(1).f
	var grips := []
	pairs_of(m).said.connect(func(cast: Node, event: String) -> void:
		if event == "gasp":
			grips.append(cast.get_instance_id()))
	var c := await cast_pair(m, BOOK.undertide, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid jet"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("rose")), "the jet leaves water and raises one body without bones"):
			var at: Vector3 = c.body.global_position + UP
			var hp: float = c.hp
			pairs_of(m).touch("blades", "cut", at, 100.0)
			pairs_of(m).touch("life", "heal", at, 100.0)
			t.check(marks.has("through") and c.hp == hp and is_instance_valid(c.body), "cuts and Life pass without damage")
			t.check(c.body.get_meta(&"raised_by") == m.wizard(0).f.get_instance_id(), "the ordinary summon cap owns the figure")
			t.check(pairs_of(m).soaked(marks.rose), "the jet makes a real puddle")
			if t.check(await until(2 * HZ, func(): return marks.has("gasp")), "a winding reach becomes a hold"):
				t.check(pairs_of(m).blinded(f) and not RuneTrap.claim_control(f, 0.1), "one shared immunity claim")
				await Kit.steps(self, 12)
				t.check(c.drain > 0.0 and c.drain <= Tuning.f("combo.drowned.hold_s") * float(c.cfg.breath_s) + 0.5, "bounded stamina cost")
				t.check(c.attempts == 1 and f.alive and f.state != "down", "a head wrap never fells him")
				pairs_of(m).touch("fire", "burn", f.torso.global_position)
				t.check(marks.has("steam") and not c.attached() and not pairs_of(m).blinded(f), "Fire releases sight and head immediately")
				t.check(not RuneTrap.claim_control(f, 0.1), "a counter leaves the shared immunity in force")
				await Kit.steps(self, HZ)
				t.check(grips.size() == 1 and not pairs_of(m).blinded(f), "the same summon cannot take him twice")
	await Kit.close(self, m)


func test_ice_turns_a_paid_jet_once_before_touchdown() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK.undertide, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(), "a paid jet in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var side := before.normalized().cross(UP).normalized()
		pairs_of(m).touch("ice", "cold", p.pos - side * 3.0)
		t.check(p.in_flight() and p.vel == before and not c.told.has("deflected"), "remote ice cannot turn the stream")
		pairs_of(m).touch("ice", "cold", p.pos - side * 0.15)
		var after := p.vel
		t.check(c.told.has("deflected") and p.in_flight() and after.normalized().dot(side) > 0.3, "an icy impact pushes the travelling jet away")
		t.check(is_equal_approx(before.length(), after.length()) and not c.told.has("rose"), "no extra speed or premature summon")
		pairs_of(m).touch("ice", "cold", p.pos + side * 0.15)
		t.check(p.vel == after, "overlapping ice samples cannot steer it twice")
	await Kit.close(self, m)


func test_ice_halts_a_real_wader_then_a_cut_shatters_it() -> void:
	var m := await lab_match(BOOK.undertide)
	await lane(m, 6.8)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.undertide, "raise", foot_of(f))
	if t.check(is_instance_valid(c), "paid summon"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("rose")), "it rises from the caster's own water"):
			var start: Vector3 = c.body.global_position
			if t.check(await until(HZ, func(): return is_instance_valid(c.body) and start.distance_to(c.body.global_position) > 0.51), "it actually moves"):
				var here: Vector3 = c.body.global_position
				pairs_of(m).touch("ice", "cold", here + UP)
				await Kit.steps(self, 24)
				t.check(marks.has("frozen") and here.distance_to(c.body.global_position) < 0.02, "a brittle figure cannot walk")
				pairs_of(m).touch("blades", "cut", here + UP)
				t.check(marks.has("shattered") and not is_instance_valid(c.body), "ice makes the formerly useless cut effective")
	await Kit.close(self, m)


func test_an_ordinary_blunt_piece_bursts_water_in_flight() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var f := m.wizard(1).f
	# Plant the jet on the open lane. A stone fired through the wizard's
	# sleeve can strike cloth instead of ever crossing the water column.
	var spot := foot_of(f) - Vector3.RIGHT * 3.0
	var c := await cast_pair(m, BOOK.undertide, "bolt", spot)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid jet"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("rose")), "the caster made a water figure"):
			var here: Vector3 = c.body.global_position
			t.check(here.distance_to(foot_of(f)) > 1.4, "the water figure stands clear of the target")
			var p := m.court.solid.spawn({"mat": "stone_chunk", "school": "earth", "form": "bolt", "kind": "blunt",
				"pos": here + UP + Vector3.BACK * 1.3, "vel": Vector3.FORWARD * 12.0, "mass_kg": 1.15, "size_m": 0.18, "clash": false})
			if t.check(p != null, "a heavy moving stone"):
				t.check(p.in_flight() and p.mass_kg * p.vel.length() > Tuning.f("combo.drowned.burst_impulse"), "real stone above the rupture threshold")
				var burst := await until(HZ, func(): return marks.has("burst_open"))
				t.check(burst, "a real blunt contact pops the water, events %s, stone %s" % [marks.keys(), p.outcome])
				t.check(not marks.has("gasp"), "nothing remains to catch him")
	await Kit.close(self, m)
