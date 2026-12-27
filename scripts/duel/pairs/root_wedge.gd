extends "res://scripts/duel/pairs/seedstone.gd"
## Life then Earth. A pod has to find physical stone, survive a readable
## delay and still be on that same support. Everything beyond its single
## block belongs to the ordinary support graph, not a second area attack.
const Art := preload("res://scripts/duel/pairs/root_wedge_art.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
var pods := []
var catches := []
var _reserved := false
var _delay := 0.0
var _rune_host := {}
var _controlled := {}
var _risen := false
var _grip_point := Vector3.INF


func start() -> void:
	_delay = Tuning.f("combo.life_earth.pry_s")
	super()


func busy() -> bool:
	return super() or not pods.is_empty() or not catches.is_empty() or _risen


func _stone(b: Breakable) -> bool:
	if not is_instance_valid(b) or b.broken or b.collision_layer == 0 or not b.carrying \
			or b.is_queued_for_deletion() or b.has_meta(&"awake_wall") or not court.is_ancestor_of(b):
		return false
	if b.kind not in Stock.ROCK:
		return false
	if b.masonry:
		if not is_instance_valid(b.structure) or b.node < 0 or b.structure.state[b.node] != Structure.SLEEP:
			return false
		return b.family in Stock.BLOCK or b.family == "statue" or (spec.form == "nova" and b.family == "tile")
	return b.model.contains("wall") or b.model.contains("column") or b.model.contains("statue") or b.model.contains("arch")


## Only the first visible surface counts. No scanning behind walls.
func _face(from: Vector3, to: Vector3) -> Dictionary:
	if from.distance_to(to) < 0.03:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from, to, MASK)
	var found := get_world_3d().direct_space_state.intersect_ray(q)
	if found.is_empty():
		return {}
	var b := SolidPieces.breakable_of(found.collider)
	if not _stone(b):
		return {}
	return {"b": b, "at": found.position, "n": found.normal}


func _aimed() -> Dictionary:
	return _face(ev.tip, ev.lock_point + ev.tip.direction_to(ev.lock_point) * 0.23)


func _plant(at: Vector3, normal: Vector3, host: Breakable = null) -> void:
	if not at.is_finite() or pods.size() >= int(cfg.cap):
		return
	var n := normal.normalized() if not normal.is_zero_approx() else UP
	var pry := not _reserved and _stone(host)
	var foot := ground(at + n * 0.21, 4.6)
	if not pry and not foot.is_finite():
		return
	if not pry:
		at = foot
		n = UP
		host = null
	else:
		_reserved = true
		note("wedged", host)
		cue("wood_groan", at)
	var bud := {"at": at, "normal": n, "b": host, "pry": pry, "born": age,
		"foot": foot, "ready": age + _delay}
	pods.append(bud)
	note("seeded", at)
	cue("root_creep", at)


func _pod_on(face: Dictionary) -> void:
	if not face.is_empty():
		_plant(face.at, face.n, face.b)


func meet(hit: Dictionary, dir: Vector3, k: float) -> void:
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		if knock(f, hit.part, hit.at, dir, k):
			_plant(hit.at, UP)
		return
	var n: Vector3 = hit.get("n", hit.get("normal", UP))
	var b := SolidPieces.breakable_of(hit.get("collider"))
	_plant(hit.at, n, b)


func burst() -> void:
	# Three short cracks race over the floor. The first surface in
	# each lane determines its bed. Only one can lever out masonry.
	flash(feet_point(), flat_aim(), float(cfg.burst_m), true)
	var a := source.torso.global_position
	for side: float in [0.0, -1.0, 1.0]:
		var d := flat_aim().rotated(UP, side * deg_to_rad(float(cfg.burst_deg) * 0.66))
		var end := a + d * float(cfg.burst_m)
		var face := _face(a, end)
		var reach := a.distance_to(face.at) if not face.is_empty() else float(cfg.burst_m)
		var target := {}
		for q: Array in near(a, reach):
			var f: Fighter = q[0]
			if not eligible(f) or struck.has(f.get_instance_id()):
				continue
			var p: VoxelPart = q[2]
			var way := (p.global_position - a).slide(UP).normalized()
			if way.dot(d) >= cos(deg_to_rad(float(cfg.burst_deg) * 0.41)) and q[1] < reach:
				reach = q[1]
				target = {"fighter": f, "part": p, "at": p.global_position}
		if not target.is_empty():
			meet(target, d, 0.87)
		elif not face.is_empty():
			_pod_on(face)
		elif sees(a, end):
			_plant(end, UP)


func wall() -> void:
	super()
	var face := _aimed()
	if not face.is_empty():
		_pod_on(face)
		if posts.is_empty():
			var base := ground(face.at + (face.n as Vector3) * 0.29, 4.5)
			if base.is_finite():
				posts.append(base)


func nova() -> void:
	var centre := feet_point()
	flash(centre, flat_aim(), float(cfg.ring_m))
	for q: Array in near(centre + UP * 0.68, float(cfg.ring_m)):
		var p: VoxelPart = q[2]
		if knock(q[0], p, p.global_position, (p.global_position - centre).slide(UP), 0.79):
			_plant(p.global_position, UP)
	# One removable flagstone, never the arena bedrock.
	for foot: Vector3 in ring(9, float(cfg.ring_m) * 0.58):
		if _reserved:
			break
		var face := _face(foot + UP * 0.27, foot - UP * 0.28)
		if not face.is_empty() and face.b.family == "tile":
			_pod_on(face)


func rune() -> void:
	_rune_host = _aimed()
	if _rune_host.is_empty():
		super()
		return
	var foot := ground(_rune_host.at + (_rune_host.n as Vector3) * 0.26, 5.0)
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", _rune_host.at)


func crossing(f: Fighter, foot: Vector3, rune_: bool) -> void:
	var p := ankle(f, foot)
	if p == null or not knock(f, p, p.global_position, flat_aim() + UP * 0.14, 0.89):
		return
	if rune_ and not _rune_host.is_empty() and is_instance_valid(_rune_host.b):
		_pod_on(_rune_host)
	else:
		_plant(foot, UP)


func raise() -> void:
	var face := _aimed()
	var centre := spot_ahead()
	if not face.is_empty():
		centre = ground(face.at + (face.n as Vector3) * 0.28, 5.0)
	elif centre.is_finite():
		# Climb only a visible post within reach of the cast foot.
		for i in 8:
			var d := flat_aim().rotated(UP, TAU * i / 8.0)
			var a := centre + UP * 0.72
			face = _face(a, a + d * float(cfg.climb_m))
			if not face.is_empty():
				break
	_pod_on(face)
	if centre.is_finite() and sees(ev.tip, centre + UP * 0.45):
		_grip_point = centre
		_risen = true
		cue("chunk_rise", centre)


func _uproot() -> void:
	_risen = false
	var at := _grip_point
	flash(at, flat_aim(), float(cfg.raise_m))
	for q: Array in near(at + UP * 0.67, float(cfg.raise_m)):
		var p: VoxelPart = q[2]
		if knock(q[0], p, p.global_position, (p.global_position - at).slide(UP) + UP * 0.21, 0.9):
			_plant(p.global_position, UP)
	if pods.is_empty():
		_plant(at, UP)


func _open(bud: Dictionary) -> void:
	pods.erase(bud)
	var at: Vector3 = bud.at
	if bud.pry:
		if not is_instance_valid(bud.b) or not _stone(bud.b):
			note("vacant", at)
			return
		var b: Breakable = bud.b
		var pull := (bud.normal as Vector3).slide(UP).normalized()
		if pull.is_zero_approx():
			pull = flat_aim()
		# This is the map's ordinary collapse path, including toppling
		# shafts, Structure.lost and the per-tick rubble burst cap.
		b.collapse(at, pull, float(cfg.breach_J))
		note("breach", at)
		cue("stone_burst", at)
	splash(at, bud.normal + UP * 0.5, 16, 2.13, 0.073, Bloom.SHELL, 0.06)
	cue("root_burst", at)
	var foot: Vector3 = bud.foot
	if not foot.is_finite():
		return
	home.scar.mark(foot, 0.43, "soil")
	for f: Fighter in others():
		if not eligible(f) or _controlled.has(f.get_instance_id()) or f.in_air() or flat_gap(f, foot) > float(cfg.shock_m):
			continue
		var limb := ankle(f, foot)
		if not is_instance_valid(limb) or not sees(foot + UP * 0.2, limb.global_position):
			continue
		if not struck.has(f.get_instance_id()) and not knock(f, limb, limb.global_position, flat_aim(), 0.72):
			continue
		if Fire.is_burning(f) or (f is Creature and (home.room.yields(f) <= 0.0 or (f as Creature).reactor().guarded())):
			continue
		var span := float(cfg.hold_s) * float(home.room.dazes(f))
		var g := hold(f, foot, span, {"limbs": [limb], "colors": Bloom.STEM, "turns": 1.94, "width_m": 0.052, "emit": 0.16})
		if is_instance_valid(g):
			_controlled[f.get_instance_id()] = true
			catches.append(g)
			note("gripped", f)
			cue("root_grab", foot)


func flame(at: Vector3, r: float) -> void:
	super(at, r)
	if _risen and at.distance_to(_grip_point) <= r:
		_risen = false
	for bud: Dictionary in pods.duplicate():
		if at.distance_to(bud.at) <= r + 0.35 or at.distance_to(bud.foot) <= r:
			pods.erase(bud)
			note("scorched", bud.at)
			cue("root_snap", bud.at)
	for g: Grip in catches:
		if is_instance_valid(g) and not g.done and is_instance_valid(g.f) and (at.distance_to(g.anchor) <= r or brushes(g.f, at, r) != null):
			g.release("burned")


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for g: Grip in catches:
		if not is_instance_valid(g) or g.done or not is_instance_valid(g.f):
			continue
		var d := Geometry3D.get_closest_points_between_segments(a, b, g.anchor, g.f.torso.global_position)
		if d[0].distance_to(d[1]) <= r + 0.11:
			g.release("cut")
			note("cut")


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if _risen and age >= float(cfg.windup_s):
		_uproot()
	for bud: Dictionary in pods.duplicate():
		if age >= float(bud.ready):
			_open(bud)
	catches = catches.filter(func(g): return is_instance_valid(g) and not g.done)


func retire() -> void:
	super()
	_risen = false
	pods.clear()
	for g: Grip in catches:
		if is_instance_valid(g) and not g.done:
			g.release("gone")
	catches.clear()


func hazard(at: Vector3) -> Vector3:
	for bud: Dictionary in pods:
		if (bud.foot as Vector3).is_finite() and near_flat(bud.foot, at, float(cfg.shock_m)):
			return bud.foot
	return super(at)


func paint(out: Array) -> void:
	super(out)
	Art.paint(self, out)
