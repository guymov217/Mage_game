extends "res://tests/pair_kit.gd"
## Nature and Fire in both orders, drawn, paid and fired in the School Lab: the fire has to travel through real matter.
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const NF := ["Y", "M"]
const FN := ["M", "Y"]


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			n += p.alive_count
	return n


func test_the_root_takes_the_ankles_and_the_fire_follows_it() -> void:
	var m := await lab_match(NF)
	var f := m.wizard(1).f
	var mana0: float = m.casters[0].pool.mana
	var vox := _voxels(f)
	var c := await cast_pair(m, NF, "bolt", f.torso.global_position)
	if not t.check(c != null, "a drawn Y then M Bolt is the pair's own cast"):
		await Kit.close(self, m)
		return
	t.check(c.ev.mana_before - c.ev.mana_after > 0.0 and mana0 > 0.0, "it is paid")
	t.check(await until(2 * HZ, func(): return c.told.has("gripped")), "the root reaches him along the floor")
	var held: float = c.age
	await Kit.steps(self, 2)
	var spot := f.torso.global_position
	t.check(f.slow_factor <= 0.01 and f.slow_timer > 0.0, "his feet are held")
	t.check(not c.told.has("fire_arrived"), "the grip comes before the flame")
	m.inputs[1].move_axis = Vector2(0, 1)
	t.check(await until(2 * HZ, func(): return c.told.has("fire_arrived")), "the fire arrives along the same wood")
	t.check((f.torso.global_position - spot).slide(UP).length() < 0.85, "he could not walk out of a living grip")
	t.check(float(c.told.fire_arrived) - held > 0.15, "a readable beat between root and fire: %.2f s" % (float(c.told.fire_arrived) - held))
	var thrown := 0.0
	for i in HZ / 2:
		thrown = maxf(thrown, Knockback.com_velocity(f).slide(UP).length())
		await Kit.steps(self, 1)
	t.check(thrown > 0.6 and c.told.has("paid_off"), "the burst throws him back: %.2f m/s" % thrown)
	t.eq(get_tree().get_nodes_in_group("pair_payoffs").size(), 1, "and climbs his robe")
	t.check(c.told.get("released", "") == "burnt", "the fire burns his bond away: %s" % [c.told.get("released")])
	# order of ignition follows the graph: nobody catches before the neighbour it was lit from
	var ok := true
	for i in c.roots.pos.size():
		var p: int = c.roots.parent[i]
		if p >= 0 and c.roots.lit_at[i] > 0.0 and c.roots.lit_at[p] > 0.0 and c.roots.lit_at[p] > c.roots.lit_at[i] + 0.001:
			ok = false
	t.check(ok, "every root is lit from its own parent, from the caster outward")
	t.check(ClothLayer.on_fire(f) or ClothLayer.burning(f), "his robe caught")
	await Kit.steps(self, HZ)
	t.check(_voxels(f) < vox, "the blow and the burn took voxels: %d" % (vox - _voxels(f)))
	t.check(c.roots.state.count(Growth.CHAR) > 10, "char lies where the fire has been")
	t.check(pairs_of(m).scar.marks.size() > 10, "and the stone is scorched: %d marks" % pairs_of(m).scar.marks.size())
	await Kit.close(self, m)


func test_water_breaks_the_road_and_a_blade_parts_it() -> void:
	for how in ["water", "blades"]:
		var m := await lab_match(NF)
		var f := m.wizard(1).f
		var c := await cast_pair(m, NF, "bolt", f.torso.global_position)
		if not t.check(c != null and await until(2 * HZ, func(): return c.told.has("gripped")), how + ": the grip holds first"):
			await Kit.close(self, m)
			return
		# A real body of the counter school, thrown by the foe at the middle of the line.
		var road: PackedInt32Array = c.roots.path_to(int(c.grips[0].get_meta("node")))
		var mid: Vector3 = c.roots.pos[road[int(road.size() * 0.2)]]
		SpellPhysics.bolt({"school": how, "from": f.torso.global_position + UP * 0.5 + (mid - f.torso.global_position).normalized() * 0.6, "to": mid, "caster": f, "cast": 77, "speed": 40.0})
		await until(HZ, func(): return c.told.has("wet") or c.told.has("cut"))
		t.check(c.told.has("wet" if how == "water" else "cut"), how + " reached the wood on the floor")
		await Kit.steps(self, 2 * HZ)
		t.check(not c.told.has("fire_arrived"), how + ": the flame never reached him")
		t.check(c.told.get("released", "") != "burnt", how + ": the bond only ran out of time")
		await Kit.close(self, m)


func test_a_seed_of_fire_burns_from_root_to_wood_to_wood() -> void:
	var m := await lab_match(FN)
	var f := m.wizard(1).f
	var mid := Vector3(-4.6, 0.0, 2.2)   # (open paving beside the fountain)
	var one := m.court.add_wood_screen(mid + Vector3(0, 0, 1.2), 0.0)
	var two := m.court.add_wood_screen(mid + Vector3(0, 0, 1.5), 0.0)
	await Kit.steps(self, 4)
	var c := await cast_pair(m, FN, "bolt", mid)
	if t.check(c != null, "a drawn M then Y Bolt is the pair's own cast"):
		t.check(await until(2 * HZ, func(): return c.told.has("opened")), "the burning seed lands")
		t.check(await until(4 * HZ, func(): return m.court.matter.prop_state(one).burning), "the fire ran along a root into the screen")
		t.check(await until(4 * HZ, func(): return m.court.matter.prop_state(two).burning), "and from that screen to the one it touches")
		var hp := one.hp
		await Kit.steps(self, 2 * HZ)
		t.check(one.broken or one.hp < hp or float(m.court.matter.prop_state(one)["char"]) > 0.0, "burning wood turns to char")
	await Kit.close(self, m)


func test_every_designed_form_is_drawn_and_lives() -> void:
	for order in [NF, FN]:
		var forms: Array = Pairs.forms_of(order)
		for form: String in forms:
			var m := await lab_match(order)
			var f := m.wizard(1).f
			var foot := f.torso.global_position
			foot.y = 0.0
			var c := await cast_pair(m, order, form, foot if form not in ["beam", "bolt"] else f.torso.global_position)
			if t.check(c != null and c.spec.form == form, "%s %s is a live pair cast" % [order, form]):
				await Kit.steps(self, roundi(0.6 * HZ))
				t.check(c.coat.size() > 0 or c.roots.pos.size() > 8, "%s %s: living matter stands there (%d)" % [order, form, c.roots.pos.size()])
				if form in ["bolt", "burst", "wall", "nova", "raise"]:
					t.check(await until(3 * HZ, func(): return c.roots.burning > 0 or c.roots.state.has(Growth.CHAR)), "%s %s: it burns" % [order, form])
			await Kit.close(self, m)


func test_a_blow_on_the_bark_coat_costs_the_striker() -> void:
	var m := await lab_match(NF)
	await lane(m)
	var c := await cast_pair(m, NF, "imbue", m.wizard(1).f.torso.global_position)
	if t.check(c != null and not c.coat.is_empty(), "the hook grows a coat of bark"):
		var f := m.wizard(0).f
		var foe := m.wizard(1).f
		SpellPhysics.bolt({"school": "earth", "from": f.torso.global_position + Vector3(2, 0, 0), "to": f.torso.global_position, "caster": foe, "cast": 55, "speed": 18.0})
		t.check(await until(HZ, func(): return c.told.has("shed")), "a blow cracks a plate off")
		t.eq(int(c.coat.get("left", 0)), int(c.cfg.coat_plates) - 1, "one plate a blow")
		var hit := [false]
		m.court.solid.contacted.connect(func(p, h): hit[0] = hit[0] or (p.cast == c.cast_id and h.body and h.fighter == foe))
		t.check(await until(2 * HZ, func(): return hit[0]), "and its burning splinters fly at whoever struck")
	await Kit.close(self, m)


func test_a_facing_ward_stops_the_root() -> void:
	var m := await lab_match(NF)
	await lane(m)
	var f := m.wizard(1).f
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	var other: int = 1 - m.inputs[1].wand_hand()
	m.inputs[1].press(other)
	await Kit.steps(self, 20)
	var hp: float = DuelWard.of(m.wizard(1)).hp
	var c := await cast_pair(m, NF, "bolt", f.torso.global_position)
	if t.check(c != null, "cast at a Ward"):
		await until(2 * HZ, func(): return c.told.has("ward"))
		t.check(c.told.has("ward") and not c.told.has("gripped"), "a facing Ward stops the root")
		t.check(DuelWard.of(m.wizard(1)).hp < hp, "and pays for it")
	await Kit.close(self, m)
