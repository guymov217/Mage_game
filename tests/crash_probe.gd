extends "res://tests/party_furniture_kit.gd"
## Not a suite. What one telekinetic throw into a thing costs him who is thrown (CrashWounds), measured over seeded throws in
## the social rooms: a solid Bolt lifts him by the part it struck, an ordinary aim packet in the grip sends him, and the
## flight, the crash, the floor and the getting up are the game's own.
##   -- --probe crash_probe      KINDS=tea,study,catch,casket,stall,still,pots,wall,column,floor   SEEDS=1-20   CRASH=0 (nothing of
##                               CrashWounds: as it was before)   TRACE=1 (every first touch of a part on a thing)
##                               SERIES=1 (the same man against the wall again and again until he dies: "SERIES {...}")
## One JSON line a throw ("CRASH {...}"): hit points, blood and voxels lost by the bolt, by the crash and by the floor after it.
const ARENA := {"tea": "courtyard", "study": "courtyard", "catch": "lake", "casket": "graveyard", "stall": "bell_market",
	"still": "alchemy_lab", "pots": "greenhouse", "wall": "courtyard", "column": "courtyard", "floor": "courtyard"}
const GRIPS := ["torso", "torso", "torso", "head", "shinL", "torso", "torso", "shinR", "forearmL", "torso"]


class Say:
	func check(ok: bool, what: String) -> void:
		if not ok:
			print("   NOT ", what)


static func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _ready() -> void:
	t = Say.new()
	_run.call_deferred()


func _run() -> void:
	if _env("CRASH", "1") == "0" and Tuning.keys().has("knockback.crash"):
		(Tuning.value("knockback.crash") as Dictionary)["on"] = false
	var span := _env("SEEDS", "1-20").split("-")
	for kind: String in _env("KINDS", "tea,study,catch,casket,stall,still,pots,wall,column,floor").split(","):
		for sd in range(int(span[0]), int(span[-1]) + 1):
			if _env("SERIES", "") != "":
				await _series(sd)
			else:
				await _one(kind, sd)
	get_tree().quit()


static func _state(f: Fighter) -> Dictionary:
	var s := {"hp": 0.0, "torso": f.torso.hp, "head": f.head.hp, "blood": f.blood, "bleed": 0.0, "vox": {}, "n": 0, "cloth": 0, "frac": 0}
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p):
			continue
		s.hp += p.hp
		s.bleed += p.bleed
		s.vox[String(p.part_name)] = 0 if p.severed or p.missing else p.alive_count
		s.n += 0 if p.severed or p.missing else p.alive_count
		s.frac += int(p.fracture > 0)
	for c: ClothSurface in ClothLayer.surfaces_of(f):
		for i in c.n:
			s.cloth += int(c.px[i * 4] & ClothSurface.GONE)
	return s


static func _lost(a: Dictionary, b: Dictionary) -> Dictionary:
	var by := {}
	for k: String in a.vox:
		if int(a.vox[k]) != int(b.vox[k]):
			by[k] = int(a.vox[k]) - int(b.vox[k])
	return {"hp": snappedf(a.hp - b.hp, 0.1), "torso": snappedf(a.torso - b.torso, 0.1), "head": snappedf(a.head - b.head, 0.1), "blood": snappedf(a.blood - b.blood, 0.1),
		"vox": int(a.n) - int(b.n), "by": by, "cloth": int(b.cloth) - int(a.cloth), "frac": int(b.frac) - int(a.frac)}


func _one(kind: String, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([kind, sd])
	seed(hash([kind, sd, "world"]))
	var m := await _room({"arena": ARENA[kind], "seed": sd})
	m.court.get_node("PartyRules").set_physics_process(false)
	var knock: Knockback = m.court.knock
	var f := m.wizard(1).f
	var target := Vector3.ZERO
	var front := Vector3.LEFT
	var gap := rng.randf_range(1.5, 2.1)
	if Furniture.MODELS.has(kind):
		var prop := _find(m, Furniture.MODELS[kind])
		target = prop.global_position
		front = prop.global_basis.z.normalized()
	elif kind == "wall":
		target = Vector3(9.9, 0, rng.randf_range(-5.4, -4.4))
	elif kind == "column":
		for c: Breakable in m.court.columns:
			if c.global_position.x > 0.0 and (target == Vector3.ZERO or c.global_position.z < target.z):
				target = c.global_position
		front = -Vector3(target.x, 0, target.z).normalized()
	else:
		target = _open_floor(f, rng)
	target.y = 0.0
	var side := front.cross(Vector3.UP)
	var stand := target + front * gap + side * rng.randf_range(-0.3, 0.3)
	f.teleport(stand)
	var face := atan2(front.x, front.z) + rng.randf_range(-0.7, 0.7) + (PI if sd % 5 == 4 else 0.0)   # (every fifth goes in face first)
	m.cams[1].yaw = face
	m.wizard(1).face_yaw = face
	await Kit.steps(self, 60)
	var part: VoxelPart = f.by_name[GRIPS[(sd - 1) % GRIPS.size()]]
	var s0 := _state(f)
	var at := part.global_position
	SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at + front * 1.5, "to": at, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 810000 + sd})
	for i in 60:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	var row := {"kind": kind, "seed": sd, "grip": String(part.part_name), "back": sd % 5 != 4}
	if knock.grips.is_empty():
		row.fail = "no grip"
		print("CRASH ", JSON.stringify(row))
		await Kit.close(self, m)
		return
	await Kit.steps(self, 8)
	var way := target - f.torso.global_position
	var client := Commands.new()
	client.aim(atan2(way.x, way.z) + rng.randf_range(-0.05, 0.05), rng.randf_range(0.0, 0.12))
	Commands.new().apply(m, client.sample(m.round_i), 0)
	var was := {}
	var touched := {}
	var s1 := {}
	var s2 := {}
	var crash := -1
	row.stood = -1
	var fast := 0.0
	for i in 900:
		await Kit.steps(self, 1)
		var free := knock.grips.is_empty()
		if free and s1.is_empty():
			s1 = _state(f)
			row.release = i
		if free:
			fast = maxf(fast, Knockback.com_velocity(f).length())
			if _env("TRACE", "") != "" and i < int(row.release) + 200:
				_touches(f, was, touched, i - int(row.release), row)
		if crash < 0 and knock.hits.any(func(h): return h.get("f") == f and (h.get("slam", false) or h.get("prop", false))):
			crash = i
			row.at_s = snappedf((i - int(row.release)) / 120.0, 0.001)
		if crash >= 0 and i == crash + 12:
			s2 = _state(f)
		if not f.alive:
			break
		if free and i > int(row.release) + 90 and f.state == "stand":
			row.stood = i - int(row.release)
			break
	var s3 := _state(f)
	if s2.is_empty():
		s2 = s3
	row.merge({"mps": snappedf(fast, 0.01), "alive": f.alive, "state": f.state, "bolt": _lost(s0, s1), "crash": _lost(s1, s2), "after": _lost(s2, s3), "all": _lost(s1, s3),
		"full": [snappedf(s0.torso, 0.1), snappedf(s0.head, 0.1), snappedf(s0.hp, 0.1), s0.n], "severed": f.parts.filter(func(p): return is_instance_valid(p) and p.severed).map(func(p): return String(p.part_name)),
		"hits": knock.hits.filter(func(h): return h.get("f") == f).map(func(h): return [h.what.name if is_instance_valid(h.what) else ("gone" if h.has("prop") or h.has("slam") or h.has("part") else "floor"), snappedf(h.J, 0.1), snappedf(h.get("speed", 0.0), 0.01),
			String(h.part.part_name) if h.has("part") else (String(h.source_part.part_name) if h.has("source_part") else ""), h.get("broken", h.get("slam", false))])})
	if knock.get("crash") != null:
		row.wounds = knock.crash.log.map(func(w): return [w.get("kind", ""), w.get("part", ""), snappedf(w.get("speed", 0.0), 0.01), snappedf(w.get("J", 0.0), 0.1), w.get("took", 0), snappedf(w.get("dmg", 0.0), 0.1)])
	print("CRASH ", JSON.stringify(row))
	await Kit.close(self, m)


## How many throws against a wall does a man live through, Bolt, crash and bleeding together: what a round won by throws
## alone takes. A fresh stretch of wall each time, the rubble of the last throw swept away; only throws that gripped count.
func _series(sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["series", sd])
	var m := await _room({"arena": "courtyard", "seed": sd, "round_s": 900.0, "final_test_at_s": 890.0})
	m.court.get_node("PartyRules").set_physics_process(false)
	var knock: Knockback = m.court.knock
	var f := m.wizard(1).f
	var rows := []
	var missed := 0
	var start := Engine.get_physics_frames()
	while rows.size() < 16 and missed < 16 and f.alive:
		for b: Node in m.court.find_children("*", "RigidBody3D", true, false):
			if (b as RigidBody3D).collision_layer & Breakable.LAYER_RUBBLE and not b is VoxelPart:
				b.queue_free()
		var stand := _wall_place(f, rng)
		if stand == Vector3.INF:
			break
		f.teleport(stand)
		m.cams[1].yaw = -PI / 2.0 + rng.randf_range(-0.7, 0.7)
		for i in 900:   # (up, and his guard over)
			await Kit.steps(self, 1)
			if i > 60 and f.state == "stand" and float(knock.grip_guard.get(f.get_instance_id(), -1.0)) <= knock.clock or not f.alive:
				break
		if not f.alive or not f.is_inside_tree():
			break
		var part: VoxelPart = f.by_name[["torso", "torso", "head", "shinL"][rng.randi() % 4]]
		if part.severed or part.missing:
			part = f.torso
		var s0 := _state(f)
		SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": part.global_position + Vector3.LEFT * 1.5, "to": part.global_position, "size": 2, "charge": 2.5, "J": 110.4, "speed": 18.0, "cast": 830000 + sd * 100 + rows.size() + missed * 20})
		for i in 60:
			await Kit.steps(self, 1)
			if not knock.grips.is_empty() or not f.alive:
				break
		var s1 := _state(f)
		if knock.grips.is_empty() and f.alive:
			missed += 1
			continue
		if f.alive:
			await Kit.steps(self, 8)
			var client := Commands.new()
			client.aim(PI / 2.0 + rng.randf_range(-0.05, 0.05), rng.randf_range(0.0, 0.12))
			Commands.new().apply(m, client.sample(m.round_i), 0)
		for i in 600:
			await Kit.steps(self, 1)
			if not f.alive or (knock.grips.is_empty() and knock.flights.is_empty() and f.state == "stand" and i > 120):
				break
		var s2 := _state(f)
		rows.append([String(part.part_name), snappedf(s0.torso + s0.head - s1.torso - s1.head, 0.1), snappedf(s1.torso + s1.head - s2.torso - s2.head, 0.1), int(s1.n) - int(s2.n)])
	print("SERIES ", JSON.stringify({"seed": sd, "throws": rows.size(), "missed": missed, "alive": f.alive, "s": snappedf((Engine.get_physics_frames() - start) / 120.0, 0.1), "torso": snappedf(f.torso.hp, 0.1), "head": snappedf(f.head.hp, 0.1), "blood": snappedf(f.blood, 1.0), "legs": [snappedf(f.leg_func("L"), 0.01), snappedf(f.leg_func("R"), 0.01)], "stands": f.can_stand(), "state": f.state, "rows": rows}))
	await Kit.close(self, m)


## Where he can fly six metres east and meet nothing but the floor.
func _open_floor(f: Fighter, rng: RandomNumberGenerator) -> Vector3:
	var ask := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.6, 2.0, 1.5)
	ask.shape = box
	ask.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	for k in 400:
		var at := Vector3(rng.randf_range(-7.0, 3.0), 0, rng.randf_range(-7.0, 7.0))
		ask.transform.origin = at + Vector3(2.0, 1.15, 0)
		if f.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
			return at
	return Vector3(3.0, 0, 4.4)


## Before a stretch of the east wall that still stands from the ankle to the shoulder, with room to stand and to fly.
func _wall_place(f: Fighter, rng: RandomNumberGenerator) -> Vector3:
	var space := f.get_world_3d().direct_space_state
	for k in 60:
		var at := Vector3(9.9 - rng.randf_range(1.5, 2.1), 0, rng.randf_range(-7.0, 7.0))
		var ok := true
		for dz: float in [-0.35, 0.0, 0.35]:
			for y: float in [0.3, 0.9, 1.4]:
				var ask := PhysicsRayQueryParameters3D.create(at + Vector3(-1.6, y, dz), at + Vector3(3.0, y, dz), VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
				var hit := space.intersect_ray(ask)
				ok = ok and not hit.is_empty() and absf(hit.position.x - 9.95) < 0.4
		if ok:
			return at
	return Vector3.INF


## Every part's first touch on each thing: the ground for deciding what "met" means.
func _touches(f: Fighter, was: Dictionary, touched: Dictionary, k: int, row: Dictionary) -> void:
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed:
			continue
		var s := PhysicsServer3D.body_get_direct_state(p.get_rid())
		var v: Array = was.get(p, [Vector3.ZERO, Vector3.ZERO])
		for i in s.get_contact_count():
			var o := s.get_contact_collider_object(i)
			if not is_instance_valid(o) or o is VoxelPart:
				continue
			var host := p.host_part(s.get_contact_local_shape(i))
			var name_ := String((o as Node).name) if o is Breakable else (o.get_class() + ":" + String((o as Node).name))
			var key := [host, name_.split("@")[0] if not o is Breakable else name_]
			var at := s.get_contact_local_position(i)
			var n := s.get_contact_local_normal(i)
			var into: float = -((v[0] as Vector3) + (v[1] as Vector3).cross(at - p.global_position)).dot(n)
			if into > float(touched.get(key, 1.0)):
				touched[key] = into
				print("   TOUCH ", k, " ", host.part_name if is_instance_valid(host) else "?", " on ", name_, " layer ", (o as CollisionObject3D).collision_layer, " into ", snappedf(into, 0.01), " n ", n.snappedf(0.1), " y ", snappedf(at.y, 0.01))
		was[p] = [p.linear_velocity, p.angular_velocity]
