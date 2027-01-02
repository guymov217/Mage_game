extends "res://scripts/duel/pairs/lens_parade.gd"
## Illusion + Size: the size he sees is the opposite of the weight that comes. One thing like a pea is real: it lifts him off the
## floor and carries him away on his belly (true_push.gd). Behind it rolls a boulder twice as high as he, comes up to him, waits for
## him to be on his feet again, and only taps the hat off his head: it is a picture. Only the real one throws a
## shadow and draws a line in the dust. (lens_parade.gd, the parade of lenses, stays as it was under Fog Troupe.)
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Pea := preload("res://scripts/duel/pairs/pea_art.gd")
var balls: Array = []                # {at, way, mps, r, left, seed, born}: pictures of boulders
var pops_: Array = []                # {at, r, born}: a boulder that burst like a bubble
var blows: Array = []                # {at, born, way}: where the pea landed
var hats := {}                       # who has lost his to a picture
var weight := 1.0                    # reversed Size takes the true weight away
var tall := Vector3.INF              # the raised boulder of nothing
var carried: Array = []              # {f, way, born}: who flies now, with the pea still at his belt
var _dust_at := 0.0


func bolt() -> void:
	super()
	for p: SolidPieces.Piece in thrown:
		p.radius = float(cfg.pea_m)
		p.clash_r = p.radius + 0.02
		p.size_m = p.radius * 2.0
	# The boulder swells out of the wand and rolls after the pea, over the floor.
	_ball(ev.tip, flat_aim(), float(cfg.giant_mps), float(cfg.giant_m), float(cfg.far_m))
	balls[-1]["giant"] = true
	balls[-1].left = maxf(1.0, float(balls[-1].left) - float(cfg.giant_m))


func burst() -> void:
	super()
	var sizes: Array = cfg.boulders
	for i in 3:
		_ball(ev.tip, flat_aim().rotated(UP, deg_to_rad((i - 1) * 24.0)), float(cfg.speed_mps) * 0.8, float(sizes[i]) * 0.8, float(cfg.burst_m))


func _ball(at: Vector3, way: Vector3, mps: float, r: float, far: float) -> void:
	var q := PhysicsRayQueryParameters3D.create(at, at + way * far, MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	balls.append({"at": at, "way": way, "mps": mps, "r": r, "left": far if hit.is_empty() else at.distance_to(hit.position), "seed": balls.size() + cast_id, "born": age})


func nova() -> void:
	super()
	cue("sand_blown", feet_point())


func raise() -> void:
	super()
	tall = spot_ahead()


func imbue() -> void:
	# (The robe's three images: a small one, a big one, a giant. Itself is as it is.)
	real_index = 0
	masks = [1, 2, 3]
	scales = [1.0, 0.296, 1.845, 2.69]
	super()


# ------------------------------------------------------------------------------------------------ what a picture does

## A boulder of nothing: it goes soft on him with a small pop, and his hat goes with it.
func _tap(f: Fighter, at: Vector3, way: Vector3) -> void:
	note("tapped", f.get_instance_id())
	cue("bubble_pop", at)
	if f is Creature or not is_instance_valid(f.head) or f.head.freeze or f.head.severed:
		return
	f.head.apply_central_impulse(way * float(cfg.tap_J))
	if hats.has(f.get_instance_id()):
		return
	hats[f.get_instance_id()] = true
	for w: Wizard in court.wizards:
		if is_instance_valid(w) and w.f == f and is_instance_valid(w.hat) and not w.hat.flown:
			w.hat.fly()
			note("hat_off", f.get_instance_id())


## It is as large as it is by now (the giant swells on the way).
func size_of(b: Dictionary) -> float:
	return float(b.r) * (lerpf(0.12, 1.0, smoothstep(0.0, 0.55, age - float(b.born))) if b.has("giant") else 1.0)


## The giant rolls on the floor, and never over a man who lies: it stops before him and waits until he stands.
func _giant(b: Dictionary, dt: float) -> float:
	var r := size_of(b)
	var foot := ground(b.at + UP * 0.4)
	if foot.is_finite():
		b.at.y = lerpf(b.at.y, foot.y + r, minf(1.0, dt * 14.0))
	var pace := 1.0
	for f: Fighter in others():
		if f is Creature or not is_instance_valid(f.torso) or f.state == "stand":
			continue
		var gap := (f.torso.global_position - (b.at as Vector3)).slide(UP)
		if gap.dot(b.way) > 0.0 and gap.slide(b.way).length() < r:
			pace = minf(pace, clampf((gap.length() - r - float(cfg.giant_wait_m)) * 0.8, 0.0, 1.0))
	b["waits"] = pace < 0.1
	if pace < 0.1:
		note("waits")
		b["waited"] = float(b.get("waited", 0.0)) + dt
		if float(b.waited) > 3.0:
			b.left = 0.0
	b["turn"] = float(b.get("turn", 0.0)) + float(b.mps) * pace * dt / maxf(0.2, r)
	return pace


func _roll(dt: float) -> void:
	for b: Dictionary in balls.duplicate():
		var pace := _giant(b, dt) if b.has("giant") else 1.0
		var step_ := minf(float(b.mps) * pace * dt, float(b.left))
		var from: Vector3 = b.at
		b.at = from + (b.way as Vector3) * step_
		b.left = float(b.left) - step_
		var met: Fighter = null
		for f: Fighter in others():
			if not is_instance_valid(f.torso) or DuelDodge.passing(f) or f.untouchable:
				continue
			var c := f.torso.global_position + UP * 0.2
			if Geometry3D.get_closest_point_to_segment(c, from, b.at).distance_to(c) < size_of(b) + 0.25 and not (b.has("giant") and not told.has("pressure") and not thrown.is_empty() and thrown[0].in_flight()):
				met = f
				break
		if met != null or float(b.left) <= 0.001:
			balls.erase(b)
			pops_.append({"at": b.at, "r": size_of(b), "born": age, "way": b.way, "soft": met != null, "turn": float(b.get("turn", 0.0))})
			if met != null:
				_tap(met, b.at, b.way)
			else:
				cue("bubble_pop", b.at)


# ------------------------------------------------------------------------------------------------ what the pea does

func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, frozen: bool) -> bool:
	if spec.form == "bolt" and not balls.is_empty():
		Push.keep_hat(self, f, 0.2)
	return super(f, p, at, way, frac, frozen)


func _speed() -> float:
	return float({"burst": cfg.burst_mps, "beam": cfg.beam_mps, "wall": cfg.wall_mps, "nova": cfg.nova_mps, "rune": cfg.rune_mps, "raise": cfg.post_mps}.get(spec.form, cfg.pea_mps)) * weight


func _way(f: Fighter, axis: Vector3) -> Vector3:
	match spec.form:
		"rune":
			return (UP + axis * 0.12).normalized()
		"wall":
			# Back the way he came from.
			var line := flat_aim()
			var side := (f.torso.global_position - (fields[0].at as Vector3)).dot(line) if not fields.is_empty() else 0.0
			var v := f.torso.linear_velocity.slide(UP).dot(line)
			var back := -signf(v) if absf(v) > 0.4 else (signf(side) if absf(side) > 0.05 else 1.0)
			return (line * back + UP * 0.35).normalized()
		"nova":
			return (axis + UP * 0.3).normalized()
		"bolt":
			return (axis + UP * 0.8).normalized()     # (off the floor, for all to see)
	return (axis + UP * 0.42).normalized()


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var part := _accepted_section(q)
		var f: Fighter = q.f
		if part == null or f.untouchable or not BodyStep.hostile(self, f):
			continue
		var axis: Vector3 = q.axis
		if axis.is_zero_approx():
			axis = flat_aim()
		var way := _way(f, axis)
		var flies: bool = not f is Creature and not Knockback.guarded(f) and _speed() > 2.0 and home.room.yields(f) > 0.0 and RuneTrap.claim_control(f, float(cfg.fly_s))
		if flies:
			flies = Push.launch(self, f, way * _speed(), float(cfg.down_s))
		pay_off_at(f, axis, (0.2 if flies else float(cfg.push_mps) * weight * sqrt(float(q.frac))) / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.touch(), "illusion", part, q.at)
		if flies:
			note("lifted_off", Push.speed(self, f, _speed()))
			carried.append({"f": f, "way": axis, "born": age})
		_land(q.at, axis)
		note("pressure", f.get_instance_id())
		note("scale_hit", weight)
		if spec.form == "imbue":
			note("returned", f.get_instance_id())


func _land(at: Vector3, way: Vector3) -> void:
	blows.append({"at": at, "born": age, "way": way})
	splash(at, -way, 18, 4.2, 0.05, [Art.LILAC[2], Art.LILAC[3], Color("8d8a86")], 0.5)
	cue("impact_stone", at)
	cue("blast_out", at)
	cue("ground_crack", at)


func on_surface(hit: Dictionary, k: float) -> void:
	super(hit, k)
	_land(hit.at, hit.normal * -1.0 if hit.has("normal") else flat_aim())


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	var warded_: bool = (p.ward_hit or hit.get("ward", false)) and not told.has("ward") and hit.get("first", false)
	super(p, hit)
	if not warded_:
		return
	# The Ward holds the pea, and is driven back by it, and he with it.
	for f: Fighter in others():
		if is_instance_valid(f.torso) and not f is Creature and f.torso.global_position.distance_to(p.pos) < 1.7:
			var v := flat_aim() * Push.speed(self, f, float(cfg.ward_mps) * weight)
			f.reel(v, 0.35)
			note("ward_pushed", f.get_instance_id())
			_land(p.pos, flat_aim())
			return


func upkeep(dt: float) -> void:
	super(dt)
	_roll(dt)
	# (The hat is the boulder's: whoever the pea carried off keeps it on until then.)
	if spec.form == "bolt" and not balls.is_empty():
		for f: Fighter in others():
			if struck.has(f.get_instance_id()):
				Push.keep_hat(self, f, 0.2)
	pops_ = pops_.filter(func(q): return age - float(q.born) < pop_s(q))
	carried = carried.filter(func(q): return is_instance_valid(q.f) and is_instance_valid(q.f.torso) and age - float(q.born) < float(cfg.fly_s))
	blows = blows.filter(func(q): return age - float(q.born) < 0.5)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and age >= _dust_at:
			_dust_at = age + 0.02
			var foot := ground(p.pos)
			if foot.is_finite():
				fling(foot + UP * 0.04, UP * 0.7, 0.045, Color("b9ae9c"), 0.0, 0.7)
	# The great slow ring of the Nova stirs hats and nothing else.
	if spec.form == "nova" and age < 1.1:
		var r := age * float(cfg.slow_ring_mps)
		for f: Fighter in others():
			if flat_gap(f, burst_origin if burst_origin != Vector3.ZERO else feet_point()) < r and not hats.has(f.get_instance_id()):
				_tap(f, f.torso.global_position, flat_aim())
	# Nobody passes the pebble: what comes at it within a metre is held off, weight and all.
	if spec.form == "raise" and tall.is_finite() and not fields.is_empty():
		for f: Fighter in others():
			if not eligible(f) or f is Creature or flat_gap(f, tall) > float(cfg.hold_off_m):
				continue
			var out := (f.torso.global_position - tall).slide(UP).normalized()
			var inward := -f.torso.linear_velocity.dot(out)
			if inward > -0.6:
				Push.kick(f, out * minf(inward + 0.6, 60.0 * dt) * clampf(float(home.room.yields(f)), 0.0, 1.0))
				note("held_off", f.get_instance_id())


## A large one sags against him like a pillow before it goes.
func pop_s(q: Dictionary) -> float:
	return 0.75 if q.get("soft", false) and float(q.r) > 1.2 else 0.35


func extra() -> bool:
	return super() or not carried.is_empty() or not balls.is_empty() or not pops_.is_empty() or not blows.is_empty()


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school != "size":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + 0.4:
			weight = float(cfg.light_k)
			note("weight_gone")
	for q: Dictionary in fields + marks + ([] if trap.is_empty() else [trap]):
		if q.at.distance_to(at) <= r + float(q.r):
			weight = float(cfg.light_k)
			note("weight_gone")


func _lights(at: Vector3, r: float) -> void:
	for b: Dictionary in balls:
		if (b.at as Vector3).distance_to(at) <= r + size_of(b):
			_expose()
			return
	super(at, r)


func _expose() -> void:
	for b: Dictionary in balls:
		pops_.append({"at": b.at, "r": size_of(b), "born": age})
	balls.clear()
	super()


func stop_all() -> void:
	super()
	balls.clear()


func paint(out: Array) -> void:
	Pea.show(self, out)
