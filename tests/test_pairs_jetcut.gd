extends "res://tests/pair_wave_kit.gd"
## Water then Blades. Hit a real wall, hold pressure on a single notch,
## measure the cover lost and prove a player behind it is still protected.
const BATCH := ["jetcut"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func _cover(m: DuelMatch, at: Vector3, kind: String) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.27, 2.7, 2.8)
	var b := Breakable.make(m.court, "ac_low_wall", kind, at, 0.0, shape, UP * 1.35, [], {}, false)
	await Kit.steps(self, 3)
	return b


func test_stone_needs_sustained_focus_and_still_protects_the_player() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var b := await _cover(m, foot_of(f) - Vector3.RIGHT * 1.81, "stone")
	var before := b.hp
	var c := await cast_pair(m, BOOK.jetcut, "beam", f.torso.global_position)
	if t.check(c != null and c.spec.form == "beam", "a paid Jetcut beam"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		var seconds := Tuning.f("blades.beam_full_depth_s")
		if t.check(await until(HZ / 3, func(): return told.has("aimed")), "the jet touches stone"):
			await Kit.steps(self, int(seconds * HZ * 0.44))
			t.eq(b.hp, before, "brief pressure does not excavate stone")
			t.check(await until(HZ, func(): return told.has("scored")), "one held notch takes a real chip")
			var loss := budget * budget * Breakable.DAMAGE_K * Tuning.f("blades.water_jet_hard_damage")
			t.check(absf((before - b.hp) - loss) < 0.08, "the hard material reduction applies to damage")
			t.check(not told.has("paid_off") and not b.broken, "no pressure on the wizard through intact stone")
			if is_instance_valid(c) and not c.scars.is_empty():
				var out := []
				c.paint(out)
				t.check(out.size() >= 20, "a readable two-tone groove remains on the surface")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_interrupted_pressure_does_not_count_as_a_full_cut() -> void:
	var m := await plain()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var b := await _cover(m, foot_of(f) - Vector3.RIGHT * 1.74, "stone")
	var before := b.hp
	var c := await cast_pair(m, BOOK.jetcut, "beam", f.torso.global_position)
	if t.check(c != null, "a second paid beam"):
		var told: Dictionary = c.told
		if t.check(await until(HZ / 3, func(): return told.has("aimed")), "pressure starts"):
			var half := int(HZ * Tuning.f("blades.beam_full_depth_s") * 0.53)
			await Kit.steps(self, half)
			if t.check(is_instance_valid(c) and not c.saw.is_empty(), "a live stream to interrupt"):
				var hit: Vector3 = c.saw.from.lerp(c.saw.to, 0.59)
				pairs_of(m).touch("earth", "blunt", hit)
				t.check(told.has("jammed") and c.focus.is_empty(), "Earth breaks the stream and resets its progress")
				await Kit.steps(self, half + 4)
				t.eq(b.hp, before, "time under obstruction is never added to pressure")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_wet_wound_with_shove_and_no_bone_or_lane() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var bones_before := {}
	for limb: VoxelPart in f.parts:
		bones_before[limb] = Array(limb.dead_voxels()).filter(func(i): return limb.bone[i]).size()
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "water+blades":
			hits.append(h))
	var c := await cast_pair(m, BOOK.jetcut, "bolt", f.torso.global_position)
	if t.check(c != null, "a pressure dart"):
		var told: Dictionary = c.told
		if t.check(await until(HZ, func(): return told.has("wet")), "one real wet wound"):
			var p: VoxelPart = told.wet
			t.check(told.has("paid_off") and hits.size() == 1, "a shove from exactly one blade")
			if not hits.is_empty():
				var h: HitEvent = hits[0]
				t.check(h.wet > 0.0 and h.school == "water" and h.kind == "cut", "wet by the water that cuts")
				t.check(not h.can_sever and h.has_meta(&"bone_safe") and p.fracture == 0, "payload cannot open a bone stage (%s, sever=%s safe=%s fracture=%d)" % [p.part_name, h.can_sever, h.has_meta(&"bone_safe"), p.fracture])
				t.check(SpellHits.edge_of(h).length() < 0.21 and h.momentum() <= c.budget + 0.01, "a thin, budgeted cut")
			t.eq(Array(p.dead_voxels()).filter(func(i): return p.bone[i]).size(), bones_before[p], "the jet stops at the bone surface")
			t.check(p.has_meta(&"razor_wet_until"), "shared clotting delay on one part only")
			var middle := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
			t.check(not pairs_of(m).soaked(middle), "no wet fuse along the flight")
			pairs_of(m).touch("fire", "burn", p.global_position)
			t.check(not p.has_meta(&"razor_wet_until") and told.has("dry"), "drying releases the clotting delay")
	await Kit.close(self, m)


func test_ice_deflects_but_earth_stops_the_edge() -> void:
	for element: String in ["earth", "ice"]:
		var m := await plain()
		await lane(m, 7.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.jetcut, "bolt", f.torso.global_position)
		if t.check(c != null and c.thrown.size() == 1, "one water dart to counter"):
			var p: SolidPieces.Piece = c.thrown[0]
			var told: Dictionary = c.told
			var before := p.vel.normalized()
			pairs_of(m).touch(element, "blunt", p.pos + UP * 3.0)
			t.check(p.in_flight() and not told.has("bent"), "a distant counter misses")
			pairs_of(m).touch(element, "blunt", p.pos)
			if element == "ice":
				t.check(told.has("bent") and p.in_flight() and p.vel.normalized().dot(before) < 0.9, "the jet bends")
			else:
				t.check(told.has("stopped") and not p.in_flight(), "the jet stops at Earth")
			await Kit.steps(self, HZ)
			t.check(not told.has("wet") and not told.has("paid_off"), "no invisible cut after a successful counter")
		await Kit.close(self, m)


func test_wood_takes_a_cut_without_waiting_for_a_beam() -> void:
	var m := await plain()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var plank := await _cover(m, foot_of(f) - Vector3.RIGHT * 1.64, "wood")
	var before := plank.hp
	var broken := []
	plank.broke.connect(func(prop: Breakable): broken.append(prop.broken and prop.hp < before))
	var c := await cast_pair(m, BOOK.jetcut, "bolt", f.torso.global_position)
	if t.check(c != null, "a paid water knife"):
		var told: Dictionary = c.told
		t.check(await until(HZ, func(): return told.has("split")), "the dart bites into wood")
		await Kit.steps(self, 4)
		var damaged := plank.hp < before if is_instance_valid(plank) else broken == [true]
		t.check(damaged and not told.has("paid_off"), "real cover damage without a body blow")
	await Kit.close(self, m)
