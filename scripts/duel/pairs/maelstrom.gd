extends "res://scripts/duel/pairs/well_cast.gd"
## A wet boot needs a path along the floor. The player can take the
## fast side of the spiral and step away. No input or camera override.
const Tide := preload("res://scripts/duel/pairs/tide_weight.gd")


func opened(q: Dictionary) -> void:
	var r := float(cfg.pool_m) if spec.form in ["bolt", "burst", "nova", "raise"] else float(q.r)
	var pool: Dictionary = home.water_floor.lay(q.at, r, float(cfg.span_s) + 0.1)
	if pool.is_empty():
		finish(q)
		return
	q["pool"] = pool
	q["full"] = float(pool.r)
	q.radius = q.full
	# The lab's shared pools have a maximum size. Outside that pool the
	# jet wets a struck limb, but the well cannot seize dry ground.
	note("pool", pool)
	cue("rain_blown", q.at)


func _inside(f: Fighter, q: Dictionary) -> bool:
	if not super(f, q) or not q.has("pool") or not is_instance_valid(home.water_floor) or not home.water_floor.pools.has(q.pool):
		return false
	var boots := RuneTrap.shins_of(f)
	if boots.is_empty():
		boots = [Growth.lowest(f)]
	for foot: VoxelPart in boots:
		if not is_instance_valid(foot):
			continue
		var at := ground(foot.global_position, 1.51)
		if at.is_finite() and home.water_floor._covers(at, q.at, float(q.radius)):
			return true
	return false


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	if not home.water_floor.pools.has(q.pool):
		finish(q)
		return
	var u := clampf((age - float(q.t)) / float(cfg.span_s), 0.0, 1.0)
	q.radius = float(q.full) * (1.0 - u * u * 0.94)
	q.pool.r = q.radius
	if read:
		var zone: Zone = q.pool.zone
		for k: Vector2i in zone.cells.keys():
			if (zone.place(k) - (q.at as Vector3)).slide(UP).length() > float(q.radius) + 0.08:
				zone.cells.erase(k)
	super(q, dt, read)


func guide(s: Dictionary, dt: float) -> bool:
	var f: Fighter = s.f
	var delta: Vector3 = (f.torso.global_position - (s.well.at as Vector3)).slide(UP)
	var radial := delta.normalized() if delta.length() > 0.07 else flat_aim()
	var tangent := UP.cross(radial)
	var along := f.last_move.slide(UP)
	var v := f.torso.linear_velocity.slide(UP)
	if along.dot(tangent) > 0.42 or v.dot(tangent) >= float(cfg.escape_mps):
		note("rode", f)
		return false
	var power := clampf(spec.power * Tuning.f("combo.payload_share"), 0.3, 1.0)
	var speed := Tuning.f("combo.maelstrom.swirl") * (0.68 + power * 0.44)
	var wanted := tangent * speed - radial * minf(delta.length() * 1.57, 1.27 * power)
	wanted += v * Tuning.f("combo.min_move_mult") * clampf(along.length(), 0.0, 1.0)
	if not carry(f, wanted.limit_length(Tuning.f("combo.max_push")), float(cfg.accel) * power, dt):
		return false
	var angle := deg_to_rad(Tuning.f("combo.maelstrom.spin_deg")) * power
	if not s.turned:
		s.turned = true
		if not f is Creature:
			s["turn"] = angle
			f.reel_turn = angle
			f.reel_turn_s = float(s.span)
			f.reel_turn_t = f.reel_turn_s
			f.reel_turn_rise = f.reel_turn_s * 0.64
		note("turned", f)
	if f is Creature and not f.torso.freeze:
		var spin := clampf(angle / float(s.span) - f.torso.angular_velocity.y, 0.0, dt * float(cfg.turn_accel))
		f.torso.apply_torque_impulse(UP * spin * 0.057 * f.torso.mass)
	return true


func _let_go(id: int) -> void:
	var s: Dictionary = pulls.get(id, {})
	if s.has("turn") and is_instance_valid(s.f):
		var f: Fighter = s.f
		# A later hit owns its own turn. Only release the eddy's envelope.
		if is_equal_approx(f.reel_turn, float(s.turn)) and is_equal_approx(f.reel_turn_s, float(s.span)) and is_equal_approx(f.reel_turn_rise, float(s.span) * 0.64):
			f.reel_turn_t = 0.0
	super(id)


func cold(at: Vector3, r: float) -> void:
	if retired:
		return
	_deflect(at, r)
	for q: Dictionary in fields.duplicate():
		if at.distance_to(q.at) <= r + float(q.radius) and sees(at + UP * 0.03, q.at + UP * 0.14):
			if ice == null:
				make_ice(float(cfg.ice_s), 9.24)
			ice.pour(q.at, q.radius)
			finish(q)
			note("bowl", q.at)
			cue("ice_crack", q.at)


func flame(at: Vector3, r: float) -> void:
	if ice != null:
		ice.melt(at, r)


func closed(q: Dictionary) -> void:
	super(q)
	if q.has("pool") and is_instance_valid(home) and is_instance_valid(home.water_floor):
		home.water_floor.pools.erase(q.pool)
		note("drained", q.at)


func details(out: Array) -> void:
	for q: Dictionary in fields:
		Tide.eddy(self, q, out)
