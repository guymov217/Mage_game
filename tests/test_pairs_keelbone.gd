extends "res://tests/pair_robe_kit.gd"
const BATCH := ["keelbone"]


func test_every_form_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("keelbone")


func test_ordinary_enemy_drawings_reach_the_player() -> void:
	await from_the_other_seat(BATCH)


func test_ward_stops_the_summoning_bolt() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.keelbone)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "an actual paid drawing"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("rose"), "Ward catches the shot before it raises anything")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _anchor(yard: Courtyard, at: Vector3) -> SolidPieces.Piece:
	var p := yard.solid.spawn({"mat": "bone_chunk", "school": "necromancy", "cls": "bone", "form": "bolt",
		"size_m": 0.19, "mass_kg": 0.45, "pos": at + UP * 0.11, "vel": Vector3.ZERO, "clash": false})
	p.state = SolidPieces.REST
	p.ground = true
	return p


func test_bare_ground_holds_only_the_splash() -> void:
	var m := await duel()
	await lane(m, 6.8)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.keelbone, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c), "paid spear"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("bare")), "a spent spear is not a new supply of bone"):
			t.check(marks.has("paid_off") and not marks.has("rose") and not marks.has("gasp"), "splash only")
			t.check(pairs_of(m).soaked(marks.bare), "the splash is still a real conductor")
	await Kit.close(self, m)


func test_one_real_bone_one_downward_grab_and_a_short_trail() -> void:
	var m := await lab_match(BOOK.keelbone)
	await lane(m, 7.2)
	var f := m.wizard(1).f
	var at := foot_of(f) - Vector3.RIGHT * 4.12
	var piece := _anchor(m.court, at)
	var c := await cast_pair(m, BOOK.keelbone, "raise", at)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid raise"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("rose")), "a real raised skeleton"):
			t.check(events.has("gathered") and piece.state == SolidPieces.GONE and c.weight() > 1.0, "the actual material is spent")
			if t.check(await until(3 * HZ, func(): return events.has("dunk")), "the wet wrestler catches a grounded rival"):
				t.check(f.state == "down" and not RuneTrap.claim_control(f, 0.1), "one shared control claim")
				t.check(int(events.footprints) > 2 and c.prints.size() <= int(c.cfg.trail_n), "one bounded wet trail")
				t.check(c.attempts == 1 and f.down_timer <= float(c.cfg.dunk_s) + 0.01, "the fall stays short")
				t.check(pairs_of(m).soaked(c.prints.back().at), "other spells can read the last wet step")
				t.check(await until(3 * HZ, func(): return f.state != "down"), "the victim gets up")
				t.check(f.alive and not events.has("gasp"), "this order never covers a face")
	await Kit.close(self, m)


func test_ice_conduction_fire_and_life_read_the_moving_body() -> void:
	var m := await lab_match(BOOK.keelbone)
	await lane(m, 7.8)
	var f := m.wizard(1).f
	var at := foot_of(f) - Vector3.RIGHT * 4.54
	_anchor(m.court, at)
	var c := await cast_pair(m, BOOK.keelbone, "raise", at)
	if t.check(is_instance_valid(c), "a paid skeleton"):
		var events: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return int(events.get("footprints", 0)) >= 3), "it actually walks"):
			var here: Vector3 = c.body.global_position
			pairs_of(m).touch("lightning", "charge", c.prints.front().at)
			t.check(events.has("grounded") and c.paused_to > c.age, "the footprint conducts to the walker")
			pairs_of(m).touch("ice", "cold", here + UP)
			await Kit.steps(self, 30)
			t.check(events.has("frozen") and here.distance_to(c.body.global_position) < 0.02, "ice arrests it")
			pairs_of(m).touch("fire", "burn", here + UP)
			t.check(events.has("dry") and c.weight() == 1.0 and not c.wet_body, "a dry skeleton loses its dunk")
			pairs_of(m).touch("life", "heal", here + UP)
			t.check(events.has("dusted") and not is_instance_valid(c.body), "Life disperses real bones")
	await Kit.close(self, m)


func test_wet_ribs_quench_the_wearer_without_a_target() -> void:
	var m := await lab_match(BOOK.keelbone)
	await lane(m, 5.2)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK.keelbone, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if t.check(is_instance_valid(c) and c.coat > 0.0, "a coat of wet bone"):
		Fire.add_spot(f.torso, "fire", 2.0, f.torso.global_position)
		t.check(await until(HZ, func(): return c.told.has("doused") and not Fire.is_burning(f)), "the wet shell quells a fresh flame")
		t.check(c.struck.is_empty(), "no retaliation across the arena")
	await Kit.close(self, m)
