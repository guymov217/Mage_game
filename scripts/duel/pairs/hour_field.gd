extends Node
## Local time belongs to a cast, never to the SceneTree. Its carrier provides
## a fresh list of capsules each tick. Overlap picks the slowest clock, once.
const GROUP := &"pair_hour_fields"
const GRIP := &"hour_grip"
const Growth := preload("res://scripts/duel/pairs/growth.gd")
var cast: Node
var solid: Node
var zones: Array[Dictionary] = []
var _claims := {}                 # one attempt per body, even on escape and re-entry
var _inside := {}
var _moves_bodies := false


func bind(c: Node) -> void:
	cast = c
	solid = c.court.solid
	c.add_child(self)


func clear() -> void:
	zones.clear()
	_moves_bodies = false
	if not is_instance_valid(cast) or cast.retired:
		if is_in_group(GROUP):
			remove_from_group(GROUP)
		_release_all()


func add(a: Vector3, b: Vector3, radius: float, factor: float, remaining: float, projectiles_only := false) -> void:
	if remaining <= 0.0 or radius <= 0.0 or factor >= 1.0 or cast.retired or not a.is_finite() or not b.is_finite():
		return
	if not is_in_group(GROUP):
		add_to_group(GROUP)
	zones.append({"a": a, "b": b, "ball": a == b, "r2": radius * radius, "k": clampf(factor, 0.17, 1.0),
		"left": remaining, "shots": projectiles_only})
	_moves_bodies = _moves_bodies or not projectiles_only


static func _contains(z: Dictionary, at: Vector3) -> bool:
	var mid: Vector3 = z.a if z.ball else Geometry3D.get_closest_point_to_segment(at, z.a, z.b)
	return mid.distance_squared_to(at) <= float(z.r2)


func rate(at: Vector3, projectile := false) -> float:
	var k := 1.0
	for z: Dictionary in zones:
		if (projectile or not z.shots) and _contains(z, at):
			k = minf(k, float(z.k))
	return k


## A small bubble catches even a fast bolt which would have crossed it
## between ticks. The real sweep still sees everything on the shorter path.
func path_rate(a: Vector3, b: Vector3, projectile: bool) -> float:
	if a.is_equal_approx(b):
		return rate(a, projectile)
	var k := 1.0
	for z: Dictionary in zones:
		if (not projectile and z.shots) or float(z.k) >= k:
			continue
		var gap2: float
		if z.ball:
			gap2 = Geometry3D.get_closest_point_to_segment(z.a, a, b).distance_squared_to(z.a)
		else:
			var pair := Geometry3D.get_closest_points_between_segments(a, b, z.a, z.b)
			gap2 = pair[0].distance_squared_to(pair[1])
		if gap2 <= float(z.r2):
			k = float(z.k)
	return k


func step(_dt: float) -> void:
	if zones.is_empty() and is_in_group(GROUP):
		remove_from_group(GROUP)
	if not _moves_bodies or cast.retired:
		_release_all(not cast.retired)
		return
	var active := {}
	for f: Fighter in Growth.bodies():
		if cast.has_method(&"clock_target") and not cast.clock_target(f):
			continue
		if not cast.home.can_hit(f) or DuelDodge.passing(f) or cast.blocked.has(f.get_instance_id()) or Knockback.guarded(f):
			continue
		if f is Creature and int((f as Creature).memory.get("summoner", -1)) == int(cast.source.slot):
			continue
		if f is Creature and (f as Creature).reactor() != null and (f as Creature).reactor().guarded():
			continue
		var id := f.get_instance_id()
		var place := f.torso.global_position
		var k := 1.0
		var left := 0.0
		for z: Dictionary in zones:
			if z.shots or not _contains(z, place):
				continue
			var mid: Vector3 = z.a if z.ball else Geometry3D.get_closest_point_to_segment(place, z.a, z.b)
			if not mid.is_equal_approx(place) and not cast.sees(mid, place):
				continue
			k = minf(k, float(cast.clock_grade(z,place)) if cast.has_method(&"clock_grade") else float(z.k))
			left = maxf(left, float(z.left))
		if k >= 1.0:
			continue
		if not _claims.has(id):
			var span := minf(left, 1.45) * clampf(float(cast.home.room.dazes(f)), 0.0, 1.0)
			_claims[id] = -1.0
			if not f.has_meta(GRIP) and RuneTrap.claim_control(f, span):
				_claims[id] = float(cast.age) + span
				cast.note("time_slow", f)
		if float(cast.age) >= float(_claims[id]) or (f.has_meta(GRIP) and f.get_meta(GRIP) != self):
			continue
		active[id] = true
		if _inside.has(id):
			var prior: Dictionary = _inside[id]
			var momentum: Vector3 = prior.carry
			if _held(f):
				prior.carry = Vector3.ZERO
			elif not momentum.is_zero_approx() and float(cast.age) - float(prior.get("start", 0.0)) > 0.042:
				# A lost push cannot be re-created by running in that direction later.
				var along := maxf(0.0, f.torso.linear_velocity.dot(momentum.normalized()))
				prior.carry = momentum.limit_length(along * (1.0 - k) / k)
		if not _inside.has(id):
			f.set_meta(GRIP, self)
			_inside[id] = {"f": f, "carry": Vector3.ZERO}
		_inside[id].k = k
	for id: int in _inside.keys():
		if not active.has(id):
			_leave(id, true)


func speed(f: Fighter) -> float:
	return float(_inside.get(f.get_instance_id(), {}).get("k", 1.0))


static func _held(f: Fighter) -> bool:
	if is_instance_valid(f.grabbed_by) or f.holding != null:
		return true
	return f is Creature and (f as Creature).reactor() != null and (f as Creature).reactor().gripped()


## Record only the missing horizontal share. A wall, a grab, turning round,
## dodge or death discards it. Never re-issue a HitEvent or a control.
func pace(f: Fighter, v: Vector3) -> Vector3:
	var k := speed(f)
	if k < 1.0:
		_inside[f.get_instance_id()].start = float(cast.age)
		_inside[f.get_instance_id()].carry = Vector3.ZERO if _held(f) else (v.slide(Vector3.UP) * (1.0 - k)).limit_length(3.5)
	return v * k


func _leave(id: int, resume: bool) -> void:
	var entry: Dictionary = _inside[id]
	_inside.erase(id)
	var f: Fighter = entry.f if is_instance_valid(entry.f) else null
	if f == null or not f.has_meta(GRIP) or f.get_meta(GRIP) != self:
		return
	f.remove_meta(GRIP)
	var carry: Vector3 = entry.carry
	if not resume or carry.is_zero_approx() or not cast.home.can_hit(f) or _held(f) or DuelDodge.passing(f) or Knockback.guarded(f):
		return
	if f is Creature and (f as Creature).reactor() != null and (f as Creature).reactor().guarded():
		return
	var along := f.torso.linear_velocity.dot(carry.normalized())
	var k := float(entry.k)
	if along <= 0.04:
		return
	var back := carry.limit_length(along * (1.0 - k) / k)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze:
			p.apply_central_impulse(back * p.mass)


func _release_all(resume := false) -> void:
	for id: int in _inside.keys():
		_leave(id, resume)


func _exit_tree() -> void:
	_release_all()
