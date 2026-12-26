extends "res://tests/pair_wave_kit.gd"
const BATCH := ["hoarfrost"]
const Knot := preload("res://scripts/duel/pairs/hoar_knot.gd")
const ClothKit := preload("res://tests/cloth_kit.gd")


func test_all_eight_hoarfrost_forms() -> void:
	await forms_on_a_man(BATCH)


func test_hoarfrost_uses_moving_creature_contacts() -> void:
	await forms_on_a_beast(BATCH)


func test_hoarfrost_from_the_other_seat() -> void:
	await from_the_other_seat(BATCH)


func _draw_root(m: DuelMatch) -> Node:
	var c := await cast_pair(m, BOOK.hoarfrost, "bolt", m.wizard(1).f.torso.global_position)
	if not t.check(c != null, "a Y and a triangle draw Hoarfrost"):
		return null
	t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after and c.spec.subject == "nature" and c.spec.payload == "ice", "a paid root, in the right order")
	return c


func _bound(c: Node) -> bool:
	if c == null:
		return false
	var told: Dictionary = c.told
	return t.check(await until(2 * HZ, func(): return told.has("bound")) and is_instance_valid(c) and not c.knots.is_empty(), "the growing tip closes round real shins")


func _strike(f: Fighter, p: VoxelPart, J: float, form: String, id: int) -> HitEvent:
	var at := ClothKit.face(p, p.global_position - Vector3.RIGHT)
	var h := ClothKit.ev("blunt", "earth", at, Vector3.RIGHT * 12.0, J / 12.0)
	h.caster_id = 0
	h.normal = -Vector3.RIGHT
	h.spell_name = form
	h.set_meta(&"bone_safe", true)
	HitQueue.current.push(h, f, p, h.momentum(), at, id, Vector3.RIGHT)
	await Kit.steps(self, 4)
	return h


func _stone(m: DuelMatch, at: Vector3) -> void:
	# A swept projectile in the normal collision world. No calls to the
	# spell's break handler and no preselected collision target.
	var p := SpellPhysics.bolt({"cast": 964, "school": "earth", "from": at + UP * 1.61, "to": at, "size": 0,
		"charge": 1.0, "caster": m.wizard(1).f, "draw": false, "speed": 15.0, "J": 10.0})
	t.check(p != null, "a real stone in flight")
	await Kit.steps(self, HZ / 4)


func test_one_shared_hold_then_the_slow_and_no_frozen_shins_left() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var c := await _draw_root(m)
	if await _bound(c):
		var k: Knot = c.knots[0]
		var p: VoxelPart = k.primary
		var told: Dictionary = c.told
		t.check(k.legs.size() == 2 and k.legs.has(p) and p.frozen_until > VoxelPart.clock(), "one frozen support for both real legs")
		t.check(k.span > float(Tuning.value("lab.wildfire").hold_max_s) and f.slow_factor == 0.0, "a longer hold than an ordinary vine")
		t.check(not RuneTrap.claim_control(f, 0.1), "another control cannot stack")
		t.check(float(c._given.get(f.get_instance_id(), 0.0)) <= float(c.budget) + 0.001, "one drawing, one impact budget")
		await Kit.steps(self, 26)
		var art := []
		if is_instance_valid(c):
			c.paint(art)
		t.check(art.size() >= 100, "the wrapped feet and exposed knot are present")
		t.check(await until(2 * HZ, func(): return told.has("time")), "the knot lifted without a separate blow")
		t.check(f.slow_timer > 0.0 and f.slow_factor > 0.0 and f.slow_factor < 1.0, "a short walking slow, no second hold")
		t.check(not p.has_meta(Knot.MARK) and p.frozen_until <= VoxelPart.clock(), "the shin is no longer a fracture target")
		await Kit.steps(self, HZ)
		t.check(f.slow_timer <= 0.0 and f.alive, "the caster cannot keep him rooted")
	await Kit.close(self, m)


func test_breaking_the_exposed_knot_saves_both_legs() -> void:
	var m := await duel()
	await lane(m, 6.4)
	var f := m.wizard(1).f
	var c := await _draw_root(m)
	if await _bound(c):
		var k: Knot = c.knots[0]
		var told: Dictionary = c.told
		var legs := k.legs.duplicate()
		await _stone(m, k.bind_at)
		t.check(told.has("freed") and not told.has("snapped"), "a stone hit the wooden centre instead of a shin")
		t.check(legs.all(func(p): return not p.severed and not p.has_meta(Knot.MARK)), "both shins are safe")
		t.check(f.slow_timer <= 0.0, "a manual escape costs no lingering slow")
	await Kit.close(self, m)


func test_only_a_separate_medium_active_blow_can_snap_one_shin() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await _draw_root(m)
	if await _bound(c):
		var k: Knot = c.knots[0]
		var p: VoxelPart = k.primary
		var legs := k.legs.duplicate()
		var told: Dictionary = c.told
		await Kit.steps(self, 23)
		var medium := float(Tuning.value("lab.frostbite").medium_J)
		await _strike(f, p, 4.0, "bolt", 937)
		t.check(not p.severed and not told.has("snapped"), "light taps cannot shatter a frozen shin")
		var h := await _strike(f, p, medium, "bolt", 938)
		t.check(told.has("snapped") and p.severed and SpellHits.severed_once(h), "the follow-up spends that spell's one break")
		t.check(legs.filter(func(q): return q.severed).size() == 1, "never both legs")
	await Kit.close(self, m)


func test_fire_thaws_and_releases_but_does_not_refund_immunity() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await _draw_root(m)
	if await _bound(c):
		var k: Knot = c.knots[0]
		var p: VoxelPart = k.primary
		var at := k.bind_at
		var told: Dictionary = c.told
		var home := pairs_of(m)
		home.touch("fire", "burn", at)
		await Kit.steps(self, 5)
		t.check(told.has("melted") and f.slow_timer <= 0.0 and p.frozen_until <= VoxelPart.clock(), "fire melts the shackle without the slow")
		t.check(home.soaked(at) and not RuneTrap.claim_control(f, 0.1), "a wet patch remains, the control clock holds")
	await Kit.close(self, m)


func test_scorched_ground_denies_the_freeze_until_water_returns() -> void:
	for wet: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.9)
		var home := pairs_of(m)
		var f := m.wizard(1).f
		var spot := foot_of(f)
		home.scar.mark(spot, 1.83, "char")
		if wet:
			t.check(not home.water_floor.lay(spot, 1.83, 9.0).is_empty(), "ordinary floor water")
		var c := await _draw_root(m)
		if c != null:
			var told: Dictionary = c.told
			t.check(await until(2 * HZ, func(): return told.has("thorn")), "wood still breaks through the scorched soil")
			t.check(told.has("bound") == wet and told.has("dry") != wet, "only the moist root freezes")
		await Kit.close(self, m)


func test_a_broken_white_tree_rains_real_spikes_without_a_second_grab() -> void:
	var m := await lab_match(BOOK.hoarfrost)
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var spot := foot_of(f) - Vector3(1.55, 0.0, 0.8)
	var c := await cast_pair(m, BOOK.hoarfrost, "raise", spot)
	if t.check(c != null and c.ev.mana_before > c.ev.mana_after, "a paid tree"):
		var told: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return told.has("tree")), "the stem grew into solid cover"):
			var at: Vector3 = c.tree.body.global_position + UP * float(c.cfg.tree_m) * 0.5
			await _stone(m, at)
			t.check(told.has("spikes") and c.tree.is_empty() and not told.has("bound"), "a broken tree releases its branches without trapping again")
			t.check(float(c._given.get(f.get_instance_id(), 0.0)) <= float(c.budget) + 0.001 and f.alive, "the shower shares the original budget")
	await Kit.close(self, m)


func test_edge_burn_and_ward_are_three_real_openings() -> void:
	for school: String in ["fire", "blades", "ward"]:
		var m := await duel()
		await lane(m, 7.6)
		var ci := m.court.caster
		if school == "ward":
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 20)
		var c := await rival_casts(m, BOOK.hoarfrost)
		if t.check(c != null, "a paid rival root"):
			var told: Dictionary = c.told
			if school != "ward":
				await Kit.steps(self, 12)
				if t.check(is_instance_valid(c) and c.dest.is_finite() and c.line.size() > 2, "the vine is crossing the lane"):
					pairs_of(m).touch(school, "burn" if school == "fire" else "cut", c.line[-2])
			await Kit.steps(self, HZ)
			var expected := "ward" if school == "ward" else ("burnt" if school == "fire" else "cut")
			t.check(told.has(expected) and not told.has("bound") and not told.has("thorn"), "the counter stopped the travelling tip")
		if school == "ward":
			ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)
