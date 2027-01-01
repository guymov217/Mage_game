extends "res://tests/duel_a_kit.gd"
## The lake's hanging block of ice (scripts/ordan/maps/things/ice_block.gd), many times: real aimed throws from everywhere in rooms
## of 2, 4 and 6, and its slabs rising under people who stand, walk or lie there. Nobody is without control for more than the one
## limit, nobody dies, loses a limb or his legs. The rest of it: test_thing_ice_block.gd.
##   THROWS=n LANDINGS=n: so many in each room (the gate takes fewer); SEATS=n: only that room; SEED=n: other throws and places.
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Ices := preload("res://tests/ice_block_kit.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Ice := preload("res://scripts/ordan/maps/things/ice_block.gd")


func _env(key: String, or_: int) -> int:
	return int(OS.get_environment(key)) if OS.get_environment(key) != "" else or_


func _rooms() -> Array:
	return [2, 4, 6] if OS.get_environment("SEATS") == "" else [_env("SEATS", 4)]


## A whole one again, and whole people: in the open arena (five and more seats) in the same match, else in a new one.
func _again(m: DuelMatch, seats: int) -> DuelMatch:
	if m == null or seats < 5:
		if m != null:
			await Kit.close(self, m)
		m = Ices.room(self, {"players": seats, "round_s": 1800.0, "final_test_at_s": 1799.0})
		for w: Wizard in m.court.wizards:
			w.f.untouchable = false
		await Kit.steps(self, 40)
		return m
	var b := Ices.of(m)
	var th: Variant = m.court.things
	th._stage(b, Things.READY, 0.0)
	for s in seats:
		m.respawn(s, m.court.spawns[s].position, 0.0)
		m.protected_until[s] = 0.0
		m.wizard(s).f.untouchable = false
	th.spans.clear()
	th.log_.clear()
	b._forget_people()
	await Kit.steps(self, 40)
	return m


## Says whose spine or pelvis went, when and by what.
func _told(m: DuelMatch, cords: Dictionary, what: Array) -> void:
	for w: Wizard in m.court.wizards:
		if int(cords.get(100 + w.slot, 0)) > w.f.torso.alive.count(1) + 12:
			print("   torn %s slot %d: torso %d of %d at age %.3f" % [what, w.slot, w.f.torso.alive.count(1), cords[100 + w.slot], m.court.things.age_of(Ices.of(m))])
		cords[100 + w.slot] = w.f.torso.alive.count(1)
		var now := Vector2(w.f.cord_legs, w.f.pelvis_f)
		var was: Vector2 = cords.get(w.slot, Vector2.ONE)
		if now.x < was.x - 0.01 or now.y < was.y - 0.01:
			var th: Variant = m.court.things
			print("   hurt %s slot %d: cord %.2f pelvis %.1f at age %.3f, %s, lost %s, at %s, last %s" % [what, w.slot, now.x, now.y, th.age_of(Ices.of(m)), w.f.state,
				th.lost.has(w.f.get_instance_id()), (w.f.torso.global_position - Ices.of(m).position).snappedf(0.01), th.log_.slice(-2)])
			print("      torso %d of %d, blows %s, pushes %s" % [w.f.torso.alive.count(1), w.f.torso.alive.size(), m.court.knock.hits.slice(-3).map(func(h): return [h.f.slot if is_instance_valid(h.f) else -1, h.get("J"), h.get("speed"), str(h.what) if is_instance_valid(h.get("what")) else ""]),
				m.court.wizards.map(func(o): return [o.slot, o.f.state, (o.f.torso.global_position - Ices.of(m).position).snappedf(0.1)])])
		cords[w.slot] = now


## What was done with him who is found in it: so that a failure says why.
func _story(m: DuelMatch, slot: int) -> void:
	var th: Variant = m.court.things
	var b := Ices.of(m)
	var f := m.wizard(slot).f
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = VoxelPart.LAYER_WORLD
	var parts := []
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			ask.shape = Ice.box(q.half_ext)
			ask.transform = q.global_transform.orthonormalized()
			for h: Dictionary in b.get_world_3d().direct_space_state.intersect_shape(ask, 8):
				if h.collider in b.shells:
					parts.append([q.part_name, b.shells.find(h.collider), q.linear_velocity.snappedf(0.1)])
	print("   in the ice: slot %d at age %.2f, %s, by %s, its slabs %d, %s" % [slot, th.age_of(b), f.torso.global_position.snappedf(0.01), parts, b.slabs.size(), th.log_.filter(func(e: Dictionary) -> bool: return e.slot == slot)])


func _whole(f: Fighter) -> String:
	if not f.alive:
		return "dead"
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and q.severed:
			return "without " + String(q.part_name)
	return "" if f.leg_func("L") > 0.5 and f.leg_func("R") > 0.5 else "legs %.2f %.2f, cord %.2f, pelvis %.1f" % [f.leg_func("L"), f.leg_func("R"), f.cord_legs, f.pelvis_f]


func test_many_throws() -> void:
	var n := _env("THROWS", 4)
	var all := []
	var late := []
	var hurt := []
	var hits := 0
	var tried := 0
	var inside := []
	var freed := []
	var from_throw := 0
	for seats: int in _rooms():
		var m: DuelMatch = null
		var rng := RandomNumberGenerator.new()
		rng.seed = 400 + seats + 1000 * _env("SEED", 0)
		var here := 0
		var missed := []
		for i in n:
			printerr("   room %d, throw %d" % [seats, i])
			m = await _again(m, seats)
			var b := Ices.of(m)
			var th: Variant = m.court.things
			var a := TAU * (i + rng.randf()) / n
			var far := rng.randf_range(1.9, 4.2)
			var by := i % seats
			var who := (by + 1) % seats
			tried += 1
			# (From a place where nothing stands between her, him and it.)
			for turn in 12:
				if Ices.open(m, far, a):
					break
				a += 0.2
				far = rng.randf_range(1.9, 4.2)
			var off: bool = await Ices.throw(self, m, by, who, far, a, 830000 + seats * 100 + i, rng.randfn(0.0, 3.0))
			# (What the throw itself did to him before it touched him is the throw's.)
			var cords := {}
			var broken := m.wizard(who).f.pelvis_f < 1.0
			from_throw += int(off and broken)
			if not off:
				missed.append([snappedf(far, 0.1), roundi(rad_to_deg(a)), "gripped" if m.court.knock.hits.size() > 0 else ""])
				continue
			hits += 1
			here += 1
			while b.state == Things.ACTIVE or not th.lost.is_empty():
				await Kit.steps(self, 1)
				_told(m, cords, [seats, i])
				if m.wizard(who).f.pelvis_f < 1.0 and not broken:
					broken = true
					hurt.append([seats, i, "his pelvis at age %.2f" % th.age_of(b)])
				for id: int in th.lost:
					if m.clock - float(th.lost[id].t0) > 3.41 and not [seats, i] in late:
						late.append([seats, i])
						print("   late: %s %s" % [[seats, i], th.lost[id]])
			for tick in 20:                               # (0.5 s at least, 1.7 s at most: who is caught is out by then)
				await Kit.steps(self, 60 if tick == 0 else 8)
				if b._under.is_empty():
					break
			freed.append_array(th.log_.filter(func(e): return e.what == "set_free").map(func(e): return snappedf(float(e.far) + (10.0 if e.again else 0.0), 0.1)))
			all.append_array(th.spans.map(func(r): return float(r.s)))
			for s in seats:
				var f := m.wizard(s).f
				if _whole(f) != "" and not (s == who and broken and f.cord_legs > 0.9 and f.leg_func("L") > 0.45 and f.leg_func("R") > 0.45):
					hurt.append([seats, i, s, _whole(f)])
				for k: int in [b._caught(f)]:
					if k >= 0:
						_story(m, s)
						inside.append([seats, i, s, k, snappedf(f.torso.global_position.y, 0.01), f.state, (b.shells[k].global_transform.affine_inverse() * f.torso.global_position).snappedf(0.01)])
		print("   room of %d: %d of %d set it off, missed [from m, degrees]: %s" % [seats, here, n, missed])
		await Kit.close(self, m)
	all.sort()
	print("   %d throws, %d falls: %.2f / %.2f / %.2f s, the longest %s" % [hits, all.size(), all[0], all[all.size() / 2], all[-1], all.slice(-6)])
	print("   %d of them came with a pelvis the throw had broken; %d were wedged and set free, so far off (+ 10: again) %s" % [from_throw, freed.size(), freed])
	t.check(hits >= tried * 0.85, "a thrown body sets it off: %d of %d" % [hits, tried])
	t.check(late.is_empty() and all[-1] <= 3.41, "nobody over the limit: %s" % [late])
	t.check(hurt.is_empty(), "nobody dead, nobody without a limb or his legs: %s" % [hurt])
	t.check(inside.is_empty(), "nobody is left in a solid: %s" % [inside])


func test_slabs_rise_under_people() -> void:
	var n := _env("LANDINGS", 3)
	var all := []
	var late := []
	var hurt := []
	var inside := []
	var freed := []
	var tipped := 0
	var fell := {"stand": [0, 0], "walk": [0, 0], "down": [0, 0]}
	var wet := 0
	for seats: int in _rooms():
		var m: DuelMatch = null
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + seats + 1000 * _env("SEED", 0)
		for i in n:
			printerr("   room %d, slabs %d" % [seats, i])
			m = await _again(m, seats)
			var b := Ices.of(m)
			var th: Variant = m.court.things
			Ices.clear_of(m, [], 5.3)
			Ices.off(b, Vector3.BACK if i % 2 == 0 else Vector3.RIGHT)
			await Ices.until(self, m, b.num("land_s") + 0.35)
			var on := {}
			var left := range(b.slabs.size())
			for s in seats:
				var k: int = left[rng.randi() % left.size()]
				left = left.filter(func(j): return (b.slabs[j].at as Transform3D).origin.distance_to((b.slabs[k].at as Transform3D).origin) > 1.3)
				on[s] = k
				var q: Dictionary = b.slabs[k]
				var f := m.wizard(s).f
				f.untouchable = false
				f.teleport(b.global_transform * ((q.at as Transform3D) * Vector3(float(q.wide) * rng.randf_range(0.15, 0.85), 0, float(q.long) * rng.randf_range(-0.35, 0.35))), true)
				m.cams[s].yaw = TAU * rng.randf()
				var how: String = ["stand", "walk", "down"][(s + i) % 3]
				if how == "down":
					f.fall(1.2, true)
				m.inputs[s].move_axis = Vector2.ZERO
				if how == "walk":
					m.inputs[s].move_axis = Vector2.UP.rotated(TAU * rng.randf()) * 0.25
				on[s] = [k, how]
			var was := {}
			var cords := {}
			while b.state == Things.ACTIVE or not th.lost.is_empty():
				await Kit.steps(self, 1)
				_told(m, cords, [seats, i, "slabs"])
				for s in seats:
					var f := m.wizard(s).f
					if th.age_of(b) > b.num("rear_s") + 1.3:
						m.inputs[s].move_axis = Vector2.ZERO
					var id := f.get_instance_id()
					if th.lost.has(id):
						was[s] = -1.0
						if m.clock - float(th.lost[id].t0) > 3.41 and not [seats, i, s] in late:
							late.append([seats, i, s])
							print("   late: %s %s %s" % [[seats, i, s], on[s], th.lost[id]])
					elif was.get(s, 0.0) < 0.0:
						was[s] = m.clock
					elif was.get(s, 0.0) > 0.0 and m.clock - float(was[s]) < 0.7 and f.state != "stand":
						tipped += 1
						was.erase(s)
			for tick in 20:                               # (0.5 s at least, 1.7 s at most: who is caught is out by then)
				await Kit.steps(self, 60 if tick == 0 else 8)
				if b._under.is_empty():
					break
			freed.append_array(th.log_.filter(func(e): return e.what == "set_free").map(func(e): return snappedf(float(e.far) + (10.0 if e.again else 0.0), 0.1)))
			all.append_array(th.spans.map(func(r): return float(r.s)))
			for s in seats:
				var f := m.wizard(s).f
				fell[on[s][1]][0] += 1
				fell[on[s][1]][1] += int(th.log_.any(func(e): return e.what == "slab" and e.slot == s))
				if _whole(f) != "":
					hurt.append([seats, i, s, _whole(f)])
				for k: int in [b._caught(f)]:
					if k >= 0:
						_story(m, s)
						inside.append([seats, i, s, k, on[s], f.state, (b.shells[k].global_transform.affine_inverse() * f.torso.global_position).snappedf(0.01)])
			th.log_.clear()
		await Kit.close(self, m)
	all.sort()
	print("   on rising slabs [people, tipped off]: %s; %d falls: %.2f / %.2f / %.2f s, the longest %s" % [fell, all.size(), all[0], all[all.size() / 2], all[-1], all.slice(-6)])
	print("   %d were wedged and set free, so far off (+ 10: again) %s" % [freed.size(), freed])
	# (One or another was led away from the heap before his slab rose.)
	t.check(int(fell.stand[1]) >= int(fell.stand[0]) - maxi(1, int(fell.stand[0]) / 10), "who stands on one is tipped off it")
	t.check(late.is_empty() and all[-1] <= 3.41, "nobody over the limit: %s" % [late])
	t.check(hurt.is_empty(), "nobody dead, nobody without a limb or his legs: %s" % [hurt])
	t.check(inside.is_empty(), "nobody is left in a solid: %s" % [inside])
	t.check(tipped <= maxi(1, all.size() / 15), "who is up stays up: %d tipped over" % tipped)
