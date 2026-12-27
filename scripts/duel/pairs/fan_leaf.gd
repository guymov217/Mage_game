extends "res://scripts/duel/pairs/seed_bed.gd"
## The pod hits once. A living fan keeps moving light matter after
## the blow, without holding anyone or reapplying the opening shove.
const Air := preload("res://scripts/duel/pairs/fan_air.gd")
const Art := preload("res://scripts/duel/pairs/fan_leaf_art.gd")
var air := Air.new()
var leaves := []
var serial := 0
var beat := 0.0
var coat_reply := {}
var next_voice := 0.0


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.LEAVES, "sparks":[Art.MINT, Art.WIND], "light":Art.MINT, "n":11}


func _pod(f: Fighter, part: VoxelPart, dir: Vector3, at: Vector3) -> bool:
	if not eligible(f) or Suture.friendly(self, f):
		return false
	if not impact(f, part, at, dir, Art.mark(), false):
		return false
	splash(at, UP, 7, 1.55, 0.055, Art.LEAVES, 0.45)
	note("pod", f)
	return true


func _fan(at: Vector3, d: Vector3, form: String, scale_k := 1.0, delay := 0.0) -> void:
	if not at.is_finite() or leaves.size() >= int(cfg.palm_n):
		return
	if form == "lash":
		for old: Dictionary in leaves:
			if (old.at as Vector3).distance_to(at) < 1.05:
				return
	var direction := d.slide(UP).normalized()
	if direction.is_zero_approx():
		direction = flat_aim()
	var tall := float(cfg.tree_height_m if form == "palm" else cfg.fan_height_m) * scale_k
	var span := float(cfg.fan_s) if form != "cape" else spec.duration_s
	var eye := at + UP * tall
	if form != "cape" and not sees(at + UP * 0.06, eye):
		return
	serial += 1
	leaves.append({"at":at, "eye":eye, "dir":direction, "kind":form, "arm":age + delay, "born":age, "end":age + delay + span,
		"n":serial, "paths":[], "reach":float(cfg.breeze_m) * scale_k, "k":scale_k})
	note("planted", at)
	if age >= next_voice:
		next_voice = age + 0.31
		cue("root_creep", at)


func _first(at: Vector3, radius: float, dir: Vector3) -> void:
	for item: Array in near(at, radius):
		var p: VoxelPart = item[2]
		_pod(item[0], p, dir, p.global_position)


func bolt() -> void:
	fly("life", _land, Art.ball)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if p.has_meta(&"scorched"):
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f) and not Suture.friendly(self, f):
		if not _pod(f, hit.part, hit.dir, hit.at):
			return
	var a: Vector3 = hit.at + hit.normal * 0.14
	var r := float(cfg.throw_m) * (1.0 + Tuning.f("spell.payload_push_blast") * Tuning.f("combo.payload_share") * clampf(spec.power, 0.0, 1.3))
	_first(a, r, hit.dir)
	_fan(ground(a), hit.dir, "palmlet")


func burst() -> void:
	var a := feet_point()
	var half := deg_to_rad(43.0)
	for item: Array in near(a + UP * 0.89, float(cfg.burst_m)):
		var p: VoxelPart = item[2]
		var dir := (p.global_position - a).slide(UP).normalized()
		if dir.dot(flat_aim()) >= cos(half):
			_pod(item[0], p, dir, p.global_position)
	for i in 5:
		var dir := flat_aim().rotated(UP, lerpf(-half, half, float(i) / 4))
		var foot := ground(a + dir * 1.58)
		if foot.is_finite() and sees(a + UP * 0.78, foot + UP * 0.78):
			_fan(foot, dir, "fan", 0.71)


func nova() -> void:
	var a := feet_point()
	for item: Array in near(a + UP * 0.86, float(cfg.nova_m)):
		var p: VoxelPart = item[2]
		_pod(item[0], p, a.direction_to(p.global_position).slide(UP), p.global_position)
	for foot: Vector3 in ring(8, 0.87, a):
		_fan(foot, foot - a, "ring", 0.85)


func _lash(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < beat_at:
		return
	beat_at = age + float(cfg.beat_s)
	var end: Vector3 = jet.to
	var a: Vector3 = jet.from
	var dir: Vector3 = jet.dir
	var target: Fighter = jet.hit.get("fighter")
	if is_instance_valid(target):
		_pod(target, jet.hit.part, dir, end)
		if blocked.has(target.get_instance_id()):
			end -= dir * 0.74
	var side := dir.cross(UP).normalized()
	var n := ceili((end - a).slide(UP).length() / 1.43)
	for i in n:
		var p := a.lerp(end, float(i + 1) / n) - dir * 0.12
		var foot := ground(p, 2.75)
		if foot.is_finite() and sees(p, foot + UP * 0.15):
			_fan(foot, side * (1.0 if i % 2 == 0 else -1.0), "lash", 0.7)


func wall() -> void:
	for p: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		_fan(p, flat_aim(), "hedge", 1.0, float(cfg.arm_s))


func raise() -> void:
	_fan(spot_ahead(), flat_aim(), "palm", 1.08, float(cfg.arm_s))


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_reply)
	_fan(source.torso.global_position, flat_aim(), "cape", 0.83)
	_cape()


func _reply(h: HitEvent, _part: VoxelPart) -> void:
	coat_reply = coat_hit(h, source.torso.global_position)
	coat = 0.0
	note("shed")


func _cape() -> void:
	if not coat_reply.is_empty():
		var a: Vector3 = coat_reply.at
		for item: Array in near(a, float(cfg.reply_m)):
			var f: Fighter = item[0]
			if coat_from(f, coat_reply):
				var p: VoxelPart = item[2]
				_pod(f, p, a.direction_to(p.global_position), p.global_position)
				break
		coat_reply = {}
	if not is_instance_valid(source) or not source.alive:
		coat = 0.0
	for q: Dictionary in leaves.duplicate():
		if q.kind != "cape":
			continue
		if coat <= 0.0:
			leaves.erase(q)
			continue
		var body: VoxelPart = source.torso
		var d := body.global_basis.z.slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		q.dir = d
		q.at = body.global_position - d * 0.29 - UP * 0.29
		q.eye = body.global_position - d * 0.18 + UP * 0.17


func _standing() -> void:
	if age < scan_at:
		return
	scan_at = age + float(cfg.scan_s)
	var f := intruder()
	if f != null:
		var p := leg(f)
		if _pod(f, p, flat_aim(), p.global_position):
			_fan(trap.at, flat_aim(), "trap")
			beat = age
		trap = {}
	if spec.form not in ["wall", "raise"]:
		return
	for q: Dictionary in leaves:
		if age < q.arm:
			continue
		_first(q.at + UP * 0.92, float(cfg.raise_m if q.kind == "palm" else cfg.gate_m), q.dir)


func work(dt: float) -> void:
	if retired:
		return
	help_in_flight(_land)
	if held >= 0.0:
		_lash(dt)
	if spec.form == "imbue":
		_cape()
	leaves = leaves.filter(func(q): return age < q.end)
	_standing()
	var turn := age >= beat
	if turn:
		beat = age + float(cfg.haze_s)
	air.fan(self, dt, turn)
	if turn and is_instance_valid(vox):
		_wind_lines()


## Visibility rays run on the physics clock, never in a draw call.
func _wind_lines() -> void:
	for q: Dictionary in leaves:
		q.paths.clear()
		if age < q.arm:
			continue
		for i in range(-1, 2):
			var d := (q.dir as Vector3).rotated(UP, i * deg_to_rad(float(cfg.sector_deg)) * 0.7)
			var a: Vector3 = q.eye
			var b := a + d * float(q.reach)
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK))
			var run := a.distance_to(hit.get("position", b))
			q.paths.append({"dir":d, "offset":(i + 1) / 3.0, "run":run})


func _prune(a: Vector3, b: Vector3, r: float, fire: bool) -> void:
	for q: Dictionary in leaves.duplicate():
		var near := Geometry3D.get_closest_points_between_segments(a, b, q.at, q.eye)
		if near[0].distance_to(near[1]) > r + 0.26 or not sees(near[0], near[1]):
			continue
		leaves.erase(q)
		if q.kind == "cape":
			coat = 0.0
		splash(q.eye, UP, 8, 1.55, 0.065, Art.ASH if fire else Art.LEAVES, 0.44)
		note("burnt" if fire else "cut", q.at)
		cue("wildfire_catch" if fire else "root_snap", q.eye)
	if not trap.is_empty() and Geometry3D.get_closest_point_to_segment(trap.at, a, b).distance_to(trap.at) <= r:
		trap = {}
		note("lost_seed")


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) < r + p.radius:
			p.set_meta(&"scorched", true)
			p.state = SolidPieces.GONE
			splash(p.pos, UP, 6, 1.83, 0.059, Art.ASH, 0.63)
			note("burnt_seed")
	_prune(at, at + UP * 0.02, r, true)


func blade(a: Vector3, b: Vector3, r: float) -> void:
	_prune(a, b if not a.is_equal_approx(b) else b + UP * 0.02, r, false)


func retire() -> void:
	super()
	leaves.clear()
	coat_reply = {}


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for q: Dictionary in leaves:
		if q.kind in ["hedge", "palm"] and near_flat(q.at, at, float(cfg.raise_m if q.kind == "palm" else cfg.gate_m)):
			return q.at
	return Vector3.INF


func busy() -> bool:
	return not leaves.is_empty() or not coat_reply.is_empty()


func paint(out: Array) -> void:
	Art.draw(self, out)


func glows() -> Array:
	if leaves.is_empty():
		return []
	var q: Dictionary = leaves[serial % leaves.size()]
	return [{"at":q.eye, "c":Art.MINT, "e":0.36, "r":1.95}]
