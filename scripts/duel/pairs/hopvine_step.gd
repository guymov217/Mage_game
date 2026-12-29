extends RefCounted
## One victim's existing voluntary-step adapter. The wizard keeps aim,
## pen and raw intent. Only a planted foot can spend the next impulse.
const STEP := &"psychic_step"
const DASH := &"ball_chain_owner"
const BOOT := &"shackle_boot"
var f: Fighter
var cast: Node
var limbs: Array
var full: bool
var born: float
var end: float
var due: float
var tipped := false
var active := true
var airborne_until := -1.0
var launch := Vector3.ZERO
var axis := Vector3.ZERO
var distance := 0.0


func _init(c: Node, body: Fighter, legs: Array, both: bool, span: float) -> void:
	cast = c
	f = body
	limbs = legs
	full = both
	born = c.age
	end = born + span
	due = born
	f.set_meta(STEP, self)
	if full and not f is Creature:
		f.set_meta(DASH, c.get_instance_id())
		f.set_meta(BOOT, c.get_instance_id())


func valid() -> bool:
	if not active or not is_instance_valid(cast) or cast.retired or cast.age >= end or not is_instance_valid(f) or not cast.eligible(f):
		return false
	if not is_same(f.get_meta(STEP, false), self) or not cast.mobile(f):
		return false
	for p in limbs:
		if not is_instance_valid(p) or p.missing or p.severed or p.fighter != f:
			return false
	return true


func release() -> void:
	active = false
	if not is_instance_valid(f):
		return
	if is_same(f.get_meta(STEP, false), self):
		f.remove_meta(STEP)
	if full and not f is Creature:
		# Leave a newer, independent launch intact.
		if airborne_until > cast.age and f.jump_t <= airborne_until - cast.age + cast.get_physics_process_delta_time():
			f.jump_t = 0.0
		for key in [DASH, BOOT]:
			if f.get_meta(key, 0) == cast.get_instance_id():
				f.remove_meta(key)


func panic_jump() -> bool:
	return false


func drive(intent: Vector3) -> Vector3:
	if not valid():
		return intent
	if f is Creature:
		return intent * float(cast.cfg.beast_stride)
	if not full:
		return Vector3.ZERO
	var wish := intent.slide(Vector3.UP).limit_length(1.0)
	if wish.length_squared() > 0.0 and cast.age >= due and f.on_ground and f.jump_t <= 0.0:
		var period := float(cast.cfg.hop_s)
		due = cast.age + period
		f.jump_t = minf(period, end - cast.age)
		airborne_until = cast.age + f.jump_t
		launch = f.torso.global_position
		axis = wish.normalized()
		distance = Tuning.f("combo.bound_legs.hop_m") * wish.length()
		var v := axis * (distance / period) + Vector3.UP * float(cast.cfg.up_mps)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(p.mass * v)
		cast.note("hopped", v)
	return Vector3.ZERO


# The standing rig brakes horizontal speed even while a foot is lifting.
# Restore only the missing forward component until landing or obstruction.
func propel(dt: float) -> void:
	if cast.age >= airborne_until or axis.is_zero_approx():
		return
	var left := distance - (f.torso.global_position - launch).dot(axis)
	if left <= 0.0 or not cast.thing_ahead(f, axis, float(cast.cfg.clear_m)).is_empty():
		axis = Vector3.ZERO
		return
	var speed := minf(float(cast.cfg.hop_cap_mps), left / maxf(dt, airborne_until - cast.age))
	var gain := clampf(speed - f.torso.linear_velocity.dot(axis), 0.0, float(cast.cfg.hop_accel) * dt)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(axis * gain * p.mass)


func centre() -> Vector3:
	return limbs.front().global_position.lerp(limbs.back().global_position, 0.5)
