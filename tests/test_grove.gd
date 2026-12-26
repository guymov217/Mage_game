extends "res://tests/pair_wave_kit.gd"
## A real drawing, with the ordinary rival in the lane and creatures in
## their actual rooms. No tree is inserted into the stand by a test.
const BATCH := ["grove"]


func test_all_eight_grove_forms_on_a_wizard() -> void:
	await forms_on_a_man(BATCH)


func test_grove_forms_in_the_creature_room() -> void:
	await forms_on_a_beast(BATCH)


func test_grove_from_the_other_seat() -> void:
	await from_the_other_seat(BATCH)


func _cast(m: DuelMatch) -> Node:
	var c := await cast_pair(m, BOOK.grove, "bolt", m.wizard(1).f.torso.global_position)
	if not t.check(c != null, "a drawn Y and wave become Grove"):
		return null
	t.check(c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after and c.spec.subject == "nature" and c.spec.payload == "water", "paid in the right order")
	return c


func _grown(c: Node) -> bool:
	if c == null:
		return false
	var told: Dictionary = c.told
	if not t.check(await until(2 * HZ, func(): return told.has("wood")), "dripping timber grew at the end of the run"):
		return false
	await Kit.steps(self, HZ / 2)
	return t.check(is_instance_valid(c) and c.stand.trees.size() >= 3, "a cluster, not a single tree")


func _crosses(c: Node, tree: Dictionary) -> bool:
	var p: Vector3 = tree.at + UP
	var dir: Vector3 = (p - c.centre).slide(UP).normalized() * 0.58
	return c.sees(p - dir, p + dir) and c.sees(p + dir, p - dir)


func test_timber_blocks_both_ways_and_a_real_cut_opens_a_passage() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await _cast(m)
	if await _grown(c):
		var f := m.wizard(1).f
		t.check(c.told.has("thorn") and c.told.has("paid_off"), "a rising thorn on the shins")
		t.check(c._given.get(f.get_instance_id(), 0.0) <= c.budget, "one draw, one blow")
		t.check(RuneTrap.claim_control(f, 0.1), "the trees provide cover without grappling")
		var tree: Dictionary = c.stand.trees.front()
		var p: Vector3 = tree.at + UP
		var axis: Vector3 = (p - c.centre).slide(UP).normalized() * 0.58
		t.check(tree.body is Breakable and tree.body.kind == "wood" and Breakable.all.has(tree.body), "a real wood prop")
		t.check(not c.sees(p - axis, p + axis) and not c.sees(p + axis, p - axis), "neither seat can shoot through its trunk")
		var picture := []
		c.paint(picture)
		t.check(picture.size() > 210, "layered stems, boughs and hanging rain")
		var count: int = c.stand.trees.size()
		pairs_of(m).touch("blades", "cut", p, 8.0, p - axis)
		await Kit.steps(self, 4)
		t.check(c.told.has("felled") and c.stand.trees.size() == count - 1, "one blade opens one gap")
		t.check(_crosses(c, tree), "the same opening passes rays from either direction")
		var spells := m.court.get_node("DuelSpells") as DuelSpells
		t.check(spells._walls.get(0, []).count(c.stand.cover) == 1, "one stand occupies exactly one wall slot")
		# Ordinary wall replacement evicts the entire stand, not just a trunk.
		for i in Tuning.i("duel.max_walls"):
			var wall := SpellFx.new()
			m.court.add_child(wall)
			spells._track_wall(0, wall)
		var bodies: Array = c.stand.trees.map(func(s): return s.body)
		await Kit.steps(self, 4)
		for body: Variant in bodies:
			t.check(not is_instance_valid(body) or body.broken, "no invisible standing trunks after the wall cap")
	await Kit.close(self, m)


func test_wet_wood_steams_dry_wood_burns_and_a_new_shower_saves_it() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await _cast(m)
	if await _grown(c):
		var u := pairs_of(m)
		var tree: Dictionary = c.stand.trees.front()
		var p: Vector3 = tree.at + UP
		u.touch("fire", "burn", p)
		t.check(c.told.has("steamed") and not c.told.has("kindled") and tree.burn == 0.0, "the first fire can only steam")
		if is_instance_valid(Matter.current):
			t.check(not Matter.current.prop_state(tree.body).burning, "actual wet wood resists ignition")
		await Kit.steps(self, roundi((float(c.cfg.wet_s) + 0.34) * HZ))
		u.touch("fire", "burn", p)
		t.check(c.told.has("kindled") and tree.burn > 0.0, "the same dry trunk ignites")
		u.touch("water", "blunt", p)
		await Kit.steps(self, roundi(1.2 * HZ))
		t.check(is_instance_valid(tree.body) and tree.burn <= 0.0 and not _crosses(c, tree), "a second shower saves the wood and the cover")
	await Kit.close(self, m)


func test_ice_hardens_the_trunk_until_a_small_knock_breaks_it() -> void:
	var m := await duel()
	await lane(m, 6.5)
	var c := await _cast(m)
	if await _grown(c):
		var tree: Dictionary = c.stand.trees.front()
		var p: Vector3 = tree.at + UP
		var u := pairs_of(m)
		u.touch("earth", "blunt", p, 1.0)
		t.check(not _crosses(c, tree), "a tap on live wood does not fell it")
		u.touch("ice", "blunt", p)
		t.check(tree.frost > 0.0 and not c.ice_points().is_empty(), "rime can reflect light")
		u.touch("earth", "blunt", p, 1.0)
		await Kit.steps(self, 4)
		t.check(c.told.has("shattered") and _crosses(c, tree), "a frozen trunk snaps")
	await Kit.close(self, m)


func test_flame_or_edge_can_cut_the_travelling_root_before_it_buds() -> void:
	for school: String in ["fire", "blades"]:
		var m := await duel()
		await lane(m, 8.0)
		var c := await _cast(m)
		if c != null:
			var told: Dictionary = c.told
			await Kit.steps(self, 12)
			if t.check(is_instance_valid(c) and c.goal.is_finite() and c.road.size() > 2, "the root travels over real ground"):
				var p: Vector3 = c.road[-2]
				pairs_of(m).touch(school, "burn" if school == "fire" else "cut", p)
				await Kit.steps(self, HZ)
				t.check(told.has("scorched" if school == "fire" else "severed") and not told.has("thorn") and not told.has("wood"), "cut short by " + school)
		await Kit.close(self, m)


func test_a_tall_obstacle_stops_the_line_instead_of_growing_through_it() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var c := await _cast(m)
	if c != null:
		var told: Dictionary = c.told
		var box := BoxShape3D.new()
		box.size = Vector3(0.31, 2.6, 3.0)
		Breakable.make(m.court, "ac_low_wall", "stone", Vector3(0, 0, 2.6), 0.0, box, UP * 1.3, [], {}, false)
		await Kit.steps(self, HZ)
		t.check(told.has("blocked") and not told.has("thorn") and not told.has("wood"), "stone interrupts the advancing root")
	await Kit.close(self, m)


func test_ward_denies_both_the_thorn_and_the_ring() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var ward := DuelWard.of(m.wizard(1))
	ward.press(true)
	await Kit.steps(self, 4)
	var c := await _cast(m)
	if c != null:
		var told: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(told.has("deflected") and not told.has("paid_off") and not told.has("wood"), "a raised Ward turns away the whole Bolt")
	ward.press(false)
	await Kit.close(self, m)
