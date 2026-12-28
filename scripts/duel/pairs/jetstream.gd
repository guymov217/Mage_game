extends "res://scripts/duel/pairs/wind_lane.gd"
const Nozzle := preload("res://scripts/duel/pairs/jetstream_art.gd")
const Channel := preload("res://scripts/duel/pairs/jet_channel.gd")
var claims := {}
var earth := {}
var _tick := 0.0
var _vented := false
var _boosted := false
var _channel_n := 0


func release_look() -> Dictionary:
	return {"chunks": Nozzle.MINT, "sparks": Nozzle.TIP, "n": 11, "light": Nozzle.TIP[1]}


func trace_look() -> Dictionary:
	return {"kind": "plaster", "colors": Nozzle.MINT, "fill": 0.15, "size": 0.061,
		"climb_s": 0.09, "burn_s": 0.13, "linger_s": 0.71, "top": 0.84}


func beam_wide() -> float:
	return Tuning.f("combo.jetstream.radius_m")


func _column(a: Vector3, d: Vector3, far: float, k := 1.0) -> void:
	wind(a, d, far, beam_wide(), 0.0, float(cfg.jet_s), k)


func bolt() -> void:
	_column(ev.tip, ev.aim_dir, float(cfg.far_m))
	cue("hand_close", ev.tip)


func burst() -> void:
	_column(ev.tip, ev.aim_dir, float(cfg.fan_m))
	cue("hand_close", ev.tip)


func wall() -> void:
	lasting = true
	_tick = float(cfg.arm_s)
	posts = row(int(cfg.post_n), spec.radius_m * float(cfg.wall_k))
	if not posts.is_empty():
		cue("orb_seat", posts[posts.size() >> 1])


func nova() -> void:
	var a := source.torso.global_position - UP * 0.13
	# A very low casting pose can put the waist offset under the floor.
	# Keep the gust above the actual stance surface. Cover still blocks it.
	a.y = maxf(a.y, minf(source.ground_level + 0.16, source.torso.global_position.y + 0.13))
	var d := flat_aim()
	for i in 4:
		_column(a, d.rotated(UP, i * PI * 0.5), float(cfg.ring_m))
	cue("hand_close", a)


func wake(f: Fighter) -> void:
	_column(trap.at + UP * 0.67, flat_aim(), float(cfg.fan_m))
	super(f)


func raise() -> void:
	mouth = spot_ahead()
	if not mouth.is_finite():
		return
	lasting = true
	# Select a single visible floor vent once. It never tracks movement.
	var aim := mouth
	var near := float(cfg.vent_m)
	for f: Fighter in others():
		if not valid_foe(f):
			continue
		var foot := ground(f.torso.global_position)
		if foot.is_finite() and foot.distance_to(mouth) < near and sees(mouth + UP * 0.33, foot + UP * 0.33):
			near = foot.distance_to(mouth)
			aim = foot
	mouth = aim
	cue("orb_seat", mouth)


func _jet_lift(f: Fighter, rise: float) -> void:
	if Step.anchored(self, f) or Knockback.guarded(f) or earth.has(f.get_instance_id()):
		return
	var target := minf(Step.speed(self), rise) * float(home.room.yields(f))
	var dv := clampf(target - f.torso.linear_velocity.y, 0.0, target)
	if dv <= 0.01:
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(UP * p.mass * dv)
	if f is Creature:
		(f as Creature).reactor().reel_t = maxf(0.14, (f as Creature).reactor().reel_t)
	note("lift", f.get_instance_id())


func begin(f: Fighter, d: Vector3, _q: Dictionary) -> void:
	if earth.has(f.get_instance_id()):
		note("anchored", f.get_instance_id())
		return
	if spec.form == "raise":
		_jet_lift(f, float(cfg.rise_boost_mps))
		return
	if spec.form == "imbue" and source.grabbed_by == f and f.holding != null:
		var held_actor: Variant = f.holding.get("target")
		if held_actor is Dictionary and held_actor.get("f") == source:
			Social.new(court).let_go(f)
			note("pried", f.get_instance_id())
	var cap := Step.speed(self) * clampf(spec.power, 0.69, 1.0)
	Step.add(self, f, d, float(cfg.slide_m), cap)
	if spec.form == "imbue":
		_column(source.torso.global_position, d, float(cfg.reach_m), 0.0)


func follow_on(f: Fighter, d: Vector3) -> void:
	# The initial slide owns its one wall pin. Later beam contacts may
	# keep moving the target but never refresh the fall or pin.
	var id := f.get_instance_id()
	if tracks.has(id) or earth.has(id) or Step.anchored(self, f) or Knockback.guarded(f):
		return
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx() or not thing_ahead(f, axis, float(cfg.margin_m)).is_empty():
		return
	var v := f.torso.linear_velocity.dot(axis)
	var cap := Step.speed(self)
	var change := minf(maxf(0.0, cap - v), float(cfg.blow_m)) * float(home.room.yields(f))
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(axis * change * p.mass)
	note("follow", id)


func land(f: Fighter, barrier: bool) -> void:
	var id := f.get_instance_id()
	if claims.has(id) or earth.has(id) or Knockback.guarded(f) or Step.anchored(self, f):
		return
	claims[id] = false
	if f is Creature and ((f as Creature).boss or (f as Creature).reactor().guarded()):
		return
	var pin := barrier and spec.form == "beam"
	var secs := float(cfg.pin_s if pin else cfg.down_s) * float(home.room.dazes(f))
	if not RuneTrap.claim_control(f, secs):
		return
	claims[id] = true
	if pin:
		f.slow(secs, 0.01)
		if f is Creature:
			f.stagger = maxf(f.stagger, secs)
		note("pin", id)
	elif f is Creature:
		(f as Creature).reactor().on_push({"tier": KnockbackModel.DOWN})
		note("fall", id)
	elif f.state == "stand":
		f.fall(secs)
		note("fall", id)
	if barrier:
		cue("brand_clang", f.torso.global_position)
		splash(f.torso.global_position, UP, 11, 2.7, 0.054, Nozzle.TIP, 0.38)


func lane_effect(w: Dictionary, _dt: float) -> void:
	if age < float(w.next):
		return
	w.next = age + 0.037
	var count := Channel.carve(self, w)
	if count > 0:
		_channel_n += count
		note("corridor", _channel_n)


func step_wind(_dt: float) -> void:
	if not posts.is_empty() and age >= _tick:
		_tick = age + float(cfg.pressure_s)
		for i in posts.size():
			if i % 2 == 1 and i != (posts.size() >> 1):
				continue
			var from: Vector3 = posts[i] + UP * 0.93
			for s: float in [-1.0, 1.0]:
				_column(from, flat_aim() * s, float(cfg.wall_reach_m))
	if not mouth.is_finite() or age < float(cfg.rise_s):
		return
	if not _vented:
		_vented = true
		_column(mouth + UP * 0.04, UP, float(cfg.up_m))
		note("vent", mouth)
		cue("snow_wind", mouth)
	if not _boosted and source.jump_t > 0.0 and flat_gap(source, mouth) <= beam_wide() and source.torso.linear_velocity.y > 0.0 and source.torso.linear_velocity.y < Step.speed(self) - 0.19:
		var y := source.torso.linear_velocity.y
		_jet_lift(source, y + float(cfg.rise_boost_mps) * 0.48)
		_boosted = true
	if age >= float(cfg.rise_s) + float(cfg.boost_s):
		mouth = Vector3.INF


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "space" and shut_wind(at, r, true):
		note("swallowed", at)
		cue("orb_seat", at)
	elif school == "earth":
		for f: Fighter in others():
			if valid_foe(f) and flat_gap(f, at) <= r and absf(f.torso.global_position.y - at.y) <= 1.83 and sees(at + UP * 0.13, f.torso.global_position):
				earth[f.get_instance_id()] = true
				note("anchored", f.get_instance_id())
		shut_wind(at, r, false)


func paint(out: Array) -> void: Nozzle.paint(out, self)
func glows() -> Array: return Nozzle.glow(self)
