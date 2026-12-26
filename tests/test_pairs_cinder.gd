extends "res://tests/pair_wave_kit.gd"
## Cinder is born a single ball. No fan before a live collision.
const BATCH := ["cinder"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func _screen(m: DuelMatch, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.24, 2.9, 3.7)
	Breakable.make(m.court, "ac_low_wall", "stone", at, 0.0, shape, UP * 1.45, [], {}, false)
	await Kit.steps(self, 3)


func test_one_core_opens_a_forward_fan_then_stone_stops_it() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	await _screen(m, foot_of(f) + Vector3.RIGHT * 1.35)
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "fire+blades":
			blows.append([h, p.bleed, p.artery]))
	var c := await cast_pair(m, BOOK.cinder, "bolt", f.torso.global_position)
	if t.check(c != null and c.thrown.size() == 1 and c.chips.is_empty(), "one paid, intact core"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ, func(): return told.has("fan")), "the ball opens at contact"):
			t.check(c.chips.size() == int(c.cfg.fan_n), "one fan of independent teeth")
			for chip: Dictionary in c.chips:
				t.check(chip.dir.dot(c.ev.aim_dir) > 0.77, "the cone flies on behind him")
			var art := []
			c.paint(art)
			t.check(art.size() > 70, "distinct burning blades and smoke")
			t.check(await until(HZ, func(): return told.has("cover")), "the real screen behind him catches the shards")
			t.check(told.has("seared") and not blows.is_empty(), "the robe receives a seared cut")
			var spent := 0.0
			for row: Array in blows:
				var h: HitEvent = row[0]
				spent += h.momentum()
				t.check(h.has_meta(&"bone_safe") and not h.can_sever, "no bone stage or sever")
				t.check(h.kind == "cut" and h.heat > 0.0 and float(h.get_meta(&"depth_k")) <= 0.24, "only a shallow heated edge")
				t.check(float(row[1]) == 0.0 and float(row[2]) == 0.0, "the fresh cut is sealed")
			t.check(spent > 0.0 and spent <= budget + 0.01, "all the cuts share one allowance")
			if told.has("seared"):
				var p: VoxelPart = told.seared
				pairs_of(m).touch("water", "splash", p.global_position)
				t.check(told.has("doused"), "water on the cut douses the robe")
	await Kit.close(self, m)


func test_no_fan_on_the_far_side_of_stone_or_after_a_water_counter() -> void:
	for splash: bool in [false, true]:
		var m := await plain()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		if not splash:
			await _screen(m, foot_of(f) - Vector3.RIGHT * 1.49)
		var c := await cast_pair(m, BOOK.cinder, "bolt", f.torso.global_position)
		if t.check(c != null and not c.thrown.is_empty(), "there is a live core to stop"):
			var told: Dictionary = c.told
			if splash:
				var p: SolidPieces.Piece = c.thrown[0]
				var before := p.vel.normalized()
				pairs_of(m).touch("water", "splash", p.pos + UP * 4.0)
				t.check(not told.has("quenched"), "a miss has no effect")
				pairs_of(m).touch("water", "splash", p.pos)
				t.check(told.has("quenched") and p.vel.normalized().dot(before) < 0.9, "water actually turns the core")
			await Kit.steps(self, HZ)
			t.check(splash or told.has("cover"), "the near stone caught it")
			t.check(not told.has("paid_off") and not told.has("fan"), "no hit or fan through hard cover")
		await Kit.close(self, m)


func test_a_raised_ward_takes_the_whole_fireball() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.cinder)
	if t.check(c != null, "the rival's own Cinder"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("fan") and not told.has("paid_off"), "Ward stops the fan too")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
