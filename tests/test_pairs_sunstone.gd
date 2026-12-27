extends "res://tests/pair_robe_kit.gd"
const BATCH := ["sunstone"]
const Marks := preload("res://scripts/duel/pairs/flare_reveal.gd")


func test_every_form_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_in_a_moving_beast_room() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("sunstone")


func test_ordinary_enemy_drawings_reach_the_player() -> void:
	await from_the_other_seat(BATCH)


func test_ward_stops_the_summoning_bolt() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.sunstone)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "an actual paid drawing"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off") and not events.has("rose"), "Ward catches the shot before it raises anything")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_the_real_stone_and_its_reveal_move_then_go_dark() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.sunstone, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid lamp"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("revealed") and Marks.marked(f)), "real light marks a body"):
			var lamp: RigidBody3D = events.lit
			var origin := lamp.global_position
			t.check(lamp.is_in_group(&"ammo") and lamp.mass > 0.0 and events.has("impact"), "the geode is a throwable stone")
			pairs_of(m).touch("air", "gust", origin - Vector3.BACK * 0.23)
			t.check(await until(HZ, func(): return lamp.global_position.distance_to(origin) > 0.37), "a gust moves it")
			if t.check(not c.glows().is_empty(), "the glow remains"):
				t.check(c.glows()[0].at.distance_to(lamp.global_position) < 0.12, "the light follows the moving stone")
			pairs_of(m).touch("shadow", "shade", lamp.global_position)
			t.check(events.has("shade") and not Marks.marked(f) and c.glows().is_empty(), "darkness ends only this lamp")
	await Kit.close(self, m)


func test_an_air_contact_can_turn_the_thrown_stone_once() -> void:
	var m := await duel()
	await lane(m, 7.5)
	var c := await cast_pair(m, BOOK.sunstone, "bolt", m.wizard(1).f.torso.global_position)
	if t.check(is_instance_valid(c) and not c.thrown.is_empty(), "paid rock in motion"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("air", "gust", p.pos)
		var after := p.vel
		pairs_of(m).touch("air", "gust", p.pos)
		t.check(before.angle_to(after) > 0.41 and after.is_equal_approx(p.vel), "the second gust cannot steer it again")
	await Kit.close(self, m)


func test_a_blunt_crossing_breaks_the_quartz() -> void:
	var m := await lab_match(BOOK.sunstone)
	await lane(m, 6.7)
	var c := await cast_pair(m, BOOK.sunstone, "raise", foot_of(m.wizard(1).f) - Vector3.RIGHT * 2.0)
	if t.check(is_instance_valid(c), "a paid pillar"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("lit")), "quartz lit"):
			var at: Vector3 = events.lit.global_position + UP * 0.71
			var p := m.court.solid.spawn({"mat": "stone", "school": "earth", "form": "bolt", "kind": "blunt",
				"pos": at + Vector3.BACK * 1.4, "vel": Vector3.FORWARD * 13.2, "mass_kg": 1.4, "size_m": 0.18, "clash": false})
			t.check(p != null and await until(HZ, func(): return events.has("broken")), "a heavy object breaks it dark")
			t.check(not events.has("moved"), "breaking cannot also be a light kick")
	await Kit.close(self, m)
