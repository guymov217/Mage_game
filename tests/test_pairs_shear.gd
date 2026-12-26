extends "res://tests/pair_wave_kit.gd"
## Wind bears the teeth. No solid missile or detonation starts the fan.
const BATCH := ["shear"]
const Surface := preload("res://scripts/duel/pairs/shear_face.gd")


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func test_wind_then_a_finite_comb_on_the_exposed_robe() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var hits := []
	var cloth := {}
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "air+blades":
			hits.append(h)
			for op: String in (res.get("cloth", {}) as Dictionary).get("ops", []):
				cloth[op] = true)
	var c := await cast_pair(m, BOOK.shear, "bolt", f.torso.global_position)
	if t.check(c != null and c.thrown.is_empty() and c.wind.gusts.size() == 1, "the paid bolt is already a gust at the wand"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		var forward: Vector3 = c.ev.aim_dir
		if t.check(await until(HZ, func(): return told.has("pressure")), "pressure reaches his near side"):
			var art := []
			c.paint(art)
			t.check(art.size() > 65, "streamers and tumbling teeth travel with the moving front")
			await Kit.steps(self, 32)
			var gusts := 0
			var cuts := 0
			var spent := 0.0
			for h: HitEvent in hits:
				spent += h.momentum()
				if h.school == "air" and h.kind == "blunt":
					gusts += 1
				if h.school == "blades" and h.kind == "cut":
					cuts += 1
					t.check(float(h.get_meta(&"depth_k")) <= 0.24, "the edge is shallow")
				t.check(h.velocity.normalized().dot(forward) > 0.7, "all contacts arrive from the front")
				t.check(not h.can_sever and h.has_meta(&"bone_safe"), "no bone or sever stage")
			t.check(gusts == 1 and cuts > 0 and cuts <= int(told.get("presented", 0)), "one push, then only exposed teeth")
			t.check(told.has("slivers") and (told.has("brim") or told.has("threads") or cloth.has("cut") or cloth.has("slit")), "the actual fabric is cut")
			t.check(spent > 0.0 and spent <= budget + 0.01, "pressure and all the edges share one allowance")
	await Kit.close(self, m)


func test_earth_stops_the_front_and_ice_takes_only_the_teeth() -> void:
	for element: String in ["earth", "ice"]:
		var m := await plain()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.shear, "bolt", f.torso.global_position)
		if t.check(c != null and not c.wind.gusts.is_empty(), "a paid gust to counter"):
			var told: Dictionary = c.told
			var g: Dictionary = c.wind.gusts[0]
			var at: Vector3 = g.from + g.dir * 0.18
			pairs_of(m).touch(element, "blunt", at + UP * 4.0)
			t.check(not told.has("bare") and not told.has("stopped"), "a distant counter misses")
			pairs_of(m).touch(element, "blunt", at)
			await Kit.steps(self, HZ)
			if element == "earth":
				t.check(told.has("stopped") and not told.has("pressure"), "stone buries the whole gust")
			else:
				t.check(told.has("bare") and told.has("pressure"), "ice leaves only the pressure")
			t.check(not told.has("slivers") and not told.has("brim"), "neither counter lets blades through")
		await Kit.close(self, m)


func test_a_live_ward_holds_the_whole_comb() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.shear)
	if t.check(c != null, "the rival sends a gust"):
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("ward") and not told.has("pressure") and not told.has("slivers"), "a facing Ward stops both shares")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_turn_crouch_and_an_intact_plate_cell() -> void:
	var broad := Surface.shown(Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, 1.55)
	t.check(broad > Surface.shown(Vector3.RIGHT, Vector3.FORWARD, Vector3.RIGHT, 1.55), "turning presents fewer lines")
	t.check(broad > Surface.shown(Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, 0.86), "ducking presents fewer lines")
	var m := await plain()
	var f := m.wizard(1).f
	var p := f.torso
	var held := p.has_meta(&"armor")
	var saved: Array = p.get_meta(&"armor", [])
	var cell := Vector3(-p.half_ext.x, 0.0, 0.0)
	var plate := {"mat": "iron", "pts": [cell], "on": PackedByteArray([1])}
	p.set_meta(&"armor", [plate])
	var at := p.to_global(cell)
	t.check(Surface.plate(f, p, at, p.global_basis.x, 0.089), "an intact metal cell turns the edge")
	plate.on[0] = 0
	t.check(not Surface.plate(f, p, at, p.global_basis.x, 0.089), "a hole in the plate exposes the same point")
	if held:
		p.set_meta(&"armor", saved)
	else:
		p.remove_meta(&"armor")
	await Kit.close(self, m)


func test_the_raised_devil_catches_crossing_shots() -> void:
	var m := await lab_match(BOOK.shear)
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.shear, "raise", foot_of(f) - Vector3.RIGHT * 2.8)
	if t.check(c != null and c.hunt.is_finite(), "a paid blade devil"):
		var told: Dictionary = c.told
		await Kit.steps(self, roundi(HZ * 0.4))
		var eye: Vector3 = c.hunt + UP * 1.5
		var fast := SolidPieces.Piece.new()
		fast.pos = eye + Vector3.BACK * 3.2
		fast.mat = "wood"
		var cut: Dictionary = c.cross_piece(fast, Vector3.FORWARD * 6.4)
		t.check(not cut.is_empty() and cut.fraction > 0.0 and cut.fraction < 1.0, "a segment crosses even with both ends outside")
		fast.pos += UP * 4.0
		t.check(c.cross_piece(fast, Vector3.FORWARD * 6.4).is_empty(), "a high shot clears the funnel")
		var p := SpellPhysics.bolt({"cast": 991, "school": "water", "from": eye + Vector3.BACK * 3.1,
			"to": eye, "size": 1, "charge": 1.0, "caster": f, "draw": false, "speed": 12.0, "J": 19.0})
		t.check(p != null and await until(HZ, func(): return told.has("shredded")), "a real crossing shot meets the blades")
		t.check(p != null and not p.in_flight(), "the intercepted shot does not carry on")
	await Kit.close(self, m)


func test_the_bolt_reaches_a_moving_beast() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.shear)
	if t.check(c != null, "a paid gust in a creature's room"):
		var told: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return told.has("pressure")), "the wind catches the moving skin")
		t.check(await until(HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "the monster loses matter")
	await shut(d)
