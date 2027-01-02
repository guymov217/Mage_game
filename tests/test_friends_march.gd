extends Node
## Woken furniture in a friends' room: the court's own table gets up, hops after the nearest foe of whoever woke it, leans,
## and leaps along a line it keeps. The drawn bolt of any seat.
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
var t


func _table(m: DuelMatch, style := "") -> Breakable:
	for b: Node in m.court.get_tree().get_nodes_in_group(&"party_furniture"):
		if m.court.is_ancestor_of(b) and not (b as Breakable).broken and (style == "" or b.get(&"style") == style):
			return b as Breakable
	return null


## The caster beside the piece, the prey a few steps before it, everybody else far off.
func _put(m: DuelMatch, b: Breakable, caster: int, prey: int, gap := 3.4) -> Vector3:
	var front := b.global_basis.z.slide(Vector3.UP).normalized()
	for w: Wizard in m.court.wizards:      # (everybody else at the other end: nobody stands in the shot)
		Room.put(m, w.slot, -b.global_position.slide(Vector3.UP) * 0.6 + front.cross(Vector3.UP) * (w.slot * 1.6 - 2.4))
	Room.put(m, prey, b.global_position + front * gap)
	Room.put(m, caster, b.global_position + front * 3.0 + front.cross(Vector3.UP) * 3.2)
	await Kit.steps(self, 50)
	return front


func _wake(m: DuelMatch, seat: int, b: Breakable) -> bool:
	var ev := await Room.cast(self, m, seat, ["animation"], "bolt", b.global_position + Vector3.UP * 0.87)     # (its top: between the legs a bolt goes through)
	if not t.check(ev != null and ev.spec.subject == "animation", "seat %d draws it" % seat):
		return false
	for i in 120:
		await Kit.steps(self, 1)
		var home := Room.home(m)
		if home.march != null and home.march.marching(b):
			return true
	return false


func test_it_walks_leans_leaps_and_fells_him() -> void:
	var m := await Room.room(self, {"players":4})
	var b := _table(m)
	if t.check(b != null, "the lake has furniture"):
		await _put(m, b, 3, 1)
		var start := b.global_position
		if t.check(await _wake(m, 3, b), "it wakes"):
			var march: Node = Room.home(m).march
			var ends := []
			march.ended.connect(func(_b, how): ends.append(how))
			var row: Dictionary = march.rows[0]
			var phases := []
			var woke := m.clock
			var leant := -1.0
			var line := Vector3.ZERO
			var f := m.wizard(1).f
			var voxels := _voxels(f)
			t.check(row.foe == f, "after the nearest foe of its waker (%d)" % row.foe.slot)
			var leapt := -1.0
			var kept := true
			for i in 1200:
				if phases.is_empty() or phases[-1] != row.phase:
					phases.append(row.phase)
					if row.phase == "lean":
						line = row.way
						leant = m.clock if leant < 0.0 else leant
					if row.phase == "leap":
						kept = kept and (row.way as Vector3).is_equal_approx(line)
						leapt = m.clock if leapt < 0.0 else leapt
				await Kit.steps(self, 1)
				if not ends.is_empty():
					break
			print("MARCH phases=%s wake to lean %.2f s, lean to leap %.2f s, walked %.2f m, ends=%s" % [phases, leant - woke, leapt - leant, start.distance_to(row.foot), ends])
			t.check(leant - woke > 0.9 and leapt - leant > 0.35, "he is warned twice")
			t.check(kept and (row.way as Vector3).is_equal_approx(line), "the line of the leap does not follow him")
			t.eq(ends, ["hit"], "it meets him")
			await Kit.steps(self, 6)
			t.check(f.state == "down" and _wreck(b) and f.alive, "he is down and it is a wreck")
			await Kit.steps(self, 20)
			t.check(_voxels(f) < voxels, "it cost him voxels (%d of %d)" % [voxels - _voxels(f), voxels])
	await Kit.close(self, m)


## Broken, or already swept away.
func _wreck(b: Variant) -> bool:
	return not is_instance_valid(b) or b.broken


func _voxels(f: Fighter) -> int:
	var n := 0
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			n += p.alive_count
	return n


func test_a_step_aside_a_ward_and_a_shot_answer_it() -> void:
	for answer in ["step", "ward", "shot"]:
		var m := await Room.room(self, {"seed":12})
		var b := _table(m)
		var front := await _put(m, b, 0, 2)
		if t.check(await _wake(m, 0, b), "%s: it wakes" % answer):
			var march: Node = Room.home(m).march
			var ends := []
			march.ended.connect(func(_b, how): ends.append(how))
			var row: Dictionary = march.rows[0]
			var f := m.wizard(2).f
			var done := false
			for i in 1000:
				if not done and row.phase == "lean":
					done = true
					match answer:
						"step": Room.put(m, 2, f.torso.global_position.slide(Vector3.UP) + front.cross(Vector3.UP) * 2.0)
						"ward":
							var way: Vector3 = -(row.way as Vector3)
							m.cams[2].yaw = atan2(way.x, way.z)
							DuelWard.of(m.wizard(2)).press(true)
						"shot": m.court.solid.spawn({"pos":b.global_position + Vector3.UP * 0.89 + front * 1.4, "vel":-front * 26.0, "form":"bolt", "school":"earth", "cast":4242, "mass_kg":1.1, "caster":f, "draw_fly":false})
				await Kit.steps(self, 1)
				if not ends.is_empty() or (answer == "step" and row.phase in ["rest", "hop"] and done):
					break
			print("MARCH answer=%s ends=%s state=%s" % [answer, ends, f.state])
			match answer:
				"step": t.check(ends.is_empty() and f.state == "stand" and not _wreck(b), "a step aside: it lands beside him")
				"ward": t.check(ends == ["ward"] and f.state == "stand" and _wreck(b), "a Ward: it breaks on it and he stands")
				"shot": t.check(ends == ["broken"] and f.state == "stand", "one good stone breaks it")
		await Kit.close(self, m)


func test_one_owner_and_back_to_sleep() -> void:
	var m := await Room.room(self)
	var b := _table(m)
	await _put(m, b, 0, 2)
	var home := Room.home(m)
	t.check(home.wake(b, 0, b.global_position, false), "seat 0 wakes it")
	t.check(not home.march.wake(b, 1, b.global_position, false) or not home.march.rows.any(func(r): return r.b == b and r.slot == 1), "seat 1 cannot take it while it walks")
	for r in home.march.rows.duplicate():
		if r.b != b:
			home.march._sleep(r)
	var row: Dictionary = home.march.rows[0]
	row.end = m.clock + 1.0
	for w: Wizard in m.court.wizards:
		Room.put(m, w.slot, m.court.spawns[(w.slot + 2) % 4].position)
	await Kit.steps(self, 260)
	t.check(home.march.rows.is_empty() and not b.broken and absf(b.global_basis.y.y - 1.0) < 0.001, "it sleeps upright where it stands")
	t.check(PhysicsServer3D.body_get_mode(b.get_rid()) == PhysicsServer3D.BODY_MODE_STATIC, "and is masonry again")
	# The floor it came from is no longer under it.
	preload("res://scripts/ordan/maps/party_furnish.gd")._undermined(null, b.get_instance_id())
	t.check(not b.broken, "a tile broken where it used to stand is nothing to it")
	await Kit.close(self, m)


func test_never_at_a_partner() -> void:
	var m := await Room.room(self, {"teams":true, "party":false})
	var b := _table(m)
	if b == null:
		print("MARCH pairs' courts have no furniture")
	else:
		await _put(m, b, 0, 1)
		var home := Room.home(m)
		t.check(home.wake(b, 0, b.global_position, false) and home.march.rows[0].foe.slot >= 2, "past the partner beside it, to a foe")
	await Kit.close(self, m)
