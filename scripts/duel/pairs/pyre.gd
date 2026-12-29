extends "res://scripts/duel/pairs/ember_bones.gd"
## A real bone buys one walking fuse. Bare ground receives a fire splash.
## Each hot splinter travels its own short, swept, gravity-driven path.
var shards := []
var flakes := {}


func release_look() -> Dictionary:
	return {"chunks":Bones.HOT, "sparks":[Bones.EYE, Hands.IVORY], "light":Bones.HOT[1], "n":12}


func bolt() -> void:
	var p := throw_body("fire", budget, _land, Bones.ball, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.can_sever = false
		p.hits = p.bounces + 1
	cue("wildfire_catch", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var warm := not p.has_meta(&"pyre_damp")
	if hit.get("fighter") != null:
		strike_bone(hit.fighter, hit.part, hit.at, hit.dir, warm)
	var at: Vector3 = hit.at + hit.normal * 0.095
	pulse(at, 1.05, warm)
	if warm:
		awaken(at)


func burst() -> void:
	var at := source.torso.global_position
	pulse(at, float(cfg.burst_m), true, true)
	awaken(at + flat_aim() * 1.72, 2.28)


func nova() -> void:
	var at := feet_point()
	pulse(at + UP * 0.76, float(cfg.nova_m), true)
	awaken(at, float(cfg.nova_m))


func raise() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		return
	pulse(at + UP * 0.59, float(cfg.raise_m), true)
	awaken(at, float(cfg.bone_m), true)


func encounter(body: Walker, f: Fighter, p: VoxelPart, at: Vector3) -> void:
	var origin := body.global_position + UP * body.full.y * 0.57
	var d := origin.direction_to(at)
	if warded(f, d, at, "fire"):
		body.fall("ward")
		return
	if not body.lit:
		strike_bone(f, p, at, d, false, 0.23, true)
		body.fall("dry")
		return
	# Retire the real collider before tracing outward debris.
	body.fall("detonated")
	var n := int(cfg.shard_n)
	# The aimed chip already owns angle zero. Space the rest around it
	# without repeating the forward shot at a full revolution.
	var forward := d.slide(UP).normalized()
	if forward.is_zero_approx():
		forward = Vector3.RIGHT
	for i in n:
		var v := d if i == 0 else forward.rotated(UP, TAU * i / n) + UP * (0.08 + 0.19 * sin(i * 2.6))
		shards.append({"at":origin, "v":v.normalized() * float(cfg.shard_mps), "born":age, "hot":true, "phase":i})
	cue("stone_burst", origin)
	note("scattered", n)


func _fly(dt: float) -> void:
	for e: Dictionary in shards.duplicate():
		if age - float(e.born) > float(cfg.shard_s):
			shards.erase(e)
			continue
		e.v += Vector3.DOWN * 9.81 * dt
		var a: Vector3 = e.at
		var next: Vector3 = a + e.v * dt
		var hit := SpellPhysics.beam_contact(a, next, source)
		if hit.is_empty() or a.distance_to(hit.at) > a.distance_to(next) + 0.005:
			e.at = next
			continue
		shards.erase(e)
		var f: Fighter = hit.get("fighter")
		if is_instance_valid(f):
			if hit.get("ward", false):
				warded(f, e.v.normalized(), hit.at, spec.subject)
				continue
			var id := f.get_instance_id()
			var count := int(flakes.get(id, 0))
			if count < int(cfg.shard_cap) and strike_bone(f, hit.part, hit.at, e.v, e.hot, float(cfg.shard_k), true, _chip(e.hot)):
				flakes[id] = count + 1
				note("splinter", f)
		splash(hit.at, UP, 3, 1.25, 0.046, [Hands.IVORY, Bones.HOT[1] if e.hot else Hands.JOINT])


## Ivory point, split marrow and a coal still visible in the broken end.
## Only the original strike carries heat. Loose bone can be raised again.
func _chip(hot: bool) -> Dictionary:
	var cells := []
	for i in 7:
		var off := Vector3(0.002 * sin(i * 1.4), 0, -0.075 + 0.021 * i)
		var edge := 0.026 if i < 2 else 0.032
		cells.append(VoxelShape.cube(off, edge, Hands.BONE if i in [1, 4] else Hands.IVORY, 0.36))
	# Paired bone knobs around scorched marrow, legible even in profile.
	for sign_y in [-1.0, 1.0]:
		var joint := Vector3(0.006 * float(sign_y), 0.022 * float(sign_y), 0.059)
		cells.append(VoxelShape.cube(joint, 0.036, Hands.BONE, 0.25))
		cells.append(VoxelShape.cube(joint + Vector3.BACK * 0.011, 0.034, Hands.IVORY, 0.44))
		cells.append(VoxelShape.cube(joint + Vector3(0, 0.004 * float(sign_y), 0.021), 0.017, Color("fff9de"), 0.49))
	cells.append(VoxelShape.cube(Vector3.BACK * 0.065, 0.023, Bones.SOOT, 0.02))
	cells.append(VoxelShape.cube(Vector3.BACK * 0.077, 0.017, Bones.HOT[2] if hot else Hands.JOINT, 1.5 if hot else 0.1))
	return {"mat":"bone_splinter", "school":"necromancy", "cls":"bone", "form":spec.form, "cast":cast_id,
		"caster":source, "size_m":0.176, "thick_m":0.052, "mass_kg":0.105, "cubes":cells}


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if school == "life":
		shards = shards.filter(func(e): return at.distance_to(e.at) > r)


func water(at: Vector3, r: float) -> void:
	super(at, r)
	for e: Dictionary in shards:
		if at.distance_to(e.at) <= r:
			e.hot = false
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.has_meta(&"pyre_damp") or at.distance_to(p.pos) > r + p.radius:
			continue
		p.set_meta(&"pyre_damp", true)
		var side := p.vel.normalized().cross(UP)
		var sign_ := 1.0 if (p.pos - at).dot(side) >= 0.0 else -1.0
		p.vel = (p.vel.normalized() + side * float(cfg.water_turn) * sign_).normalized() * p.vel.length() * 0.73
		note("deflected")
		cue("steam_hiss", p.pos)


func work(dt: float) -> void:
	if retired:
		return
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var at: Vector3 = trap.at
			trap.clear()
			pulse(at + UP * 0.54, float(cfg.rune_m) + 0.36, not fire_out)
			awaken(at)
	step_bones(dt)
	if not shards.is_empty():
		_fly(dt)


func busy() -> bool:
	return super() or not shards.is_empty()


func retire() -> void:
	super()
	shards.clear()


func paint(out: Array) -> void:
	super(out)
	for e: Dictionary in shards:
		var d: Vector3 = e.v.normalized()
		var twist := d.cross(UP).rotated(d, age * 16.0 + float(e.phase))
		for i in 4:
			var tip: Vector3 = e.at - d * (i * 0.061) + twist * (0.038 * sin(i * 1.2))
			out.append(VoxelShape.cube(tip, 0.106 - i * 0.012, Hands.IVORY if i < 3 else Hands.JOINT, 0.48))
			if e.hot:
				out.append(VoxelShape.cube(tip - d * 0.16 + UP * 0.071, 0.108 - i * 0.011, Bones.HOT[i], 1.27))
