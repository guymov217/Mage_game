extends "res://scripts/duel/pairs/pair_forms.gd"
## Nature then Water. A travelling root can be stopped anywhere before the
## bud opens. The ring grows where it landed, never following its victim.
const Timber := preload("res://scripts/duel/pairs/grove_wood.gd")
const Art := preload("res://scripts/duel/pairs/grove_art.gd")
var stand: Timber
var road := PackedVector3Array()
var goal := Vector3.INF
var left := 0.0
var run := 0.0
var next_tree := 0.0
var tips: Array = []
var centre := Vector3.INF
var buds_due := -1.0
var wash_at := 0.0


func start() -> void:
	stand = Timber.new(self)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.LEAVES, "shape": "leaf", "sparks": Art.RAIN, "light": Art.RAIN[1], "n": 24}


func busy() -> bool:
	return goal.is_finite() or not stand.trees.is_empty() or not tips.is_empty() or left > 0.0


func _send(mark: Vector3, reach: float) -> void:
	lasting = true
	var at := ground(source.torso.global_position)
	if not at.is_finite() or not mark.is_finite():
		return
	road.append(at)
	goal = at + (mark - at).slide(UP).limit_length(reach)
	next_tree = float(cfg.lane_step_m)
	cue("root_creep", ev.tip)


func bolt() -> void:
	_send(ev.lock_point, by_size("reach_m"))


func burst() -> void:
	_send(ev.lock_point, float(cfg.burst_m))


func beam() -> void:
	super()
	_send(ev.lock_point, float(cfg.beam_m))


func wall() -> void:
	_send(ev.lock_point, by_size("reach_m"))


func nova() -> void:
	lasting = true
	var at := ground(source.torso.global_position)
	if at.is_finite():
		_open(at)


func raise() -> void:
	_send(ev.lock_point, by_size("reach_m"))


func rune() -> void:
	_send(ev.lock_point, by_size("reach_m"))


func imbue() -> void:
	# A shower from the mantle puts out fires already burning, and the
	# remaining leaf cups empty again on each blow, not on the attacker.
	set_coat(_shed)
	_wash()
	cue("rain_fall", source.torso.global_position)


func _wash() -> void:
	wash_at = age + float(cfg.coat_s)
	for p: VoxelPart in source.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			if Matter.douse_part(p):
				note("quenched")
			if is_instance_valid(Matter.current):
				Matter.current.wet_part(p, 0.65)
			ClothLayer.soak(source, p, p.global_position, 0.65)


func _shed(_h: HitEvent, limb: VoxelPart) -> void:
	if not is_instance_valid(limb) or not is_instance_valid(source):
		return
	_wash()
	splash(limb.global_position, UP, 14, 1.9, 0.075, Art.RAIN, 0.25, 1.0)
	note("shed", limb)


func _stop(reason: String) -> void:
	goal = Vector3.INF
	left = 0.48
	held = -1.0
	note(reason, road[-1])


## A growth step needs soil underneath it and open space above it. Check
## the short rays from the first foot on, even when the caster hugs cover.
func _advance(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var h := UP * float(cfg.step_up_m)
	var stride := float(cfg.step_m)
	run += float(cfg.root_mps) * dt
	while run >= stride and goal.is_finite():
		run -= stride
		var here := road[-1]
		var delta := (goal - here).slide(UP)
		if delta.length_squared() < 0.0001:
			_end_root(here)
			return
		var to := here + delta.limit_length(stride)
		var across := PhysicsRayQueryParameters3D.create(here + h * 0.55, to + h * 0.55, MASK)
		across.hit_from_inside = true
		var under := PhysicsRayQueryParameters3D.create(to + h, to - h, MASK)
		under.hit_from_inside = true
		var soil := space.intersect_ray(under)
		if not space.intersect_ray(across).is_empty() or soil.is_empty() or (soil.normal as Vector3).y < 0.7:
			_stop("blocked")
			return
		var foot: Vector3 = soil.position
		road.append(foot)
		var reach := float(road.size() - 1) * stride
		if spec.form == "beam" and reach >= next_tree and stand.planted < int(cfg.beam_n):
			var side := flat_aim().cross(UP)
			_seed(foot, foot + side * (1.0 if stand.planted % 2 == 0 else -1.0) * float(cfg.lane_half_m))
			next_tree += float(cfg.lane_step_m)
		if spec.form in ["bolt", "beam", "burst"]:
			for f: Fighter in others():
				if flat_gap(f, foot) <= float(cfg.catch_m) and _in_reach(f, foot):
					# Finish at the leading boot. A beam can keep growing
					# past it, but does not strike the same body twice.
					if spec.form != "beam":
						_end_root(foot)
						return
					_thorn(f, foot)
		if delta.length() <= stride or reach >= by_size("reach_m"):
			_end_root(foot)


func _end_root(at: Vector3) -> void:
	goal = Vector3.INF
	left = 0.62
	if spec.form == "wall":
		# Buds telegraph the row before it surges up under approaching feet.
		centre = at
		buds_due = age + float(cfg.rise_s)
	elif spec.form == "rune":
		set_trap(at, minf(spec.radius_m, float(cfg.spread_m)))
		cue("rune_carve", at)
	elif spec.form == "beam":
		# A short ray still bears a tree.
		if stand.planted == 0:
			_seed(at, at + flat_aim().cross(UP) * float(cfg.lane_half_m))
		_open(at)
	else:
		_open(at)


func _in_reach(f: Fighter, at: Vector3) -> bool:
	if not f is Creature and (f.in_air() or DuelDodge.passing(f)):
		return false
	var p := skin_at(f, at + UP * 0.18)
	if not p.is_finite():
		return false
	if absf(p.y - at.y) > maxf(1.9, home.room.drop_m() if f is Creature else 0.0):
		return false
	return sees(at + UP * 0.19, p)


func _thorn(f: Fighter, at: Vector3) -> void:
	if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
		return
	var part := brushes(f, at + UP * 0.22, 99.0) if f is Creature else leg(f)
	if not is_instance_valid(part):
		return
	var dir := flat_aim()
	if spec.form in ["nova", "rune", "raise"]:
		var outward := (part.global_position - at).slide(UP)
		if outward.length() > 0.1:
			dir = outward.normalized()
	if warded(f, dir, part.global_position, "nature"):
		return
	var way := (dir + UP * float(cfg.lift_k)).normalized()
	var hit := blow(f, part, part.global_position, way, budget, "nature")
	if hit == null:
		return
	eats(hit, float(cfg.bruise_m))
	hit.wet = 0.65
	if not f is Creature:
		ClothLayer.soak(f, part, part.global_position, hit.wet)
	note("thorn", part)
	var rim := part.global_position
	tips.append({"foot": Vector3(rim.x, at.y, rim.z), "top": rim, "birth": age})
	pay_off(f, way, float(cfg.recoil_mps), {"kind": "plaster", "colors": Art.LEAVES, "fill": 0.18,
		"size": 0.079, "sheen": 1.0, "climb_s": 0.17, "burn_s": 0.45, "linger_s": 1.4, "top": 0.62}, "nature")
	splash(rim, UP, 16, 2.4, 0.082, Art.RAIN, 0.25, 1.0)


func _seed(from: Vector3, at: Vector3, scale_k := 1.0) -> void:
	# A root cannot plant through a wall or across a ditch, even on the
	# far side of the ring. A hole in the ring is an honest way out.
	if not sees(from + UP * 0.19, at + UP * 0.19):
		return
	var foot := from
	var count := maxi(1, ceili(at.distance_to(from) / 0.25))
	for i in range(1, count + 1):
		var target := from.lerp(at, float(i) / count)
		target.y = foot.y
		var next := ground(target, float(cfg.step_up_m))
		if not next.is_finite() or absf(foot.y - next.y) > float(cfg.step_up_m):
			return
		foot = next
	stand.seed(foot, scale_k)


func _open(at: Vector3) -> void:
	centre = at
	var reach := float(cfg.thorn_m)
	match spec.form:
		"rune", "raise", "wall", "burst": reach = float(cfg.spread_m)
		"nova": reach = float(cfg.nova_m)
	for f: Fighter in others():
		if flat_gap(f, at) <= reach and _in_reach(f, at):
			_thorn(f, at)
			if spec.form == "bolt" and blocked.has(f.get_instance_id()):
				note("deflected")
				return
	if spec.form == "beam":
		return
	cue("root_burst", at)
	var side := flat_aim().cross(UP)
	match spec.form:
		"raise":
			# A single old willow, wide enough to stand behind. It
			# cannot grow through somebody standing on its seed.
			_seed(at, at, float(cfg.great_k))
			if stand.planted == 0:
				_seed(at, at + side * float(cfg.lane_half_m), float(cfg.great_k))
		"wall":
			for i in int(cfg.wall_n):
				var x := (float(i) - 0.5 * float(int(cfg.wall_n) - 1)) * float(cfg.width_m) * 1.09
				_seed(at, at + side * x)
		_:
			var n := int(cfg.ring_n)
			var r := by_size("grove_r_m")
			# Leave the back open opposite the first trunk. A blade
			# makes a second exit in any direction.
			for i in n + 1:
				if i * 2 == n + 1:
					continue
				_seed(at, at - flat_aim().rotated(UP, TAU * i / (n + 1)) * r)
	if stand.planted > 0:
		note("budded", at)
		cue("rain_fall", at)


func work(dt: float) -> void:
	if retired:
		tips.clear()
		goal = Vector3.INF
		buds_due = -1.0
		held = -1.0
		left = 0.0
		coat = 0.0
		stand.clear()
		return
	left = maxf(0.0, left - dt)
	if held >= 0.0:
		var jet := stream(dt)
		if jet.is_empty():
			if goal.is_finite():
				_stop("released")
		elif goal.is_finite() and not road.is_empty():
			# Bend the living tip, never teleport the travelled line.
			goal = road[0] + ((jet.to as Vector3) - road[0]).slide(UP).limit_length(float(cfg.beam_m))
	if goal.is_finite():
		_advance(dt)
	if buds_due >= 0.0 and age >= buds_due:
		buds_due = -1.0
		_open(centre)
	if not trap.is_empty():
		var f := sprung()
		if f != null and _in_reach(f, trap.at):
			var at: Vector3 = trap.at
			trap.clear()
			_open(at)
	if coat > 0.0 and age >= wash_at:
		_wash()
	for tip: Dictionary in tips.duplicate():
		if age - float(tip.birth) >= 0.41:
			tips.erase(tip)
	stand.step(dt)


func _near_root(a: Vector3, b: Vector3, r: float) -> bool:
	if not goal.is_finite():
		return false
	for point: Vector3 in road:
		var p := Geometry3D.get_closest_point_to_segment(point, a, b) if a != b else a
		if p.distance_to(point) <= r + 0.09:
			return true
	return false


func flame(at: Vector3, r: float) -> void:
	if _near_root(at, at, r):
		_stop("scorched")
		home.scar.mark(at, 0.26, "char")
		splash(at, UP, 12, 1.5, 0.095, Art.FIRE, 0.65)
	stand.fire(at, r)


func blade(a: Vector3, b: Vector3, r: float) -> void:
	if _near_root(a, b, r):
		_stop("severed")
		cue("root_snap", b)
	stand.cut(a, b, r)


func water(at: Vector3, r: float) -> void:
	stand.water(at, r)


func cold(at: Vector3, r: float) -> void:
	stand.freeze(at, r)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school in ["earth", "metal", "air"]:
		stand.shatter(at, r)


func shatter(at: Vector3, r: float) -> void:
	stand.shatter(at, r)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, trap.r):
		return trap.at
	if goal.is_finite() and near_flat(goal, at, float(cfg.thorn_m)):
		return goal
	return Vector3.INF


func ice_points() -> Array:
	return stand.ice_points()


func paint(out: Array) -> void:
	Art.paint(self, out)


func _exit_tree() -> void:
	if stand != null:
		stand.dispose()
	super()
