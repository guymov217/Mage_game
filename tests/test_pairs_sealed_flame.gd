extends "res://tests/force_heat_kit.gd"
const BATCH := ["sealed_flame"]


func test_sealed_flame_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.sealed_flame), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+arcane")
	await forms_on_a_man(BATCH)


func test_sealed_flame_moving_beast() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("sealed_flame")


func test_sealed_flame_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("sealed_flame")


func test_sealed_flame_counter() -> void:
	await stop_dart("sealed_flame", "water", "deflected")


func test_sealed_flame_palm_contacts() -> void:
	await coat_contact("sealed_flame", "sealed")


func test_sealed_flame_bot() -> void:
	await casting_reason("fire+arcane")


func test_sealed_flame_freehand() -> void:
	await noisy_bolts(BATCH)


func _ignite(m: DuelMatch, form := "bolt") -> Node:
	await lane(m, 6.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.sealed_flame, form, f.torso.global_position)
	if not boil_paid(c, "sealed_flame", form):
		return null
	var marks: Dictionary = c.told
	if not t.check(await until(HZ, func(): return marks.has("sealed")) and is_instance_valid(c), "contact sealed after the body hit"):
		return null
	t.eq(c.flames.size(), 1, "one held spot")
	return c


func test_sealed_roll_wind_smother_and_water_are_distinct() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _ignite(m)
	if c != null:
		var q: Dictionary = c.flames[0]
		var part: VoxelPart = q.p
		var first := float(q.spot.t)
		var hp := part.hp
		var art := []
		c.paint(art)
		t.check(art.size() > 68 and Fire.is_burning(f) and not ClothLayer.burning(f), "white outline, actual fire, ordinary robe untouched")
		f.fall(1.2, true)
		pairs_of(m).touch("air", "burst", part.global_position)
		Matter.douse_part(part)
		await Kit.steps(self, HZ)
		t.check(c.flames.size() == 1 and q.spot.t >= first - 1.1 and q.spot.t <= first - 0.9, "neither rolling, wind nor dry smother shortens the contained clock")
		t.check(part.hp < hp and part.heat.size() > 0, "real thermal voxel tick")
		for limb: VoxelPart in f.parts:
			t.check(not limb.spots.any(func(s): return s.kind == "fire" or (limb != part and s.kind == "sealed_fire")), "no ordinary spot and no spread to another part")
		t.check(not ClothLayer.burning(f), "no spread to garment")
		pairs_of(m).touch("water", "bolt", part.to_global(q.lp))
		t.check(c.told.has("doused") and c.flames.is_empty() and not Fire.is_burning(f), "water releases the sealed heat")
	await Kit.close(self, m)


func test_sealed_space_returns_the_same_remaining_duration_to_ordinary_fire() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _ignite(m)
	if c != null:
		var q: Dictionary = c.flames[0]
		var p: VoxelPart = q.p
		await Kit.steps(self, HZ / 3)
		var old := float(q.spot.t)
		pairs_of(m).touch("space", "bolt", p.to_global(q.lp))
		t.check(c.told.has("unbound") and c.flames.is_empty() and q.spot.kind == "fire" and is_equal_approx(old, q.spot.t), "space opens the shell without granting fresh fire time")
		f.fall(0.85, true)
		await Kit.steps(self, HZ / 3)
		t.check(q.spot.t < old - 0.62, "a normal fire now rolls down faster")
	await Kit.close(self, m)


func test_sealed_live_water_contact_and_beam_budget() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _ignite(m, "beam")
	if c != null:
		var marks: Dictionary = c.told
		var q: Dictionary = c.flames[0]
		var until_s := float(q.end)
		await Kit.steps(self, HZ / 3)
		t.check(c.flames.size() == 1 and is_equal_approx(c.flames[0].end, until_s) and c._given[f.get_instance_id()] <= c.budget, "a live beam traces one spot without refreshing its life")
		m.court.caster.unpress(m.court.caster.wand_hand())
		Matter.current.wet_part(q.p, 1.0)
		t.check(await until(14, func(): return marks.has("doused")) and not Fire.is_burning(f), "physical wetness on the real part extinguishes it")
	await Kit.close(self, m)


func test_sealed_flame_only_replies_to_the_biting_creature() -> void:
	await boil_director_contact("sealed_flame")
