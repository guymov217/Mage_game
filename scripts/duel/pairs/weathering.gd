extends "res://scripts/duel/pairs/wind_lane.gd"
const Years := preload("res://scripts/duel/pairs/weather_age.gd")
const Wear := preload("res://scripts/duel/pairs/weather_art.gd")
var faces := {}
var weather_marks := []
var _aged := {}
var _scrambled := false
var _pulse := 0.0
var _shoe := 0.0
var _once := {}


func release_look() -> Dictionary:
	return {"chunks": Wear.AMBER, "sparks": Wear.THREAD, "light": Wear.THREAD[1], "n": 13}


func trace_look() -> Dictionary:
	return {"kind": "plaster", "colors": Wear.THREAD, "fill": 0.11, "size": 0.051, "top": 0.93,
		"climb_s": 0.19, "burn_s": 0.08, "linger_s": 0.79}


func bolt() -> void:
	wind(ev.tip, ev.aim_dir, float(cfg.far_m), 0.0, float(cfg.half_deg), float(cfg.span_s))
	cue("snow_wind", ev.tip)


func burst() -> void:
	var at := source.torso.global_position
	wind(at, flat_aim(), float(cfg.ring_m), 1.37, 0.0, float(cfg.span_s), 1.0, true)
	cue("snow_wind", at)


func nova() -> void:
	var at := source.torso.global_position - UP * 0.31
	wind(at, flat_aim(), maxf(spec.radius_m, float(cfg.ring_m)), 1.43, 0.0, float(cfg.span_s), 1.0, true)
	cue("snow_wind", at)


func beam_wide() -> float:
	return float(cfg.ray_m)


func wall() -> void:
	posts = row(int(cfg.post_n), spec.radius_m * float(cfg.wall_k))
	lasting = not posts.is_empty()
	_pulse = float(cfg.arm_s)
	cue("orb_seat", ev.lock_point)


func raise() -> void:
	mouth = spot_ahead()
	lasting = mouth.is_finite()
	_pulse = float(cfg.rise_s)
	if lasting:
		cue("orb_seat", mouth)


func strike(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, j: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	var h := super(f, p, at, d, j, school, kind, heat)
	if h != null:
		h.set_meta(&"school_trial", true)
	return h


func begin(f: Fighter, d: Vector3, q: Dictionary) -> void:
	var id := f.get_instance_id()
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	if spec.form == "burst":
		axis = axis.rotated(UP, 0.76)
	var speed := minf(Step.speed(self), float(cfg.push_mps) * clampf(spec.power, 0.56, 1.16))
	if not Step.anchored(self, f) and not Knockback.guarded(f):
		var mass := Knockback.body_mass(f)
		if f is Creature:
			mass = minf(mass, Knockback.body_mass(source))
		Knockback.push_only(f, mass * speed * float(home.room.yields(f)), axis, f.torso.global_position, "air")
	if _scrambled or _aged.has(id):
		return
	_aged[id] = true
	Years.body(self, f, false)
	if q.is_empty():
		Years.ground(self, ground(f.torso.global_position), 0.77)


func _face(a: Vector3, b: Vector3) -> void:
	if a.distance_squared_to(b) < 0.001 or faces.size() >= int(cfg.wear_n):
		return
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK))
	if h.is_empty():
		return
	var prop := SolidPieces.breakable_of(h.collider)
	if is_instance_valid(prop):
		Years.erode(self, prop, h.position, a.direction_to(b))


func _floor(a: Vector3, p: Vector3, r: float) -> void:
	if not sees(a, p):
		return
	var foot := ground(p)
	if not foot.is_finite() or not sees(p, foot + UP * 0.11):
		return
	var key := Vector3i((foot * 1.25).round())
	if _once.has(key):
		return
	_once[key] = true
	Years.ground(self, foot, r)


func lane_effect(q: Dictionary, _dt: float) -> void:
	if _scrambled or age < float(q.next):
		return
	q.next = age + 0.064
	var a: Vector3 = q.from
	var d: Vector3 = q.dir
	var head := float(q.head)
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f.torso) or not f.alive or _aged.has(f.get_instance_id()) or not Years.Stitch.friendly(self, f):
			continue
		var here := f.torso.global_position
		if contains(q, here) and sees(a, here):
			_aged[f.get_instance_id()] = true
			Years.body(self, f, true)
	if q.ring:
		for i in 12:
			var b := a + d.rotated(UP, TAU * float(i) / 12.0) * head
			_face(a, b)
			_floor(a, b, 0.99)
		return
	var side := d.cross(UP).normalized()
	if float(q.half) > 0.0:
		var span := tan(float(q.half)) * head
		for i in range(-3, 4):
			var b := a + d * head + side * span * i / 3.0
			_face(a, b)
			if i % 2 == 0:
				_floor(a, b, 1.08)
	else:
		_face(a, a + d * (head + 0.06))
		for i in clampi(ceili(head), 1, 18):
			_floor(a, a + d * minf(head, i + 0.52), 0.77)


func step_wind(_dt: float) -> void:
	if weather_marks.size() > 0:
		weather_marks = weather_marks.filter(func(m): return age - float(m.born) < float(cfg.fray_s))
	if not _scrambled and coat > 0.0 and age >= _shoe:
		_shoe = age + 0.037
		Years.clot(self, source)
	if age < _pulse:
		return
	_pulse = age + float(cfg.post_s)
	if mouth.is_finite():
		var a := mouth + UP * 0.89
		wind(a, flat_aim(), float(cfg.rise_m), 1.26, 0.0, float(cfg.span_s), 1.0, true)
		if not _scrambled:
			var y := float(int(age / float(cfg.post_s)) % 3) * 0.61
			_face(mouth + UP * (0.36 + y), mouth + UP * (0.36 + y) + flat_aim() * float(cfg.rise_m))
		note("weather_post", mouth)
	if posts.is_empty():
		return
	for at: Vector3 in posts:
		if not _scrambled:
			Years.ground(self, at, float(cfg.post_m))
		var a := at + UP * 0.97
		for f: Fighter in others():
			if not valid_foe(f) or struck.has(f.get_instance_id()):
				continue
			var p := brushes(f, a, float(cfg.post_m)) if f is Creature else f.torso
			if is_instance_valid(p) and flat_gap(f, at) <= float(cfg.post_m) and absf(p.global_position.y - a.y) <= 1.47 and sees(a, p.global_position):
				contact(f, p, p.global_position, flat_aim(), 1.0)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "earth" and shut_wind(at, r, true):
		note("blocked", at)
		cue("brand_clang", at)
	elif school == "chaos":
		var hit := mouth.is_finite() and mouth.distance_to(at) <= r
		hit = hit or (coat > 0.0 and source.torso.global_position.distance_to(at) <= r)
		hit = hit or (not trap.is_empty() and trap.at.distance_to(at) <= r)
		hit = hit or (not steady.is_empty() and near_wind(steady, at, r))
		for q: Dictionary in fronts:
			hit = hit or near_wind(q, at, r)
		for p: Vector3 in posts:
			hit = hit or Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.wall_h)).distance_to(at) <= r
		if hit:
			_scrambled = true
			splash(at, UP, 11, 2.1, 0.061, Wear.AMBER)
			note("scrambled", at)


func linger() -> bool:
	return not weather_marks.is_empty()


func paint(out: Array) -> void:
	Wear.paint(out, self)


func glows() -> Array:
	return Wear.glow(self)
