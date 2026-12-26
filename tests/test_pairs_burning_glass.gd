extends "res://tests/pair_wave_kit.gd"
## Burning Glass travels as a ray. Its fire travels on the struck surface.
const BATCH := ["burning_glass"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func test_pinpoint_opens_real_cloth_before_any_flame() -> void:
	var m := await lab_match(BOOK.burning_glass)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var strikes := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == who and h.get_meta(&"pair", "") == "light+fire":
			strikes.append(h))
	var c := await cast_pair(m, BOOK.burning_glass, "bolt", f.torso.global_position)
	if t.check(c != null and c.thrown.is_empty() and c.seeds.size() == 1, "a single paid ray has already arrived"):
		var told: Dictionary = c.told
		var e: Dictionary = c.seeds[0]
		var budget: float = c.budget
		var art := []
		c.paint(art)
		t.check(art.size() > 55 and not c.rays.is_empty(), "the needle is visible on release")
		await Kit.steps(self, HZ / 3)
		var first := int(told.get("hole", 0))
		t.check(first > 0 and e.cloth != null and e.cloth.opened(e.cell), "actual cloth cells are gone at the focus")
		var before: Vector3 = e.at
		f.teleport(foot_of(f) + Vector3.BACK * 1.31, true)
		await Kit.steps(self, HZ / 2)
		t.check(before.distance_to(e.at) > 0.87 and e.at.distance_to(e.node.to_global(e.local)) < 0.18, "the smoulder follows the robe")
		t.check(int(told.get("hole", 0)) > first, "the ring has eaten outwards")
		t.check(not told.has("caught") and not ClothLayer.on_fire(f), "only smoke during the first second")
		t.check(strikes.size() == 1 and strikes[0].momentum() < 0.20 * budget, "only a small entry pit on release")
		if t.check(await until(HZ, func(): return told.has("burned")), "the skin under the opening is reached"):
			await Kit.steps(self, 4)
			t.check(float(told.caught) >= 1.0 and told.has("rim"), "the first intact rim outside the hole catches")
			t.check(ClothLayer.on_fire(f), "a real cloth front or flesh fire survives the flash")
			var spent := 0.0
			for h: HitEvent in strikes:
				spent += h.momentum()
				t.check(not h.can_sever and h.kind == "burn", "no cut or sever stage")
			t.check(strikes.size() >= 2 and spent <= budget + 0.01 and f.alive, "the whole cast spends one allowance")
	await Kit.close(self, m)


func test_a_wet_robe_and_a_water_counter_are_different() -> void:
	for soaked: bool in [true, false]:
		var m := await lab_match(BOOK.burning_glass)
		await lane(m, 6.0)
		var f := m.wizard(1).f
		if soaked:
			for p: VoxelPart in f.parts:
				Matter.current.wet_part(p, 0.94)
		var c := await cast_pair(m, BOOK.burning_glass, "bolt", f.torso.global_position)
		if t.check(c != null and c.told.has("pit"), "a paid ray actually hit"):
			var told: Dictionary = c.told
			if soaked:
				t.check(told.has("damp") and c.seeds.is_empty(), "a wet sleeve does not seed")
			elif t.check(not c.seeds.is_empty(), "a dry sleeve does"):
				await Kit.steps(self, HZ / 3)
				var at: Vector3 = c.seeds[0].at
				pairs_of(m).touch("water", "splash", at + UP * 3.0)
				t.check(not c.seeds.is_empty(), "a distant splash misses the smoulder")
				pairs_of(m).touch("water", "splash", at)
				t.check(told.has("quenched") and c.seeds.is_empty(), "water on the same spot stops the ring")
			await Kit.steps(self, HZ + 12)
			t.check(not told.has("burned") and not ClothLayer.on_fire(f), "no late catch after a successful counter")
		await Kit.close(self, m)


func _screen(m: DuelMatch, foot: Vector3, material: String) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 2.5, 0.29)
	var mirror := material == "mirror"
	var b := Breakable.make(m.court, "hub_mirror" if mirror else "ac_low_wall", "wood" if mirror else material,
		foot, PI * 0.5, shape, UP * 1.25, [], {}, false)
	await Kit.steps(self, 3)
	return b


func test_clear_window_ice_stone_mirror_and_wood() -> void:
	for material: String in ["glass", "ice", "stone", "mirror", "wood"]:
		var m := await lab_match(BOOK.burning_glass)
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var b := await _screen(m, foot_of(f) - Vector3.RIGHT * 1.97, material)
		var c := await cast_pair(m, BOOK.burning_glass, "bolt", f.torso.global_position)
		if t.check(c != null, "the ray is paid in front of " + material):
			var told: Dictionary = c.told
			match material:
				"glass":
					t.check(told.has("through") and told.has("pit") and not b.broken, "the robe beyond an intact window is reached")
				"ice":
					t.check(told.has("split") and c.rays.size() == 4, "one incoming ray, three outgoing shares")
				"stone":
					t.check(told.has("cover") and not told.has("pit"), "no focus behind opaque cover")
				"mirror":
					t.check(told.has("reflected") and not told.has("pit") and not told.has("wood"), "the central leaf reflects the light")
				"wood":
					t.check(told.has("wood") and not Matter.current.prop_state(b).burning, "the door starts dry and flameless")
					t.check(await until(2 * HZ, func(): return told.has("kindled")), "after the warning window the wood catches")
					t.check(Matter.current.prop_state(b).burning and not told.has("pit"), "real prop fire and no target behind it")
		await Kit.close(self, m)


func test_shadow_bends_the_held_light_at_the_intersection() -> void:
	var m := await lab_match(BOOK.burning_glass)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.burning_glass, "beam", f.torso.global_position)
	if t.check(c != null and not c.rays.is_empty(), "a live held ray"):
		var told: Dictionary = c.told
		var r: Dictionary = c.rays[0]
		var mid := (r.a as Vector3).lerp(r.b, 0.5)
		pairs_of(m).touch("shadow", "burn", mid)
		t.check(await until(HZ / 2, func(): return told.has("deflected")), "a shadow in the ray turns subsequent samples")
		if told.has("deflected"):
			t.check(mid.distance_to(told.deflected) < 0.97, "light turns where the shadow actually stood")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_ward_before_and_after_the_focus() -> void:
	for early: bool in [true, false]:
		var m := await plain({"book": wide()})
		await lane(m, 6.0)
		var ci := m.court.caster
		if early:
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 20)
		var c := await rival_casts(m, BOOK.burning_glass)
		if t.check(c != null, "the rival's paid needle"):
			var told: Dictionary = c.told
			if early:
				t.check(told.has("ward") and not told.has("pinpoints"), "a raised Ward catches the original needle")
			else:
				ci.press(1 - ci.wand_hand())
				t.check(await until(HZ, func(): return told.has("slapped")), "pause and raise the free hand to smother the cinder")
				t.check(told.has("pinpoints") and not told.has("caught"), "extinguished before flame")
		ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func test_a_ray_on_a_moving_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.burning_glass)
	if t.check(c != null, "a paid light needle in a creature room"):
		var told: Dictionary = c.told
		var spell_id: int = c.trial_id
		t.check(told.has("pit"), "the pinpoint reaches the living skin")
		if t.check(await until(12, func(): return is_instance_valid(a) and a.last_spell_id == spell_id),
				"the story room has applied the actual entry blow"):
			t.check(a.visual.cell_count() < cells, "the entry pit removes matter")
			t.check(not told.has("caught") and not _hot(a), "the entry pit cannot auto-ignite a creature")
			await Kit.steps(self, HZ / 2)
			t.check(is_instance_valid(a) and a.alive and not told.has("caught") and not _hot(a),
				"the moving creature still has the same warning window as a wizard")
			if t.check(await until(HZ, func(): return is_instance_valid(a) and _hot(a)),
					"the smouldering rim survives its own pit and delivers real heat"):
				t.check(told.has("burned") and float(told.get("caught", 0.0)) >= 1.0, "only the delayed contact set it alight")
	await shut(d)


func _hot(a: Creature) -> bool:
	if Fire.is_burning(a):
		return true
	for p: VoxelPart in a.parts:
		if is_instance_valid(p) and float(Matter.current.read(p).heat) > 0.0:
			return true
	return false
