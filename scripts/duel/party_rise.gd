extends RefCounted
## Social rooms: a man an aimed throw put down gets up again without being caught in the middle of it. Two things held him
## there for seconds, leant over in "rising" until Fighter began the whole rise anew: his own forearm, bent behind his back or
## under him (the arm drives forward, his back is in its way, neither gives), and a bench or a wall over the place he lay in.
## So while he rises his arms pass his own trunk, head and legs and his legs pass each other; and where he cannot stand up
## straight he creeps out from under it first, along the floor, to the nearest place where he can.
## Knockback.risers holds who is followed: from PartyThrow.recover until he stands clear or falls again.

var f: Fighter
var pairs: Array = []         # [part, part] whose contact this rise put aside
var clear_t := 0.0            # up, for so long
var look_t := 0.0             # until he looks again where he can stand
var way := Vector3.ZERO       # along the floor, out from under what is over him (zero: he may stand where he is)
var t := 0.0                  # since he began to rise
var crept := 0.0              # (tests) how long he crept


func _init(who: Fighter) -> void:
	f = who


## One step; false once he needs no more following.
func step(dt: float) -> bool:
	if not is_instance_valid(f):
		return false
	if not f.alive or f.limp or is_instance_valid(f.grabbed_by):
		_meet_again()
		return false
	if f.state == "down":
		_meet_again()
		t = 0.0
		if f.down_timer < Tuning.f("party.rise_early_s") and f.can_stand():
			_creep(dt)   # (he is about to get up: out from under it already)
		return true
	if f.state != "rising":
		way = Vector3.ZERO
		clear_t += dt
		if clear_t < Tuning.f("party.rise_apart_s"):
			return true
		_meet_again()
		return false
	if t == 0.0:
		_apart()
	t += dt
	clear_t = 0.0
	f.help_t = maxf(f.help_t, 2.0 * dt)   # (Fighter.help_up, as at the landing: the lying used it up)
	_creep(dt)
	if way != Vector3.ZERO:
		f.rise_t = minf(f.rise_t, float(Tuning.arr("party.rise_creep")[1]))   # (low until he is out)
	elif f.rise_t >= 1.0:
		_straighten(dt)
	return true


## The rise is over and he still leans (a dead leg under him, a wall at his elbow): his back straightens the harder the longer
## it takes, and once he is near enough upright he is on his feet, and rights himself the rest of the way as any man standing.
func _straighten(dt: float) -> void:
	var lean: Array = Tuning.arr("party.rise_lean")
	var up := f.torso.global_basis.y.normalized()
	if f.rise_stall > float(lean[1]) and up.angle_to(Vector3.UP) < deg_to_rad(float(lean[0])):
		f.rise_stall = 0.0
		f.set_standing(true)
		return
	var turn := up.cross(Vector3.UP)
	turn = turn.normalized() * up.angle_to(Vector3.UP) if turn.length() > 0.01 else f.torso.global_basis.x
	var hard := clampf(f.rise_stall / float(lean[2]), 0.0, 1.0)
	var spin := f.torso.angular_velocity.slide(Vector3.UP)
	f.torso.apply_torque_impulse((turn * 64.0 - spin * 16.0) * 4.0 * f.S * f.S * hard * dt)


## Along the floor, out from under what is over him.
func _creep(dt: float) -> void:
	look_t -= dt
	if look_t <= 0.0:
		look_t = 0.1
		way = _out() if f.torso.global_basis.y.y < 0.88 and t < float(Tuning.arr("party.rise_creep")[2]) else Vector3.ZERO
	if way == Vector3.ZERO:
		return
	crept += dt
	var dv := clampf(float(Tuning.arr("party.rise_creep")[0]) - Knockback.com_velocity(f).dot(way), 0.0, 25.0 * dt)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed:
			p.apply_central_impulse(way * dv * p.mass)


func _apart() -> void:
	f._legs_apart(false)   # (as standing: Fighter.fall sets them against each other again)
	pairs = arms_pass(f)


func _meet_again() -> void:
	arms_meet(pairs)


## His arms pass the rest of him (an arm caught behind his back came round by no force): the pairs that do from now on, for arms_meet.
static func arms_pass(f: Fighter) -> Array:
	var new := []
	for a: VoxelPart in f.parts:
		if not is_instance_valid(a) or a.severed or not (String(a.part_name).begins_with("forearm") or String(a.part_name).begins_with("upperArm")):
			continue
		for b: VoxelPart in f.parts:
			if b == a or not is_instance_valid(b) or b.severed or b in a.get_collision_exceptions():
				continue
			a.add_collision_exception_with(b)
			new.append([a, b])
	return new


static func arms_meet(those: Array) -> void:
	for pr: Array in those:
		if is_instance_valid(pr[0]) and is_instance_valid(pr[1]):
			pr[0].remove_collision_exception_with(pr[1])
	those.clear()


## Which way out from under what is over or against him: to the nearest of the places round him where a man stands upright
## (none: zero, he does what he can where he is).
func _out() -> Vector3:
	var here := Vector3(f.torso.global_position.x, f.ground_level, f.torso.global_position.z)
	if _room(here) and _open(Vector3.ZERO):
		return Vector3.ZERO
	for far: float in [0.3, 0.6, 0.9, 1.3]:
		var best := Vector3.ZERO
		var least := INF
		for i in 12:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0)
			if not _room(here + d * far) or not _open(d * far):
				continue
			# (of equally near ones the one his feet are on: they come out first)
			var hips := f.torso.global_basis.y.slide(Vector3.UP).dot(d)
			if hips < least:
				least = hips
				best = d
		if best != Vector3.ZERO:
			return best
	return Vector3.ZERO


## Nothing over his head and shoulders (moved by `off`): they swing up through there.
func _open(off: Vector3) -> bool:
	var space := f.torso.get_world_3d().direct_space_state
	var top := f.ground_level + 1.6 * f.S
	for at: Vector3 in [f.head.global_position, f.torso.global_transform * Vector3(0.0, f.torso.half_ext.y, 0.0)]:
		if at.y < top and not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + off, Vector3(at.x, top, at.z) + off, VoxelPart.LAYER_WORLD)).is_empty():
			return false
	return true


func _room(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var tall := CylinderShape3D.new()
	tall.radius = 0.24 * f.S
	tall.height = 1.05 * f.S
	q.shape = tall
	q.collision_mask = VoxelPart.LAYER_WORLD
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.15 * f.S)
	return f.torso.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
