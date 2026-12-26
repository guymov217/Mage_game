extends "res://tests/pair_robe_kit.gd"
const BATCH := ["fire_shock"]


func test_fire_shock_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.fire_shock), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Fire before Lightning")
	await forms_on_a_man(BATCH)


func test_fire_shock_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("fire_shock")


func test_fire_shock_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "fire" and c.spec.payload == "lightning" and c.spec.form == form, "paid " + form)


func test_fire_shock_dries_the_body_and_spends_one_jump() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.fire_shock, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var given: Dictionary = c._given
		var cap: float = c.budget
		Matter.current.wet_part(f.torso, 1.0)
		var pools := []
		for x in [1.35, 2.6]:
			var pool: Dictionary = pairs_of(m).water_floor.lay(foot_of(f) + Vector3.LEFT * x, 0.36, 4.0)
			if not pool.is_empty():
				pools.append(pool)
		t.check(pools.size() == 2, "both conductors on the open casting lane")
		t.check(await until(HZ, func(): return marks.has("entry")), "a moving fireball reaches the wet foe")
		t.check(marks.has("dried") and float(Matter.current.read(f.torso).wet) < 0.05, "the incoming heat actually dried him")
		t.check(marks.get("link") == "pool" and marks.get("links") == 1, "one jump even with another conductor in reach")
		if pools.size() == 2:
			t.check(pools[0].charge > 0.0 and pools[1].charge == 0.0, "only the nearer pool took the discharge")
		t.check(float(given.get(f.get_instance_id(), INF)) <= cap, "one bounded hit")
	await Kit.close(self, m)


func test_fire_shock_flame_wins_until_doused() -> void:
	for douse in [false, true]:
		var m := await duel()
		await lane(m, 5.2)
		var f := m.wizard(1).f
		var spot := foot_of(f) + Vector3(-0.8, 0, 1.85)
		var c := await cast_pair(m, BOOK.fire_shock, "bolt", spot)
		if _paid(c):
			var marks: Dictionary = c.told
			Fire.add_spot(f.torso, "fire", 2.0)
			pairs_of(m).water_floor.lay(spot + Vector3(0, 0, 0.83), 0.31, 4.0)
			if douse:
				Matter.douse_part(f.torso)
			t.check(await until(HZ, func(): return marks.has("link")), "there was a real arc")
			t.eq(marks.get("link"), "pool" if douse else "flame", "flame before a closer puddle, unless extinguished")
			t.eq(marks.has("limp"), not douse, "only the reached body goes limp")
		await Kit.close(self, m)


func test_fire_shock_wall_is_doused_in_sections() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.fire_shock, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.0)
	if _paid(c, "wall") and t.check(c.lamps.size() > 4, "separate tongues"):
		var n: int = c.lamps.size()
		var at: Vector3 = c.lamps[n / 2]
		pairs_of(m).touch("water", "blunt", at)
		var art := []
		c.paint(art)
		t.check(c.told.has("doused") and not c.lamps.has(at) and c.lamps.size() < n and art.size() > 30, "a wet gap through a surviving fire wall")
	await Kit.close(self, m)


func test_fire_shock_ward_prevents_ignition() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.fire_shock)
	if _paid(c):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(await until(HZ, func(): return p.ward_hit), "the projectile met the front of the Ward")
		t.check(not marks.has("entry") and not marks.has("link"), "neither phase leaked")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
