extends "res://tests/harder_probe.gd"
## Not a suite. The throws that are hard on a man: slim stonework, the corners and edges of a map, the open arena, three throws in a row,
## a room with a bot. His own measures: every part against everything solid, when he stands and when he is upright, his legs, the time of
## the main thread. LIST=arena:mode:seed,... (mode thin, edge, open, again, series: THROWS=10 of one man, bot)   J=110.4   SMASH=0
var cpu_last := 0
var cpu_worst := 0
var cpu_on := false

static func _cpu() -> int:
	var a := FileAccess.open("/proc/self/schedstat", FileAccess.READ)
	return int(a.get_line().split(" ")[0]) if a != null else 0

func _physics_process(_dt: float) -> void:
	if not cpu_on: return
	var n := _cpu()
	cpu_worst = maxi(cpu_worst, n - cpu_last)
	cpu_last = n

func _run() -> void:
	if _env("SMASH", "1") == "0" and Tuning.keys().has("party.smash"):
		(Tuning.value("party.smash") as Dictionary)["on"] = false
	var span := _env("SEEDS", "1-6").split("-")
	for one: String in _env("LIST", "").split(","):
		var a := one.split(":")
		print("CASE ", one)
		await _go(a[0], int(a[2]), a[1])
	get_tree().quit()

func _solid(o: Object) -> bool:
	return is_instance_valid(o) and not (o is Breakable and (o.broken))

func _go(arena: String, sd: int, mode: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([arena, sd, mode])
	seed(hash([arena, sd, mode, "w"]))
	var o := {"arena": arena, "seed": sd}
	if mode == "open": o.merge({"players": 8, "open_arena": true})
	if mode == "bot": o.merge({"mode": "bot", "foe": "bot", "ranked": false})
	var m := await _room(o)
	if m.court.get_node_or_null("PartyRules"): m.court.get_node("PartyRules").set_physics_process(false)
	var knock: Knockback = m.court.knock
	var f := m.wizard(1).f
	var row := {"arena": arena, "seed": sd, "mode": mode}
	var stand := Vector3.INF
	var aim := Vector3.INF
	var w := m.court.ward
	if mode == "thin":
		var all := Breakable.all.filter(func(b): return m.court.is_ancestor_of(b) and not b.broken and not b.is_in_group(&"party_furniture") and _slim(b))
		row.thin = all.size()
		for k in 200:
			if all.is_empty(): break
			var prop: Breakable = all[rng.randi() % all.size()]
			var way0 := Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI))
			var at := prop.global_position + way0 * rng.randf_range(1.3, 2.6)
			at.y = 0.0
			if w.inside(at + Vector3.UP, 0.4) and _free(f, at):
				stand = at; aim = prop.global_position; row.at = prop.model if prop.model != "" else String(prop.name); break
	else:
		for k in 600:
			var at := Vector3(rng.randf_range(w.x0, w.x1), 0, rng.randf_range(w.z0, w.z1))
			if mode in ["edge", "again"]:
				var c := Vector3([w.x0, w.x1][sd % 2], 0, [w.z0, w.z1][(sd / 2) % 2])
				at = c.lerp(Vector3((w.x0 + w.x1) / 2, 0, (w.z0 + w.z1) / 2), rng.randf_range(0.05, 0.4))
				if sd > 4: at = Vector3([w.x0 + 1.2, w.x1 - 1.2][sd % 2], 0, rng.randf_range(w.z0, w.z1))
				aim = c if sd <= 4 else at + Vector3([-5, 5][sd % 2], 0, rng.randf_range(-2, 2))
			else:
				aim = at + Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI)) * 5.0
			if w.inside(at + Vector3.UP, 0.4) and _free(f, at):
				stand = at; break
	if stand == Vector3.INF:
		row.fail = "no place"; print("THROW ", JSON.stringify(row)); await Kit.close(self, m); return
	var way := (aim - stand).slide(Vector3.UP).normalized()
	f.teleport(stand)
	await Kit.steps(self, 50)
	var s00 := _count(f)
	row.sound = snappedf(s00.vital, 0.1)
	f.died.connect(func(_f: Fighter, c: String) -> void: print("   CAUSE ", c))
	for go in (3 if mode == "again" else int(_env("THROWS", "10")) if mode == "series" else 1):
		await _hurl(m, f, knock, way, row.duplicate(), sd, go, rng)
		if not is_instance_valid(f) or not f.alive: break
		await Kit.steps(self, 120)
		for k in 900:   # (nobody is gripped again so soon)
			if not is_instance_valid(f) or not f.alive: break   # (he bled out meanwhile: the match is closed below, not left under the next)
			if mode != "series" or float(knock.grip_guard.get(f.get_instance_id(), -1.0)) <= knock.clock and not Knockback.guarded(f): break
			await Kit.steps(self, 1)
		if not is_instance_valid(f) or not f.alive:
			if is_instance_valid(f):
				print("   DIED after throw ", go, " blood ", snappedf(f.blood, 0.1), " trunk ", snappedf(f.torso.hp, 0.1), " head ", snappedf(f.head.hp, 0.1), " heart ", snappedf(f.heart_t, 0.1))
			else:
				print("   DIED after throw ", go)
			break
		way = -way if go == 0 else way.rotated(Vector3.UP, 1.3)
		if mode == "series":   # (not at a wall he stands against: where he has room to fly)
			for k in 60:
				way = Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI))
				if w.inside(f.torso.global_position + way * 2.5, 0.3) and w.inside(f.torso.global_position - way * 1.2, 0.2) and _clear(f, way): break   # (the Bolt starts behind him: not beyond the ward, nor behind what he fell among)
	await Kit.close(self, m)

func _clear(f: Fighter, way: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform.origin = f.torso.global_position - way * 1.2
	q.motion = way * 1.0
	q.collision_mask = ~0
	q.exclude = f.parts.filter(func(p): return is_instance_valid(p)).map(func(p): return p.get_rid())
	var space := f.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 1.0

func _slim(b: Breakable) -> bool:
	var ab := AABB()
	for cs in b.get_children():
		if cs is CollisionShape3D and cs.shape:
			ab = ab.merge(cs.transform * cs.shape.get_debug_mesh().get_aabb()) if ab.size != Vector3.ZERO else cs.transform * cs.shape.get_debug_mesh().get_aabb()
	return ab.size.y > 0.5 and minf(ab.size.x, ab.size.z) < 0.2 and b.global_position.y < 1.6

func _hurl(m: DuelMatch, f: Fighter, knock: Knockback, way: Vector3, row: Dictionary, sd: int, go: int, rng: RandomNumberGenerator) -> void:
	row.go = go
	var s0 := _count(f)
	for k in 3:
		var p: VoxelPart = f.head if sd % 3 == 0 and k == 0 else f.torso
		var a := p.global_position
		SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": a - way * (1.2 - 0.3 * k), "to": a, "size": 2, "charge": 2.5, "J": float(_env("J", "110.4")), "speed": 18.0, "cast": 910000 + sd * 100 + go * 10 + k})
		for i in 60:
			await Kit.steps(self, 1)
			if not knock.grips.is_empty(): break
		if not knock.grips.is_empty() or f.state != "stand": break
	if knock.grips.is_empty() or not knock.grips[0].has("thrower"):
		row.fail = "no grip"; print("THROW ", JSON.stringify(row)); return
	await Kit.steps(self, 8)
	var client := Commands.new()
	var pitch := rng.randf_range(-0.05, 0.15) if sd % 3 != 1 else 0.6
	client.aim(atan2(way.x, way.z), pitch)
	Commands.new().apply(m, client.sample(m.round_i), 0)
	row.pitch = snappedf(pitch, 0.01)
	var last := {}
	var cross := {}
	var free_at := -1
	var fast := 0.0
	var up_from := -1
	var falls := 0
	var was := ""
	var h0 := knock.hits.size()
	var out := 0
	var low := INF
	var deep := 0
	var space := f.get_world_3d().direct_space_state
	cpu_last = _cpu(); cpu_worst = 0; cpu_on = true
	row.first_stand = 0.0
	row.up = 0.0
	for i in 900:
		await Kit.steps(self, 1)
		if not is_instance_valid(f) or not f.is_inside_tree():
			row.gone = true; break
		if free_at < 0 and knock.grips.is_empty(): free_at = i
		if free_at >= 0: fast = maxf(fast, Knockback.com_velocity(f).length())
		for q: VoxelPart in f.parts:
			if not is_instance_valid(q) or q.severed or q.missing: continue
			var c := q.global_position
			if last.has(q) and c.distance_to(last[q]) > 0.001:
				var r := PhysicsRayQueryParameters3D.create(last[q], c, VoxelPart.LAYER_WORLD)
				var hit := space.intersect_ray(r)
				if not hit.is_empty() and _solid(hit.collider):
					var key := [String(q.part_name), hit.collider.get_instance_id()]
					cross[key] = int(cross.get(key, 0)) + 1
			last[q] = c
			if not m.court.ward.inside(c, -0.12): out += 1
			low = minf(low, c.y)
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = f.torso.global_position
		pq.collision_mask = VoxelPart.LAYER_WORLD
		if not space.intersect_point(pq, 1).is_empty(): deep += 1
		for n: String in ["thighL", "shinL", "thighR", "shinR"]:
			var q: VoxelPart = f.by_name[n]
			var now := [q.fracture, snappedf(q.hp, 1.0), snappedf(q.function(), 0.01)]
			if q.get_meta("was", []) != now:
				print("   L ", i, " ", n, " ", q.get_meta("was", []), " -> ", now, " v ", snappedf(q.linear_velocity.length(), 0.1))
				q.set_meta("was", now)
		if i % 40 == 0:
			var beyond := f.parts.filter(func(q): return is_instance_valid(q) and not q.severed and not m.court.ward.inside(q.global_position, 0.0)).map(func(q): return String(q.part_name))
			print("   T ", i, " ", f.state, " limp ", f.limp, " can ", f.can_stand(), " up ", snappedf(f.torso.global_basis.y.y, 0.01), " at ", f.torso.global_position.snappedf(0.01), " v ", snappedf(f.torso.linear_velocity.length(), 0.1), " dt ", snappedf(f.down_timer, 0.01), " rise ", snappedf(f.rise_t, 0.01), " stall ", snappedf(f.rise_stall, 0.01), " legs ", snappedf(f.leg_func("L"), 0.01), " ", snappedf(f.leg_func("R"), 0.01), " vital ", snappedf(f.torso.hp + f.head.hp, 0.1), " beyond ", beyond)
			if i in [480, 720]: _held(f)
		if was == "stand" and f.state != "stand" and free_at >= 0: falls += 1
		was = f.state
		if free_at >= 0 and i > free_at + 60:
			if f.state == "stand" and row.first_stand == 0.0: row.first_stand = snappedf((i + 8) / 120.0, 0.01)
			if f.state == "stand" and f.torso.global_basis.y.y > 0.8:
				if up_from < 0: up_from = i
				if i - up_from >= 60:
					row.up = snappedf((up_from + 8) / 120.0, 0.01); break
			else: up_from = -1
		if not f.alive: break
	cpu_on = false
	row.cpu_ms = snappedf(cpu_worst / 1e6, 0.1)
	var s2 := _count(f)
	# a part beyond something solid at the end, seen from the trunk
	var parted := []
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed and not q.missing and q != f.torso:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(f.torso.global_position, q.global_position, VoxelPart.LAYER_WORLD))
			if not hit.is_empty() and _solid(hit.collider): parted.append([String(q.part_name), String(hit.collider.name)])
	var cr := {}
	for k: Array in cross:
		var b := instance_from_id(k[1])
		cr[k[0] + ">" + (String(b.model if b is Breakable and b.model != "" else b.name) if is_instance_valid(b) else "gone")] = cross[k]
	var hh := knock.hits.slice(h0).filter(func(h): return h.get("f") == f and (h.get("slam", false) or h.get("prop", false)))
	row.legs = [snappedf(f.leg_func("L"), 0.01), snappedf(f.leg_func("R"), 0.01)]
	row.can = f.can_stand()
	row.blood = snappedf(f.blood, 0.1)
	row.rung = snappedf(f.concussion, 0.01)
	row.cord = [snappedf(f.cord_legs, 0.01), snappedf(f.cord_arms, 0.01)]
	row.spine = range(f.torso.alive.size()).filter(func(i): return f.torso.organ[i] == Anatomy.SPINE and not f.torso.alive[i]).size()
	row.hp2 = [snappedf(f.torso.hp, 0.1), snappedf(f.head.hp, 0.1)]
	row.bleed = f.parts.map(func(p): return snappedf(p.bleed, 0.01)).reduce(func(a, b): return a + b, 0.0)
	row.artery = f.parts.map(func(p): return p.artery).reduce(func(a, b): return a + b, 0.0)
	row.heart = [snappedf(f.heart_t, 0.1), snappedf(f.organ_health(Anatomy.HEART), 0.01)]
	row.head_left = [snappedf(f.head.integrity, 0.01), snappedf(f.brain_lost(), 0.01)]
	row.trunk_left = snappedf(f.torso.integrity, 0.01)
	row.exc = f.parts.map(func(p): return p.get_collision_exceptions().size() if is_instance_valid(p) else 0).reduce(func(a, b): return a + b, 0)
	row.wounds = knock.crash.log.map(func(w): return [w.part, w.kind, snappedf(w.speed, 0.1), snappedf(w.J, 0.1), w.took])
	row.merge({"mps": snappedf(fast, 0.01), "n": hh.size(), "helpless": row.first_stand, "falls": falls, "cross": cr, "parted": parted, "deep": deep, "out": out, "low": snappedf(low, 0.01),
		"through": cr.keys().filter(func(k): return String(k).begins_with("torso") or String(k).begins_with("head")).size(), "inside": _inside(f), "hp": snappedf(s0.hp - s2.hp, 0.1), "vital": snappedf(s0.vital - s2.vital, 0.1),
		"vox": s0.vox - s2.vox, "alive": f.alive, "state": f.state, "stood": 1 if row.up > 0 else -1, "worst_ms": row.cpu_ms, "at_end": str(f.torso.global_position.snappedf(0.01)),
		"severed": f.parts.filter(func(p): return is_instance_valid(p) and p.severed).size(), "hits": hh.map(func(h): return [h.what.model if is_instance_valid(h.what) and h.what is Breakable else str(h.get("what")).left(18), snappedf(h.get("speed", 0.0), 0.1), h.get("broken", h.get("slam", false))])})
	print("THROW ", JSON.stringify(row))
