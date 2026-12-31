extends "res://tests/party_furniture_kit.gd"
## Not a suite. The aimed telekinetic throw of the social rooms measured over seeded throws on every social map (PartyThrow,
## PartySmash): a solid Bolt grips the man, an ordinary aim packet sends him, the rest is the game's own.
##   -- --probe harder_probe   ARENAS=courtyard,lake,...   SEEDS=1-9 (1-5 at a piece of furniture, the others from any free
##   place in any direction)   SMASH=0 (party.smash off: as it was)   J=110.4 (the Bolt's momentum)   TRACE=1
## One JSON line a throw ("THROW {...}").
const MAPS := "courtyard,library,lake,graveyard,bell_market,alchemy_lab,greenhouse"
const GAPS := [1.6, 2.4, 3.2, 1.9, 2.8]

var _step_us := 0
var _worst := 0
var _what := []
var _was := []
var _last := 0


class Say:
	func check(ok: bool, what: String) -> void:
		if not ok:
			print("   NOT ", what)


static func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _ready() -> void:
	t = Say.new()
	process_physics_priority = -1000
	_run.call_deferred()


func _physics_process(_dt: float) -> void:
	var now := Time.get_ticks_usec()
	var here := _counts()
	if now - _last > _worst:
		_worst = now - _last
		_what = []
		for i in here.size():
			_what.append(here[i] - _was[i] if _was.size() > i else 0)
	_was = here
	_last = now


## [wounds, voxels they took, pieces lying about, props gone, hits]: what the worst step had more of than the one before.
func _counts() -> Array:
	var m := DuelMatch.current
	if not is_instance_valid(m) or not is_instance_valid(m.court) or not is_instance_valid(m.court.knock):
		return []
	var k: Knockback = m.court.knock
	var log: Array = k.crash.log if "crash" in k and k.crash != null else []
	var vox := 0
	for w: Dictionary in log:
		vox += int(w.took)
	return [log.size(), vox, Breakable.pieces.size(), get_tree().get_node_count_in_group(&"ord_furniture_debris"), k.hits.size()]


func _run() -> void:
	if _env("SMASH", "1") == "0" and Tuning.keys().has("party.smash"):
		(Tuning.value("party.smash") as Dictionary)["on"] = false
	var span := _env("SEEDS", "1-9").split("-")
	for arena: String in _env("ARENAS", MAPS).split(","):
		for sd in range(int(span[0]), int(span[-1]) + 1):
			await _one(arena, sd)
	get_tree().quit()


static func _count(f: Fighter) -> Dictionary:
	var s := {"hp": 0.0, "vital": f.torso.hp + f.head.hp, "vox": 0, "cloth": 0}
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			s.hp += p.hp
			s.vox += 0 if p.severed or p.missing else p.alive_count
	for c: ClothSurface in ClothLayer.surfaces_of(f):
		for i in c.n:
			s.cloth += int(c.px[i * 4] & ClothSurface.GONE)
	return s


func _free(f: Fighter, at: Vector3) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 1.7, 0.8)
	ask.shape = box
	ask.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	ask.transform.origin = at + Vector3.UP * 1.05
	var space := f.get_world_3d().direct_space_state
	if not space.intersect_shape(ask, 1).is_empty():
		return false
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.DOWN * 0.5, VoxelPart.LAYER_WORLD))
	return not down.is_empty() and absf(down.position.y) < 0.12


func _one(arena: String, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([arena, sd])
	seed(hash([arena, sd, "world"]))
	var m := await _room({"arena": arena, "seed": sd})
	m.court.get_node("PartyRules").set_physics_process(false)
	var knock: Knockback = m.court.knock
	var f := m.wizard(1).f
	var row := {"arena": arena, "seed": sd}
	var stand := Vector3.INF
	var aim := Vector3.INF
	if sd <= 5:
		var all := Breakable.all.filter(func(b): return m.court.is_ancestor_of(b) and b.is_in_group(&"party_furniture"))
		var gap: float = GAPS[(sd - 1) % 5]
		for k in 60:
			var prop: Breakable = all[rng.randi() % all.size()]
			var front := prop.global_basis.z.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5) if k < 30 else rng.randf_range(-PI, PI))
			var at := prop.global_position + front * gap
			at.y = 0.0
			if _free(f, at) and _open(f, at, prop):
				stand = at
				aim = prop.global_position
				row.at = prop.model
				row.gap = gap
				break
	if stand == Vector3.INF:
		for k in 400:
			var w := m.court.ward
			var at := Vector3(rng.randf_range(w.x0, w.x1), 0, rng.randf_range(w.z0, w.z1))
			if w.inside(at + Vector3.UP, 0.9) and _free(f, at):
				stand = at
				break
		row.at = "any"
		aim = stand + Vector3.FORWARD.rotated(Vector3.UP, rng.randf_range(-PI, PI)) * 5.0
	var way := (aim - stand).slide(Vector3.UP).normalized()
	f.teleport(stand)
	var face := atan2(-way.x, -way.z) + rng.randf_range(-0.8, 0.8)
	m.cams[1].yaw = face
	m.wizard(1).face_yaw = face
	await Kit.steps(self, 50)
	var part: VoxelPart = f.by_name[["torso", "torso", "head", "shinL", "torso", "shinR", "torso", "forearmR", "torso"][(sd - 1) % 9]]
	var s0 := _count(f)
	for go in 3:   # (a Bolt that flew by a shin: again, at the trunk)
		var at_ := part.global_position
		SpellPhysics.bolt({"school": "telekinesis", "caster": m.wizard(0).f, "from": at_ - way * (1.2 - 0.3 * go), "to": at_, "size": 2, "charge": 2.5, "J": float(_env("J", "110.4")), "speed": 18.0, "cast": 810000 + sd * 10 + go})
		for i in 60:
			await Kit.steps(self, 1)
			if not knock.grips.is_empty():
				break
		if not knock.grips.is_empty() or f.state != "stand":
			break
		part = f.torso
	if knock.grips.is_empty() or not knock.grips[0].has("thrower"):
		row.fail = "no grip"
		row.why = [f.state, String(part.part_name), knock.record.slice(-1).map(func(r): return [r.get("P"), r.get("tier"), r.get("school"), r.get("held")])]
		print("THROW ", JSON.stringify(row))
		await Kit.close(self, m)
		return
	var s1 := _count(f)
	var known := Breakable.pieces.duplicate()
	var whole := Breakable.all.filter(func(b): return m.court.is_ancestor_of(b) and not b.broken)
	await Kit.steps(self, 8)
	var client := Commands.new()
	client.aim(atan2(way.x, way.z), rng.randf_range(-0.05, 0.15))
	Commands.new().apply(m, client.sample(m.round_i), 0)
	var born := {}
	var last := Knockback.com(f)
	var free_at := -1
	var fast := 0.0
	var before := 0.0
	row.contact = 0.0
	row.stood = -1
	row.out = 0
	row.through = 0
	var from := Vector3.ZERO
	var far := 0.0
	for i in 900:
		await Kit.steps(self, 1)
		if not f.is_inside_tree():
			row.gone = true
			break
		var c := Knockback.com(f)
		var v := Knockback.com_velocity(f).length()
		if free_at < 0 and knock.grips.is_empty():
			free_at = i
			from = c
			_worst = 0
		if free_at >= 0:
			fast = maxf(fast, v)
			far = maxf(far, (c - from).slide(Vector3.UP).length())
			if row.contact == 0.0 and _hits(knock, f).size() > 0:
				row.contact = snappedf(_hits(knock, f)[0].speed if _hits(knock, f)[0].has("speed") else before, 0.01)
			before = v
			if _env("TRACE", "") != "" and i - free_at < 640 and (i - free_at) % 6 == 0:
				print("   T ", i - free_at, " com ", c.snappedf(0.01), " v ", Knockback.com_velocity(f).snappedf(0.1), " ", f.state, " rise ", snappedf(f.rise_t, 0.01), " up ", snappedf(f.torso.global_basis.y.y, 0.01), " dt ", snappedf(f.down_timer, 0.01), " hits ", _hits(knock, f).size())
		if _env("TRACE", "") != "" and i % 2 == 0:
			for n: String in ["thighL", "shinL", "thighR", "shinR"]:
				var q: VoxelPart = f.by_name[n]
				var now := [q.fracture, q.hanging, snappedf(q.hp, 5.0)]
				if q.get_meta("was", []) != now:
					q.set_meta("was", now)
					print("   L ", i, " free ", free_at, " ", n, " ", now, " ", snappedf(q.function(), 0.01), " ", f.state)
		if _env("TRACE", "") != "" and free_at >= 0 and i - free_at in [250, 300, 360] and f.state != "stand":
			_held(f)
		var ask := PhysicsRayQueryParameters3D.create(last, c, VoxelPart.LAYER_WORLD)
		var hit := f.get_world_3d().direct_space_state.intersect_ray(ask) if c.distance_to(last) > 0.001 else {}
		if not hit.is_empty() and not hit.collider is AcademyWard:
			row.through += 1
		last = c
		if not m.court.ward.inside(c, -0.15) or c.y < f.ground_level - 0.6:
			row.out += 1
		for p: Variant in Breakable.pieces:
			if is_instance_valid(p) and not known.has(p) and not born.has(p):
				born[p] = (p as Node3D).global_position
		if i == free_at + 150:
			row.worst_ms = snappedf(_worst / 1000.0, 0.1)
			row.worst_in = _what
		if not f.alive or free_at >= 0 and i > free_at + 90 and f.state == "stand":
			row.stood = i - free_at
			row.helpless = snappedf((i + 8) / 120.0, 0.01)
			break
	await Kit.steps(self, 60)
	var flown := []
	for p: Variant in born:
		if is_instance_valid(p) and (p as Node).is_in_group(&"ord_furniture_debris"):
			flown.append(((p as Node3D).global_position - (born[p] as Vector3)).slide(Vector3.UP).length())
	flown.sort()
	var s2 := _count(f)
	row.merge({"mps": snappedf(fast, 0.01), "far": snappedf(far, 0.1), "n": _hits(knock, f).size(), "hits": _hits(knock, f).map(func(h): return [h.what.model if is_instance_valid(h.what) and h.what is Breakable else ("gone" if not is_instance_valid(h.what) else String(h.what.name)), snappedf(h.get("speed", 0.0), 0.1), snappedf(h.J, 1.0), h.get("broken", h.get("slam", false))]),
		"broke": whole.filter(func(b): return not is_instance_valid(b) or b.broken).size(), "pieces": flown.size(),
		"piece_med": snappedf(flown[flown.size() / 2], 0.01) if not flown.is_empty() else 0.0, "piece_max": snappedf(flown[-1], 0.01) if not flown.is_empty() else 0.0,
		"vox": s1.vox - s2.vox, "cloth": s2.cloth - s1.cloth, "hp": snappedf(s1.hp - s2.hp, 0.1), "vital": snappedf(s1.vital - s2.vital, 0.1), "bolt_vox": s0.vox - s1.vox, "alive": f.alive, "state": f.state,
		"severed": f.parts.filter(func(p): return is_instance_valid(p) and p.severed).size(), "inside": _inside(f)})
	print("THROW ", JSON.stringify(row))
	await Kit.close(self, m)


## What he flew into, each thing once, the floor apart.
static func _hits(knock: Knockback, f: Fighter) -> Array:
	var out := []
	var seen := {}
	for h: Dictionary in knock.hits:
		if h.get("f") != f or not (h.get("slam", false) or h.get("prop", false)):
			continue
		var id: int = h.id if h.has("id") else ((h.what as Object).get_instance_id() if is_instance_valid(h.what) else 0)
		if seen.has(id) or is_instance_valid(h.what) and h.what is Breakable and h.what.family == "tile" or h.get("floor", false):
			continue
		seen[id] = true
		out.append(h)
	return out


## Nothing stands between the place and the piece.
func _open(f: Fighter, at: Vector3, prop: Breakable) -> bool:
	for y: float in [0.5, 1.2]:
		var ask := PhysicsRayQueryParameters3D.create(at + Vector3.UP * y, prop.global_position + Vector3.UP * y, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
		var hit := f.get_world_3d().direct_space_state.intersect_ray(ask)
		if not hit.is_empty() and hit.collider != prop:
			return false
	return true


## His trunk or head standing in something solid at the end.
static func _inside(f: Fighter) -> int:
	if not f.is_inside_tree():
		return 0
	var n := 0
	for p: VoxelPart in [f.torso, f.head]:
		var ask := PhysicsPointQueryParameters3D.new()
		ask.position = p.global_position
		ask.collision_mask = VoxelPart.LAYER_WORLD
		n += f.get_world_3d().direct_space_state.intersect_point(ask, 1).size()
	return n


## What touches a man who does not get up, part by part (TRACE).
func _held(f: Fighter) -> void:
	for q: VoxelPart in f.parts:
		if not is_instance_valid(q) or q.severed:
			continue
		var st := PhysicsServer3D.body_get_direct_state(q.get_rid())
		var by := []
		for i in st.get_contact_count():
			var o := st.get_contact_collider_object(i)
			if o != null and not (o is VoxelPart and o in f.parts):
				by.append([o.name, o.model if o is Breakable else o.get_class(), o.get_parent().name, st.get_contact_local_normal(i).snappedf(0.1), st.get_contact_collider_position(i).snappedf(0.01)])
		print("   H ", q.part_name, " at ", q.global_position.snappedf(0.01), " up ", snappedf(q.global_basis.y.y, 0.01), " by ", by)
	print("   H legs ", f.leg_func("L"), " ", f.leg_func("R"), " injury ", f.injury, " stall ", f.rise_stall, " ground ", f.ground_level)
