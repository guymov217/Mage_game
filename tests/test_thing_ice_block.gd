extends "res://tests/duel_a_kit.gd"
## The hanging block of ice on the lake (scripts/ordan/maps/things/ice_block.gd) in its own room: somebody thrown into it leaves a
## star, the tongs slip, it falls, the cracks run, the lake rears up slab after slab, the last piece stops before who threw him.
## The answers: ice on the tongs, off the white lines, fire. The same on a guest; new in every round; nowhere in ranked.
## Many throws and many people on its slabs: test_thing_ice_block_many.gd.
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Ices := preload("res://tests/ice_block_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Ice := preload("res://scripts/ordan/maps/things/ice_block.gd")


func test_only_the_social_lake_has_it() -> void:
	t.check(ResourceLoader.exists(Things.DIR + "ice_block.gd") and Things.SPOTS.lake[0] == "ice_block", "it is this map's thing")
	for o: Dictionary in [{"party": false, "ranked": true, "players": 2}, {"party": false, "players": 2}, {"party": true, "teams": true, "players": 4}, {"party": true, "cup": true, "players": 2}]:
		var m := Kit.start(self, {"mode": "net", "arena": "lake", "dedicated": true, "local_slot": 1}.merged(o, true))
		t.check(m.court.things == null, "none with %s" % [o])
		await Kit.close(self, m)
	Bells.gag("ice_block", false)
	var m := Ices.room(self)
	t.check(m.court.things == null, "its switch takes it away")
	Bells.gag("ice_block", true)
	await Kit.close(self, m)


## For every number of seats: each as far from it, each with a free lane to look down, nothing that rises into what stands there.
func test_the_lake_has_room_for_it() -> void:
	for seats in range(2, 9):
		var m := Ices.room(self, {"players": seats})
		t.eq(m.court.spawns.size(), seats, "as many seats as asked for")
		var b := Ices.of(m)
		var far := {}
		var lanes := []
		for s: Marker3D in m.court.spawns:
			var d: Vector3 = (s.position - b.position).slide(Vector3.UP)
			far[snappedf(d.length(), 0.01)] = true
			var least := INF
			for c: float in b.lanes:
				least = minf(least, absf(angle_difference(atan2(d.x, d.z), c)))
			lanes.append(rad_to_deg(least))
		t.check(far.size() == 1 or seats in [4, 6, 8], "%d seats, each as far from it: %s" % [seats, far.keys()])      # (there it stands off the middle: nobody is hidden by it)
		t.check(lanes.max() < 9.0, "%d seats: each looks down a free lane, %.1f degrees off it at most" % [seats, lanes.max()])
		var theirs := 0
		for s: Marker3D in m.court.spawns:
			var d: Vector3 = s.position - b.position
			theirs += int(b.feet.any(func(a: float) -> bool: return absf(angle_difference(atan2(d.x, d.z), a)) < 0.3))
		t.check(theirs <= (0 if seats < 4 else (1 if seats == 4 else 3)), "%d seats: %d of them look past a leg" % [seats, theirs])
		t.check(b.slabs.size() >= 12, "%d seats: %d slabs in %d cracks" % [seats, b.slabs.size(), b.cracks.size()])
		var q := PhysicsShapeQueryParameters3D.new()
		q.collision_mask = VoxelPart.LAYER_WORLD
		var own: Array[RID] = [m.court.floor_body.get_rid()]
		for s: Breakable in b.shells:
			own.append(s.get_rid())
		q.exclude = own
		var met := []
		var high := 0.0
		for i in b.slabs.size():
			var s: Dictionary = b.slabs[i]
			high = maxf(high, float(s.wide) * sin(float(s.tilt)))
			q.shape = Ice.box(Vector3(s.wide, 1.0, s.long))
			q.transform = b.global_transform * ((s.at as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(s.wide * 0.5, 0.65, 0)))
			met.append_array(m.court.get_world_3d().direct_space_state.intersect_shape(q, 4).filter(func(h): return h.collider.get_meta(&"lake_ice_cell", null) == null).map(func(h): return [i, h.collider.name]))
		t.check(met.is_empty(), "%d seats: no slab rises into anything %s" % [seats, met])
		t.check(high <= 1.2, "none higher than a low wall: %.2f m" % high)
		# (No two of them cover the same ice.)
		var both := 0
		for i in b.slabs.size():
			for j in i:
				both += int(not Geometry2D.intersect_polygons(Ice._plate(b.slabs[i].at, b.slabs[i].wide, b.slabs[i].long), Ice._plate(b.slabs[j].at, b.slabs[j].wide, b.slabs[j].long)).is_empty())
		t.eq(both, 0, "%d seats: no slab lies over another" % seats)
		await Kit.close(self, m)


func test_he_leaves_a_star_and_the_lake_rears_up() -> void:
	var m := Ices.room(self)
	var b := Ices.of(m)
	var th: Variant = m.court.things
	if not t.check(await Ices.throw(self, m, 0, 1, 2.8, float(b.lanes[0]) + 0.1), "thrown into it"):
		await Kit.close(self, m)
		return
	var f := m.wizard(1).f
	var row: Dictionary = Bells.rows(m, "map_thing")[0]
	t.check(row.by == "body" and row.slot == 1 and row.thrower == 0, "%s" % [row])
	t.check(th.held(f), "two tonnes stop him dead")
	var star: Array = b.star()
	var at: Vector3 = b.global_transform * b.block(0.0) * (star[0] as Vector3)
	await Ices.until(self, m, 0.2)
	t.check(at.distance_to(Knockback.com(f)) < 0.75, "the star is where he struck: %.2f m from his middle" % at.distance_to(Knockback.com(f)))
	await Ices.until(self, m, b.num("stick_s") + 0.1)
	t.check(not th.held(f), "and lets him go")
	await Ices.until(self, m, b.num("land_s") - 0.05)
	t.check(b.shells[0].standing() and not b.shells[1].standing() and m.court._holes.is_empty(), "it hangs, then falls")
	await Ices.until(self, m, b.num("land_s") + 0.05)
	t.check(not b.shells[0].standing() and b.shells[1].standing() and m.court.in_hole(b.position), "it is through the ice")
	t.check(not th._inside(f, b.shells[1]), "nobody under it")
	await Ices.until(self, m, b.num("rear_s") - 0.05)
	var up := func() -> int: return range(b.slabs.size()).filter(func(i): return b.shells[b._first + i].standing()).size()
	t.eq(up.call(), 0, "silence: nothing stands yet")
	var gap: float = b.num("rear_s") - b.num("land_s") - 0.07 * b.cracks.size() - 5.0 / b.num("crack_mps")
	t.check(gap > 0.0 and b.num("rear_s") - b.num("land_s") > 0.5, "the white lines lie there first")
	await Ices.until(self, m, b.num("rear_s") + 2.0 * b.num("ring_s") + 1.0)
	print("   in pieces %s; %s" % [range(b.slabs.size()).filter(func(k): return b.broken(k)), th.log_])
	t.check(up.call() >= b.slabs.size() - 1, "all of them stand, but perhaps for one that went to pieces round somebody: %d of %d" % [up.call(), b.slabs.size()])
	var stood: int = up.call()
	var s: Dictionary = b.slabs[0]
	t.check(m.court.in_hole(b.global_transform * ((s.at as Transform3D) * Vector3(s.wide * 0.5, 0, 0))), "black water where it lay")
	var lane: Vector3 = b.position + Ice.dir(float(b.lanes[0])) * 3.0
	t.check(not m.court.in_hole(lane) and _floor(m, lane), "and whole ice between them")
	while not th.lost.is_empty():
		await Kit.steps(self, 1)
	print("   spans %s" % [th.spans])
	t.check(th.spans.size() >= 1 and th.spans.all(func(r): return float(r.s) <= 3.4), "all up again within the limit")
	await Ices.until(self, m, b.num("slide_s") + 0.34 + b.num("glide_s") + 0.2)
	var last: Vector3 = b.to_global(b.piece(th.age_of(b)).origin)
	var her := m.wizard(0).f.torso.global_position
	print("   the last piece at %s, she at %s" % [last - b.position, her - b.position])
	t.check(b.shells[-1].standing() and last.slide(Vector3.UP).distance_to(her.slide(Vector3.UP)) < (b.position - her).slide(Vector3.UP).length() - 0.9, "the last piece came to her: %.2f m before her feet" % last.slide(Vector3.UP).distance_to(her.slide(Vector3.UP)))
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	t.check(b.state == Things.SPENT and up.call() == stood, "they stay for the round")
	t.check(m.court.wizards.all(func(w): return w.f.gaze == null and w.f.alive and w.f.leg_func("L") > 0.5 and w.f.leg_func("R") > 0.5), "all look where they like again, all alive, all on two legs")
	# They break, they melt, and who loses one loses it for good.
	var i := 2
	for k in 4:
		b.shells[b._first + i].struck(b.shells[b._first + i].global_position, 60.0, Vector3.RIGHT)
	t.check(b.broken(i) and not b.shells[b._first + i].standing(), "blows break a slab")
	t.check(b.spelled("fire", 0, b.shells[b._first + 5].global_position, 5.0) and b.broken(5) and not b.broken(4), "fire melts one")
	await Kit.close(self, m)


func _floor(m: DuelMatch, at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 0.5, at.z), Vector3(at.x, -0.2, at.z), VoxelPart.LAYER_WORLD)
	return not m.court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func test_weak_and_hard_a_dash_and_a_leg() -> void:
	for mps: float in [1.2, 3.0, 9.0]:
		var m := Ices.room(self)
		var b := Ices.of(m)
		Ices.clear_of(m, [1])
		var n := Ice.dir(b.yaw)
		m.wizard(1).f.teleport(b.position + n * 1.15, true)
		await Kit.steps(self, 30)
		Knockback._throw(m.court.knock, m.wizard(1).f, (-n + Vector3.UP * 0.25).normalized() * mps, {"P": 0.0, "dv": mps, "tier": Knockback.DOWN,
			"dir": -n, "at": m.wizard(1).f.torso.global_position, "blast": false, "tk": true, "school": "telekinesis", "thrower": 0})
		await Kit.steps(self, 120)
		t.check((b.state == Things.ACTIVE) == (mps > 2.0), "at %.1f m/s: %s" % [mps, "off" if b.state == Things.ACTIVE else "nothing"])
		while not m.court.things.lost.is_empty():
			await Kit.steps(self, 1)
		t.check(m.court.things.spans.all(func(s): return s.s <= 3.4), "%.1f m/s: %s" % [mps, m.court.things.spans])
		await Kit.close(self, m)
	var m := Ices.room(self)
	var b := Ices.of(m)
	Ices.clear_of(m, [1])
	m.wizard(1).f.teleport(b.position + Ice.dir(float(b.lanes[0])) * 2.2, true)
	await Kit.steps(self, 60)
	DuelDodge.of(m.wizard(1)).dodge(-Ice.dir(float(b.lanes[0])))
	await Kit.steps(self, 40)
	t.check(b.state == Things.ACTIVE and b.seat == 1, "a clumsy dash does it too")
	while not m.court.things.lost.is_empty():
		await Kit.steps(self, 1)
	t.check(m.court.things.spans.all(func(s): return s.s <= 3.4), "%s" % [m.court.things.spans])
	await Kit.close(self, m)
	# A blow on a leg; and the lake thawed under it.
	m = Ices.room(self)
	b = Ices.of(m)
	b.shells[3].struck(b.shells[3].global_position, 90.0, Vector3.RIGHT)
	t.check(b.state == Things.ACTIVE, "a blow on one leg")
	await Kit.close(self, m)
	m = Ices.room(self)
	b = Ices.of(m)
	m.court.ice.changed.emit(m.court.ice.cell_at(b.position), false)
	t.check(b.state == Things.ACTIVE, "the ice melts under it")
	await Kit.close(self, m)


func test_ice_holds_it_and_fire_hurries_it() -> void:
	var m := Ices.room(self)
	var b := Ices.of(m)
	var th: Variant = m.court.things
	Ices.clear_of(m, [])
	Ices.off(b, Vector3.BACK)
	t.check(b.state == Things.ACTIVE and th.holds.is_empty(), "a strong blow sets it off, nobody in it")
	await Ices.until(self, m, 0.6)
	t.check(b.spelled("ice", 0, b.position + Vector3.UP * 2.0, -5.0) and b.held_up(), "ice takes hold of it")
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	t.check(b.shells[0].standing() and m.court._holes.is_empty() and th.spans.is_empty(), "it stays up there, the lake stays whole")
	t.check(b.danger(1.0).is_empty(), "and nobody need run")
	await Kit.close(self, m)
	m = Ices.room(self)
	b = Ices.of(m)
	th = m.court.things
	Ices.clear_of(m, [])
	Ices.off(b, Vector3.RIGHT)
	await Ices.until(self, m, 0.5)
	t.check(b.spelled("fire", 0, b.position + Vector3.UP * 2.0, 5.0), "fire on the tongs")
	t.check(absf(th.age_of(b) - b.num("fall_s")) < 0.02, "it falls at once (%.2f)" % th.age_of(b))
	await Ices.until(self, m, b.num("land_s") + 0.1)
	t.check(b.shells[1].standing(), "down")
	await Kit.close(self, m)


func test_a_bot_keeps_off_the_lines() -> void:
	var m := Ices.room(self)
	var b := Ices.of(m)
	Ices.clear_of(m, [1], 7.0)
	var bot := DuelBot.drive(m.court, m.casters[1], 4, 77)
	Ices.off(b, Vector3.BACK)
	await Ices.until(self, m, b.num("land_s") - 0.1)
	var far: Dictionary = b.slabs.filter(func(s): return s.ring == 1)[-1]
	var mid: Vector3 = b.global_transform * ((far.at as Transform3D) * Vector3(far.wide * 0.5, 0, 0))
	m.wizard(1).f.teleport(mid, true)
	t.check(not m.court.things.safe(mid), "nobody comes back onto a slab that is about to rise")
	var i := b.slabs.find(far)
	await Ices.until(self, m, b.rears(i) - 0.03)
	var here: Vector3 = (b.global_transform * (far.at as Transform3D)).affine_inverse() * m.wizard(1).f.torso.global_position
	print("   the bot is at %s of a slab %.2f x %.2f, %s, %s" % [here, far.wide, far.long, m.wizard(1).f.state, bot.history.slice(-4)])
	t.check(here.x < -0.05 or here.x > float(far.wide) or absf(here.z) > float(far.long) * 0.5, "the bot has left it")
	await Kit.close(self, m)


func test_a_guest_sees_the_same_and_a_new_round_has_a_new_one() -> void:
	var sent := []
	var was := []
	var m := Ices.room(self)
	t.check(await Ices.throw(self, m), "off")
	var b := Ices.of(m)
	for age: float in [0.3, 1.2, 2.6, 4.9, 6.3]:
		while m.court.things.age_of(b) < age:
			await Kit.steps(self, 1)
		if age == 4.9:
			b.spelled("fire", 0, b.shells[b._first + 3].global_position, 5.0)
			await Kit.steps(self, 1)
		sent.append(Pose.new().capture(m))
		was.append(_seen(m))
	print("   the row: %s" % [sent[3].things])
	await Kit.close(self, m)
	# (From the first moment; and a late one who hears nothing before the lake is torn open.)
	for from: int in [0, 3]:
		m = Ices.room(self, {"replica": true})
		var pose := Pose.new()
		pose.freeze(m, 1)
		await Kit.steps(self, 3)
		for i in range(from, sent.size()):
			t.check(pose.apply(m, bytes_to_var(var_to_bytes(sent[i]))), "packet %d" % i)
			await Kit.steps(self, 1)
			var here := _seen(m)
			t.check(here[0] == was[i][0] and here[1] == was[i][1], "the same state %s" % [here.slice(0, 2)])
			t.check(here[2] == was[i][2], "the same of it stands, the same holes: %s" % [here[2]])
			var worst := 0.0
			for k in here[3].size():
				worst = maxf(worst, (here[3][k] as Vector3).distance_to(was[i][3][k]))
			t.check(worst < 0.12, "in the same places: %.3f m" % worst)
		await Kit.close(self, m)
	m = Ices.room(self, {"round_s": 10.0, "final_test_at_s": 9.5, "between_s": 0.1, "players": 2})
	b = Ices.of(m)
	var id := b.get_instance_id()
	Ices.off(b, Vector3.BACK)
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	t.check(b.state == Things.SPENT and not m.court._holes.is_empty(), "spent for this round")
	m.court.rules.time_up()
	t.check(await Kit.wait_round(self, m, 2, 900), "the next round")
	b = Ices.of(m)
	t.check(b.get_instance_id() != id and b.state == Things.READY and b.shells[0].standing() and m.court._holes.is_empty() and _floor(m, b.position + Ice.dir(b.cracks[0] + 0.2) * 1.8), "a whole one hangs there over a whole lake")
	await Kit.close(self, m)
	# (In an open arena it stands again by itself: the same node, the lake closed under it.)
	m = Ices.room(self, {"players": 5})
	b = Ices.of(m)
	Ices.clear_of(m, [], 9.0)
	Ices.off(b, Vector3.BACK)
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 1)
	m.court.things._stage(b, Things.READY, 0.0)
	await Kit.steps(self, 2)
	t.check(b.shells[0].standing() and not b.shells[1].standing() and range(b.slabs.size()).all(func(i): return not b.shells[b._first + i].standing()) and m.court._holes.is_empty(), "and in the open arena it is made whole")
	await Kit.close(self, m)


func _seen(m: DuelMatch) -> Array:
	var b := Ices.of(m)
	var up: Array = b.shells.map(func(s): return s.standing())
	return [b.state, b.extra, [up, m.court._holes.size()], b.shells.filter(func(s): return s.standing()).map(func(s): return s.global_position)]


func test_the_end_of_the_match_in_the_middle() -> void:
	for how: Array in [["round", 0.3], ["match", 0.3], ["match", 2.0], ["open", 0.3], ["open", 2.0]]:
		var open: bool = how[0] == "open"
		var m := Ices.room(self, {"players": 5} if open else {"players": 2, "max_rounds": 1 if how[0] == "match" else 3, "between_s": 9.0})
		var b := Ices.of(m)
		var th: Variant = m.court.things
		var f := m.wizard(1).f
		await Kit.steps(self, 40)
		Ices.clear_of(m, [1], 5.2)
		f.untouchable = false
		f.teleport(b.position + Vector3(0, 0, 2.2), true)
		await Kit.steps(self, 20)
		Knockback._throw(m.court.knock, f, Vector3(0, 1.2, -7.0), {"P": 0.0, "dv": 7.0, "tier": Knockback.DOWN, "dir": Vector3.FORWARD, "at": f.torso.global_position,
			"blast": false, "tk": true, "school": "telekinesis", "thrower": 0})
		for tick in 200:
			if b.state == Things.ACTIVE:
				break
			await Kit.steps(self, 1)
		if not t.check(b.state == Things.ACTIVE, "%s: off" % [how]):
			await Kit.close(self, m)
			continue
		await Ices.until(self, m, how[1])
		if how[1] < 1.0:
			t.check(th.held(f), "%s: he is against the block as it ends" % [how])
		else:
			var s: Dictionary = b.slabs[0]                  # (the next to rise, with him on it)
			f.teleport(b.global_transform * ((s.at as Transform3D) * Vector3(s.wide * 0.5, 0, 0)), true)
		if open:
			m.open_rules._finish(0, "time")
		else:
			m.court.rules.time_up()
		var score: Array = m.score.duplicate()
		var was: float = th.age_of(b)
		var back := 0.0
		var up := -1.0
		while th.age_of(b) < 5.8 and back < 20.0:
			await Kit.steps(self, 1)
			var age: float = th.age_of(b)
			back += maxf(0.0, was - age) + (100.0 if age == was else 0.0)
			was = age
			if up < 0.0 and f.state == "stand" and not th.held(f):
				up = age
		print("   %s: %s at age %.2f, he %s (up at %.2f) at %s" % [how, m.phase, was, f.state, up, f.torso.global_position - b.position])
		t.check(m.phase == ("over" if how[0] == "round" else "match_over") and back == 0.0, "%s: its time goes on and never back (%s, %.2f)" % [how, m.phase, back])
		t.check(b.shells[1].standing() and range(b.slabs.size()).filter(func(i): return b.shells[b._first + i].standing()).size() >= b.slabs.size() - 1, "%s: it came to its end" % [how])
		t.check(not th.held(f) and th.lost.is_empty() and f.state == "stand", "%s: he stands: %s" % [how, f.state])
		print("   of it in him: %s; %s" % [[0.3, 0.5, 0.7, 0.9].map(func(k): return b._caught(f, k)), th.log_])
		t.check(range(b.slabs.size()).all(func(i): return not th._inside(f, b.shells[b._first + i])), "%s: and in none of the slabs" % [how])
		t.check(how[1] > 1.0 or up <= 3.41, "%s: within the limit (%.2f s)" % [how, up])
		t.check(m.score == score and f.alive, "%s: and the result is what it was" % [how])
		await Kit.close(self, m)


## Where every screen draws it: the look is built and led through its whole play without a word of complaint (no picture here).
func test_its_look_goes_through_the_whole_play() -> void:
	var m := Ices.room(self)
	var b := Ices.of(m)
	var view: Node3D = Ice.View.new()
	b.drawn = true
	b.view = view
	b.add_child(view)
	var from := Time.get_ticks_msec()
	view.setup(b)
	print("   built in %d ms" % (Time.get_ticks_msec() - from))
	t.check(view._cells.size() > 2000 and view._slabs.size() == b.slabs.size(), "%d voxels of ice in the block" % view._cells.size())
	var music := AudioServer.get_bus_index("Music")
	var loud := AudioServer.get_bus_volume_db(music) if music >= 0 else 0.0
	t.check(await Ices.throw(self, m), "off")
	var took := {}
	var hushed := 0.0
	while b.state == Things.ACTIVE:
		await Kit.steps(self, 2)
		var t0 := Time.get_ticks_usec()
		view.draw(m.court.things.age_of(b))
		var sec := int(m.court.things.age_of(b))
		if not took.has(sec):
			took[sec] = []
		took[sec].append((Time.get_ticks_usec() - t0) / 1000.0)
		if music >= 0:
			hushed = minf(hushed, AudioServer.get_bus_volume_db(music) - loud)
	for sec: int in took:
		took[sec].sort()
		print("   second %d: drawn in %.2f ms (median), %.2f at most" % [sec, took[sec][took[sec].size() / 2], took[sec][-1]])
	t.check(music < 0 or hushed < -20.0, "silence after the boom: the music %.0f dB down" % hushed)
	t.check(music < 0 or absf(AudioServer.get_bus_volume_db(music) - loud) < 0.01, "and back where it was")
	t.check(not view.block.visible and view._chunks[0].node.visible and view._pit.hole.node.visible and view._slabs.all(func(s): return s.node.visible and s.hole.node.visible), "what is left stays")
	b.spelled("fire", 0, b.shells[b._first + 3].global_position, 5.0)
	await frames(6)
	t.check(not view._slabs[3].node.visible and view._crumbs.size() == 2, "a slab goes to pieces")
	m.court.things._stage(b, Things.READY, 0.0)
	await frames(3)
	t.check(view.block.visible and not view._pit.hole.node.visible and view._star == null and view._crumbs.is_empty(), "and all is whole again")
	await Kit.close(self, m)
