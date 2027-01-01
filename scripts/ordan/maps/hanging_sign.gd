extends Node3D
## Server clock drives a damped pendulum, then a ballistic descent. The
## moving face is never a rigid battering ram. One guarded impulse at landing,
## then a solid plank only if its full volume is clear of bodies and walls.
enum { HUNG, SWAY, FALL, COVER, SPENT }
const PULSE := preload("res://scripts/duel/party_rules.gd")
const WORLD := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const SIZE := Vector3(2.36, 1.58, 0.26)
const CHAIN_M := 1.04
const ARM := CHAIN_M + SIZE.y * 0.5
const HEIGHT := 3.22
const LAND_Y := SIZE.y * 0.5 + 0.012
const CUT_S := 2.25
const SWAY_S := 3.8
const ANGLE := 0.83
const RANGE_M := 2.85
const COVER_S := 14.0
const STRIDE := 6
var home: Vector3
var yaw: float
var high := HEIGHT            # the middle of the board over the floor as it hangs
var body: StaticBody3D
var state := HUNG
var since := 0.0
var lit := -1.0
var _theta := 0.0
var _landing := Vector3(0, LAND_Y, 0)
var _ropes: Array[CollisionShape3D] = []
var _view: Variant
var _gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func setup(at: Vector3, angle: float, theme: String, drawn: bool, index: int) -> void:
	home = at
	yaw = angle
	transform = Transform3D(Basis(Vector3.UP, yaw), home)
	name = "HangingSign%d" % index
	body = StaticBody3D.new()
	body.name = "Board"
	body.set_meta("hanging_sign", index)
	body.collision_mask = 0
	add_child(body)
	_box(SIZE, Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		_ropes.append(_box(Vector3(0.13, CHAIN_M, 0.13), Vector3(0.86 * side, ARM - CHAIN_M * 0.5, 0)))
	if drawn:
		_view = preload("res://scripts/ordan/maps/hanging_sign_art.gd").new()
		add_child(_view)
		_view.setup(theme, high + ARM)
	_place(0.0)


## Before the match: another way round, and `up` higher than the others.
func rehang(angle: float, up: float) -> void:
	yaw = angle
	transform = Transform3D(Basis(Vector3.UP, yaw), home)
	high = HEIGHT + up
	if _view != null:
		_view.hang_at(high + ARM)
	_place(0.0)


func _box(size: Vector3, centre: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	body.add_child(shape)
	shape.position = centre
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	return shape


func _pendulum(angle: float) -> Vector3:
	return Vector3.UP * (high + ARM) - Basis(Vector3.RIGHT, angle).y * ARM


func _swing(age: float) -> float:
	var damping := exp(-age * 0.54) * (1.0 - smoothstep(SWAY_S - 0.7, SWAY_S, age))
	return _theta * sin(age * sqrt(_gravity / ARM)) * damping


func flight_s() -> float:
	return sqrt(2.0 * (_pendulum(_theta).y - LAND_Y) / _gravity)


func _place(clock: float) -> void:
	var age := maxf(0, clock - since)
	var arched := state in [HUNG, SWAY]
	for rope in _ropes:
		if rope.disabled == arched:
			rope.disabled = not arched
	body.collision_layer = VoxelPart.LAYER_WORLD if arched or state == COVER else 0
	match state:
		HUNG, SWAY:
			var a := _swing(age) if state == SWAY else 0.0
			body.transform = Transform3D(Basis(Vector3.RIGHT, a), _pendulum(a))
		FALL:
			var u := minf(1.0, age / flight_s())
			var start := _pendulum(_theta)
			var centre := start.lerp(_landing, u)
			centre.y = lerpf(start.y, LAND_Y, u * u)
			var a := _theta * (1.0 - u) + 0.20 * sin(PI * u)
			body.transform = Transform3D(Basis(Vector3.RIGHT, a), centre)
		COVER:
			body.transform = Transform3D(Basis.IDENTITY, _landing)
	if _view != null:
		_view.show_pose(body.transform, arched, state == FALL, state == SPENT,
			_landing, age, clock - lit if lit >= 0 else -1.0)


func _cue(m: DuelMatch, sound: String) -> void:
	if is_instance_valid(m.court.sound):
		m.court.sound.play(sound, body.global_position, "ArenaRelic")


func _spent(m: DuelMatch) -> void:
	state = SPENT
	since = m.clock
	lit = -1.0
	_cue(m, "world.column_crack")


func _volume(at: Vector3, size: Vector3, mask: int) -> PhysicsShapeQueryParameters3D:
	var box := BoxShape3D.new()
	box.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = global_transform.translated_local(at)
	q.collision_mask = mask
	q.exclude = [body.get_rid()]
	return q


func _release(m: DuelMatch, push: Vector3) -> void:
	_theta = _swing(m.clock - since) if state == SWAY else 0.0
	var start := _pendulum(_theta)
	_landing = Vector3(0, LAND_Y, start.z)
	# Sweep the board's route, including its landing area. No flight
	# through an intervening panel or recently raised wall.
	var h := start.y + SIZE.y * 0.5
	var q := _volume(Vector3(0, h * 0.5 + 0.02, start.z), Vector3(SIZE.x, h, SIZE.z), WORLD)
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(q, 1).is_empty():
		_spent(m)
		return
	var drift := push
	if drift.is_zero_approx() and state == SWAY:
		var age := m.clock - since
		var velocity := (_pendulum(_swing(age + 0.01)) - start).z * 100.0
		drift = Vector3.BACK * clampf(velocity * flight_s(), -1.1, 1.1)
	if not drift.is_zero_approx():
		q.motion = global_basis * drift
		var travel := space.cast_motion(q)
		if travel.size() == 2:
			_landing += drift * maxf(0, travel[0] - 0.015)
	state = FALL
	since = m.clock
	_cue(m, "ward.crack")


func contact(m: DuelMatch, school: String, slot: int, heat: bool) -> bool:
	if state == SPENT:
		return false
	if school in ["water", "ice"] and lit >= 0:
		lit = -1.0
	elif heat and lit < 0 and state != FALL:
		lit = m.clock
	elif state == COVER and school in ["earth", "blades"]:
		_spent(m)
	elif state in [HUNG, SWAY]:
		if school == "blades":
			_release(m, Vector3.ZERO)
		elif school in ["air", "telekinesis"] and slot >= 0 and slot < m.score.size():
			var f := m.wizard(slot).f
			if not is_instance_valid(f.torso):
				return false
			var axis := body.position - to_local(f.torso.global_position)
			axis.y = 0
			if school == "telekinesis":
				_release(m, axis.normalized() * RANGE_M)
			elif state == HUNG:
				_theta = -ANGLE if axis.z >= 0 else ANGLE
				state = SWAY
				since = m.clock
			else:
				return false
		else:
			return false
	else:
		return false
	_place(m.clock)
	m._log("fixture", {"index": int(body.get_meta("hanging_sign")), "kind": "sign", "state": state, "slot": slot})
	return true


func safe(point: Vector3) -> bool:
	if state not in [FALL, COVER] and lit < 0:
		return true
	return Vector2(to_local(point).x - _landing.x, to_local(point).z - _landing.z).length() > SIZE.x * 0.5 + Tuning.f("open.return_margin_m")


func _land(m: DuelMatch) -> void:
	var victims := []
	var target := to_global(_landing)
	var space := get_world_3d().direct_space_state
	for i in m.score.size():
		if m.is_out(i) or PULSE.shielded(m, i):
			continue
		var f := m.wizard(i).f
		if not f.alive or f.state != "stand" or f.untouchable or not is_instance_valid(f.torso) or DuelDodge.passing(f):
			continue
		var point := f.torso.global_position
		var d := to_local(point) - _landing
		if absf(d.x) > SIZE.x * 0.5 + 0.28 or absf(d.z) > 0.72 or absf(d.y) > 1.05:
			continue
		var ray := PhysicsRayQueryParameters3D.create(target, point, WORLD, [body.get_rid()])
		if not space.intersect_ray(ray).is_empty() or DuelWard.area_take(f, target + Vector3.UP, 0.65, 1, "earth"):
			continue
		# A short sideways hop, no damage or forced ragdoll.
		var side := -1.0 if d.z < 0 else 1.0
		PULSE._push(f, global_basis * Vector3(0, 2.18, side * 2.65))
		victims.append(i)
	m._log("hazard", {"kind": "sign", "at": target, "victims": victims})
	var q := _volume(_landing, SIZE, WORLD | VoxelPart.LAYER_BODY)
	if space.intersect_shape(q, 1).is_empty():
		state = COVER
		since = m.clock
		_cue(m, "world.column_crack")
	else:
		_spent(m)


func advance(m: DuelMatch) -> void:
	if state == HUNG and lit < 0:
		return
	var age := m.clock - since
	if state == SPENT:
		if m.opts.open_arena and age >= Tuning.f("relics.rearm_s"):
			var q := _volume(Vector3.UP * (high + CHAIN_M * 0.5), SIZE + Vector3.UP * CHAIN_M, WORLD | VoxelPart.LAYER_BODY)
			if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				state = HUNG
				since = m.clock
				_theta = 0
				_landing = Vector3.UP * LAND_Y
			else:
				since += 1.0
		elif age > 0.62:
			return
	elif state == FALL:
		if age >= flight_s():
			_land(m)
	elif state == COVER:
		if age >= COVER_S or (lit >= 0 and m.clock - lit >= CUT_S):
			_spent(m)
	elif lit >= 0 and m.clock - lit >= CUT_S:
		_release(m, Vector3.ZERO)
	elif state == SWAY and age >= SWAY_S:
		state = HUNG
		_theta = 0.0
	_place(m.clock)


# Six floats per sign. A complete snapshot survives packet loss or a join
# in mid-flight. No client hit prediction or rigid-body integration.
func capture(values: PackedFloat32Array) -> void:
	values.append_array(PackedFloat32Array([state, since, lit, _theta, _landing.x, _landing.z]))


static func valid(values: PackedFloat32Array, i: int, limit: float) -> bool:
	for j in STRIDE:
		if not is_finite(values[i + j]):
			return false
	var phase := values[i]
	var stamp := values[i + 1]
	var burn := values[i + 2]
	return phase >= HUNG and phase <= SPENT and phase == floorf(phase) and stamp >= 0 and stamp <= limit \
		and (burn == -1 or (burn >= 0 and burn <= limit)) and absf(values[i + 3]) <= ANGLE + 0.001 \
		and absf(values[i + 4]) <= RANGE_M and absf(values[i + 5]) <= RANGE_M + ARM


func restore(values: PackedFloat32Array, i: int, clock: float) -> void:
	state = int(values[i])
	since = values[i + 1]
	lit = values[i + 2]
	_theta = values[i + 3]
	_landing = Vector3(values[i + 4], LAND_Y, values[i + 5])
	_place(clock)
