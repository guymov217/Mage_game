extends Node
## Not a suite. The game's own telekinetic throw into every special thing that a social map has, from all sides and distances: does he
## set it off, how hard, what has it cost him (health, parts, spine), and how long from the grip till he stands upright?
##   -- --probe thing_throws     MAPS=alchemy_lab,graveyard     N=12 (throws a kind, each in a room of its own)
##   AGAINST=1    not into a thing: he who threw him walks into the way, and both must stand again
const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")


func _ready() -> void:
	_run.call_deferred()


static func _env(key: String, or_: String) -> String:
	return OS.get_environment(key) if OS.get_environment(key) != "" else or_


func _run() -> void:
	for map: String in _env("MAPS", "alchemy_lab,graveyard").split(","):
		if _env("AGAINST", "") != "":
			for i in int(_env("N", "12")):
				await _against(map, i)
			continue
		var kinds := {"": 0}
		var n := 0
		while n < kinds.size():
			for i in int(_env("N", "12")):
				await _one(map, kinds, n, i)
			n += 1
	get_tree().quit()


func _one(map: String, kinds: Dictionary, which: int, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map, which, i])
	var m := Kit.start(self, {"mode": "net", "arena": map, "party": true, "players": 2, "seed": 400 + i, "round_s": 90.0, "final_test_at_s": 89.0,
		"dedicated": true, "local_slot": 1})
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	var th: Variant = m.court.things
	if th == null or th.things.is_empty():
		print("THING {\"map\": \"%s\", \"none\": true}" % map)
		await Kit.close(self, m)
		return
	if kinds.has(""):
		kinds.clear()
		for x: Node3D in th.things:
			kinds[x.kind] = true
	var kind: String = kinds.keys()[which]
	var of_kind: Array = th.things.filter(func(x: Node3D) -> bool: return x.kind == kind)
	var b: Node3D = of_kind[rng.randi() % of_kind.size()]
	var f := m.wizard(1).f
	var n := Vector3.ZERO
	var far := rng.randf_range(1.9, 3.6)
	for k in 200:
		n = Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI))
		if m.court.ward.inside(b.global_position + n * (far + 1.5) + Vector3.UP, 0.4):
			break
	f.teleport(b.global_position + n * far, true)
	m.wizard(0).f.teleport(b.global_position + n * (far + 1.5) + n.cross(Vector3.UP) * rng.randf_range(-1.0, 1.0), true)
	await Kit.steps(self, 40)
	var hp := 0.0
	for p: VoxelPart in f.parts:
		hp += p.hp
	var row := {"map": map, "kind": kind, "i": i, "far": snappedf(far, 0.1)}
	Bells.aim(m, 0, b.global_position, 1)
	if not await Bells.lift(self, m, 0, 1, 820000 + i):
		row.fail = "no grip"
	else:
		var up_at := -1
		var gap := 0
		for tick in 900:
			if b.state == Things.READY:
				Bells.aim(m, 0, b.global_position, 1)
			await Kit.steps(self, 1)
			if b.state == Things.ACTIVE and not row.has("mps"):
				row.mps = snappedf((b.blow as Vector3).length(), 0.1)
				row.by_s = snappedf(tick / 120.0, 0.01)
			if not is_instance_valid(f) or not f.alive:
				break
			if tick > 60 and m.court.knock.grips.is_empty() and f.state == "stand" and f.torso.global_basis.y.y > 0.8:
				if up_at < 0:
					up_at = tick
				if tick - up_at >= 60:
					break
			elif up_at >= 0:
				up_at = -1
				gap += 1
		row.up_s = snappedf(up_at / 120.0, 0.01)
		row.again = gap
	if is_instance_valid(f):
		var now := 0.0
		for p: VoxelPart in f.parts:
			now += p.hp if is_instance_valid(p) else 0.0
		row.merge({"alive": f.alive, "hp": snappedf(hp - now, 0.1), "vital": snappedf(f.torso.hp + f.head.hp, 0.1), "cord": [snappedf(f.cord_legs, 0.01), snappedf(f.cord_arms, 0.01)],
			"legs": [snappedf(f.leg_func("L"), 0.01), snappedf(f.leg_func("R"), 0.01)], "severed": f.parts.filter(func(p): return is_instance_valid(p) and p.severed).size(),
			"wounds": m.court.knock.crash.log.size(), "spans": th.spans.map(func(r): return [r.slot, snappedf(r.s, 0.01)])})
	print("THING ", JSON.stringify(row))
	await Kit.close(self, m)


func _against(map: String, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map, "against", i])
	var m := Kit.start(self, {"mode": "net", "arena": map, "party": true, "players": 2, "seed": 7 + i, "round_s": 90.0, "final_test_at_s": 89.0,
		"dedicated": true, "local_slot": 1})
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	var men := [m.wizard(0).f, m.wizard(1).f]
	var at := Vector3.ZERO
	var way := Vector3.ZERO
	for k in 400:
		at = Vector3(rng.randf_range(m.court.ward.x0, m.court.ward.x1), 0, rng.randf_range(m.court.ward.z0, m.court.ward.z1))
		way = Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI))
		if [-1.6, 0.0, 2.4].all(func(d: float) -> bool: return m.court.ward.inside(at + way * d + Vector3.UP, 0.4) and _free(m, at + way * d)):
			break
	men[1].teleport(at, true)
	men[0].teleport(at - way * 1.5, true)
	await Kit.steps(self, 40)
	var row := {"map": map, "i": i}
	Bells.aim(m, 0, at + way * 6.0, 1)
	if not await Bells.lift(self, m, 0, 1, 830000 + i):
		row.fail = "no grip"
	else:
		var up := [-1, -1]
		var fell := [0, -1]
		for tick in 900:
			if not m.court.knock.grips.is_empty():
				Bells.aim(m, 0, at + way * 6.0, 1)
				if tick == 100:
					men[0].teleport(at + way * 2.2, true)
			await Kit.steps(self, 1)
			for k in 2:
				var f: Fighter = men[k]
				if not is_instance_valid(f) or not f.alive:
					continue
				var ok: bool = f.state == "stand" and f.torso.global_basis.y.y > 0.8 and not m.court.knock.gripped(f)
				if k == 0 and not ok and fell[1] < 0 and tick > 100:
					fell[1] = tick
				if not ok:
					up[k] = -1
				elif up[k] < 0 and tick > 60:
					up[k] = tick
			if up.all(func(u: int) -> bool: return u >= 0 and tick - u > 60) and tick > 260:
				break
		row.merge({"thrown_up_s": snappedf(up[1] / 120.0, 0.01), "thrower_fell": fell[1] >= 0, "thrower_down_s": snappedf((up[0] - fell[1]) / 120.0, 0.01) if fell[1] >= 0 else 0.0,
			"alive": men.map(func(f): return is_instance_valid(f) and f.alive)})
	print("AGAINST ", JSON.stringify(row))
	await Kit.close(self, m)


func _free(m: DuelMatch, at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := CapsuleShape3D.new()
	ball.radius = 0.35
	ball.height = 1.6
	q.shape = ball
	q.transform.origin = at + Vector3.UP * 1.0
	q.collision_mask = VoxelPart.LAYER_WORLD
	return m.court.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
