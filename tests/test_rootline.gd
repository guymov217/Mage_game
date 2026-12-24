extends "res://tests/pair_kit.gd"
## Nature Tether, drawn with its lasso: anchored in the ground or in matter, pulls, is cut, and is a fuse for fire.
const Growth := preload("res://scripts/duel/pairs/growth.gd")


func _tether(m: DuelMatch, at: Vector3) -> Node:
	return await cast_pair(m, ["Y"], "tether", at)


func _tied(m: DuelMatch) -> Node:
	var c := await _tether(m, m.wizard(1).f.torso.global_position)
	if not t.check(c != null, "a drawn nature lasso is the living root"):
		return null
	t.check(await until(2 * HZ, func(): return c.told.has("tied")), "it bites him and a root takes hold by itself")
	return c


func test_the_root_stands_in_the_floor_and_hauls_him_down_to_it() -> void:
	var m := await lab_match(["Y"])
	await lane(m)
	var f := m.wizard(1).f
	var c := await _tied(m)
	if c != null:
		t.check(c.base.host == m.court.floor_body, "anchored in the ground, no second end")
		var foot: Vector3 = c.base.at()
		var gap := (f.torso.global_position - foot).slide(UP).length()
		await Kit.steps(self, HZ)
		var now := (f.torso.global_position - foot).slide(UP).length()
		t.check(now < gap - 0.15, "it draws him in: %.2f to %.2f m" % [gap, now])
		t.check(c.roots.pos[int(c.cfg.links) - 1].distance_to(c.held.at()) < 0.12, "the cord ends on the bitten part")
		t.check(await until(8 * HZ, func(): return c.told.has("ended")), "it lets go")
		t.check(RuneTrap.clock() >= float(RuneTrap._cc_until.get(f.get_instance_id(), 0.0)) - 2.1, "and leaves the common immunity only")
	await Kit.close(self, m)


func test_a_blade_parts_it_and_a_flame_runs_along_it() -> void:
	for how in ["blades", "fire"]:
		var m := await lab_match(["Y"])
		await lane(m)
		var f := m.wizard(1).f
		var c := await _tied(m)
		if c != null:
			await Kit.steps(self, 40)
			var n: int = c.cfg.links
			var mid: Vector3 = c.roots.pos[9]
			var side := (c.held.at() - c.base.at() as Vector3).cross(UP).normalized()
			side *= signf(side.z)
			SpellPhysics.bolt({"school": how, "from": mid + side * 1.2 + UP * 0.02, "to": mid, "caster": m.wizard(0).f, "cast": 91, "speed": 20.0})
			if how == "blades":
				t.check(await until(60, func(): return c.told.get("ended", "") == "cut"), "a blade across it cuts it")
			else:
				t.check(await until(60, func(): return c.told.has("alight")), "a flame crossing it lights it")
				t.check(c.roots.state[n - 1] == Growth.GREEN, "his end is still green")
				t.check(await until(2 * HZ, func(): return c.told.has("fire_arrived")), "the fire climbs the cord to him")
				t.check(ClothLayer.on_fire(f) or ClothLayer.burning(f), "and takes his robe")
				t.check(await until(2 * HZ, func(): return c.told.get("ended", "") == "burnt"), "burnt through, it parts")
		await Kit.close(self, m)


func test_the_other_end_can_be_planted_in_matter() -> void:
	var m := await lab_match(["Y"])
	await lane(m)
	var f := m.wizard(1).f
	var screen := m.court.add_wood_screen(f.torso.global_position * Vector3(1, 0, 1) + Vector3(-0.3, 0, -1.7), 0.0)
	await Kit.steps(self, 4)
	var c := await _tied(m)
	if c != null:
		aim_at(m, screen.global_position + UP * 1.2)
		await tap(m.court, m.court.caster.wand_hand())
		t.check(await until(30, func(): return c.told.has("planted")), "a tap plants the other end")
		t.check(c.base.host == screen, "in the wood he stands beside")
		var z := f.torso.global_position.z
		await Kit.steps(self, HZ)
		t.check(f.torso.global_position.z < z - 0.15, "and it hauls him toward the wood: %.2f" % (f.torso.global_position.z - z))
	await Kit.close(self, m)


func test_a_burning_wildfire_climbs_the_cord() -> void:
	var m := await lab_match(["Y"])
	await lane(m)
	var c := await _tied(m)
	if c != null:
		# The same caster's own Wildfire, drawn while the cord still holds.
		var desk: Node = m.court.get_node("SchoolPicker")
		desk._choices = ["M", "Y"]
		desk._apply()
		var w := await cast_pair(m, ["M", "Y"], "bolt", c.base.at(), 0.23, 0)
		t.check(w != null, "Wildfire is drawn while the cord is alive")
		if not c.told.has("ended"):
			t.check(await until(2 * HZ, func(): return c.told.has("alight")), "its fire climbs the root it touches")
	await Kit.close(self, m)
