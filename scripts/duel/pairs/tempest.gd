extends "res://scripts/duel/pairs/pair_forms.gd"
## Air then Lightning. First the moving pressure front. Its own volume
## is the conductor. No seek, no incidental metal or water targets.
const Wind := preload("res://scripts/duel/pairs/gale.gd")
const Earth := preload("res://scripts/duel/pairs/ground_arc.gd")
const Arc := preload("res://scripts/duel/pairs/arc_path.gd")
const Metal := preload("res://scripts/duel/pairs/pulse_arc.gd")
const Art := preload("res://scripts/duel/pairs/tempest_art.gd")
var wind: Wind
var columns := []
var arcs := []
var path := []
var lane := {}
var _chain := {}
var _reply := {}
var _shocks := []
var _sample := 0.0


func start() -> void:
	wind = Wind.new(self, float(cfg.speed_mps))
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.MIST, Art.ICE], "sparks": [Art.HOT], "light": Art.HOT, "n": 15}


func busy() -> bool:
	return not _shocks.is_empty() or not wind.gusts.is_empty() or not arcs.is_empty() or not columns.is_empty() or not _reply.is_empty()


func _gust(at: Vector3, dir: Vector3, half: float, reach: float, duration: float) -> Dictionary:
	var g := wind.blow(at, dir, half, reach, duration)
	g.aimed = true
	g.armed = true
	g.previous = Vector3.INF
	g.count = 0
	note("gust", at)
	cue("snow_wind", at)
	return g


func bolt() -> void:
	_gust(ev.tip, ev.aim_dir, float(cfg.half_deg), float(cfg.range_m), float(cfg.blow_s))


func burst() -> void:
	_gust(source.torso.global_position, flat_aim(), 180.0, float(cfg.burst_m), float(cfg.burst_s))


func nova() -> void:
	_gust(source.torso.global_position, flat_aim(), 180.0, spec.radius_m, float(cfg.nova_s))


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func wall() -> void:
	var mid := spot_ahead()
	if mid.is_finite():
		for base: Vector3 in row(int(cfg.wall_n), spec.radius_m):
			if sees(mid + UP * 0.16, base + UP * 0.16):
				columns.append(base)
		_stand(mid)


func raise() -> void:
	var mid := spot_ahead()
	if mid.is_finite():
		columns.append(mid)
		_stand(mid)


func _stand(mid: Vector3) -> void:
	lasting = true
	_chain = {"from": mid + UP * 0.79, "count": 0, "previous": Vector3.INF, "armed": true}
	note("curtain" if spec.form == "wall" else "vortex", mid)
	cue("snow_wind", mid)


func imbue() -> void:
	set_coat(_answer)
	cue("charge_hum_rise", source.torso.global_position)


func _answer(h: HitEvent, sleeve: VoxelPart) -> void:
	if not retired and coat > 0.0 and is_instance_valid(sleeve):
		_arm(sleeve.global_position, -h.velocity.normalized())


func _arm(at: Vector3, dir: Vector3) -> void:
	# Hits are draining when this runs. Take the sleeve immediately and
	# let the ordinary next physics update give the assailant its gust.
	_reply = {"at": at, "dir": dir if not dir.is_zero_approx() else flat_aim()}
	coat = 0.0
	note("burst_coat")


func _release() -> void:
	var q := _reply
	_reply = {}
	if not home.live() or not is_instance_valid(source) or not source.alive:
		return
	_gust(q.at, q.dir, float(cfg.coat_deg), float(cfg.coat_m), float(cfg.blow_s))
	note("aim", q.dir)
	note("charges", 1)


func _stream(dt: float) -> void:
	var ray := stream(dt)
	if ray.is_empty():
		if not lane.is_empty():
			wind.still(lane)
			lane = {}
		return
	if lane.is_empty():
		lane = _gust(ray.from, ray.dir, float(cfg.beam_deg), float(cfg.beam_m), spec.duration_s)
	lane.from = ray.from
	lane.dir = ray.dir


func _eligible(f: Fighter) -> bool:
	var id := f.get_instance_id()
	return not struck.has(id) and not blocked.has(id) and not DuelDodge.passing(f)


## Gale handles the travelling head and tail. Also clip the first half
## metre exactly. A wet sleeve just outside the cone gets no fringe hit.
func inside(g: Dictionary, pos: Vector3) -> bool:
	var rel := pos - (g.from as Vector3)
	if not g.ring and rel.length_squared() > 0.0001 and rel.angle_to(g.dir) > float(g.half):
		return false
	return float(wind.at(g, pos)[0]) > 0.0


func _front(g: Dictionary) -> void:
	var targets := []
	var origin: Vector3 = g.from
	for f: Fighter in others():
		if not _eligible(f):
			continue
		for pos: Vector3 in meets_at(f, origin, g.dir, float(g.far)):
			if not inside(g, pos) or not sees(origin, pos):
				continue
			var gust := wind.at(g, pos)
			var dir: Vector3 = gust[1]
			if spec.form == "burst":
				dir = (dir + dir.cross(UP) * 0.72).normalized()
			elif spec.form == "rune":
				dir = (UP + dir * 0.62).normalized()
			targets.append({"f": f, "at": pos, "from": origin, "way": dir, "k": gust[0], "distance": origin.distance_to(pos)})
			break
	_sweep(g, targets)


func _column(at: Vector3) -> Vector3:
	var radius := float(cfg.wall_half_m if spec.form == "wall" else cfg.vent_m)
	var height := float(cfg.wall_h if spec.form == "wall" else cfg.vent_h)
	var closest := Vector3.INF
	for base: Vector3 in columns:
		var delta := at - base
		var gap := delta.slide(UP).length()
		if gap > radius or delta.y > height or delta.y < -0.07:
			continue
		var eye := base + UP * clampf(delta.y, 0.11, height)
		# A runner's ground sample may rest on the walkable surface.
		# Keep the ray above that surface without skipping intervening cover.
		if sees(eye, at + UP * maxf(0.0, 0.025 - delta.y)):
			radius = gap
			closest = eye
	return closest


func _watch() -> void:
	if spec.form == "raise" and age < float(cfg.vent_s):
		return
	var targets := []
	for f: Fighter in others():
		if not _eligible(f):
			continue
		var pos := skin_at(f, _chain.from)
		var eye := _column(pos)
		if not eye.is_finite():
			continue
		var dir := eye.direction_to(pos).slide(UP).normalized()
		if dir.is_zero_approx():
			dir = flat_aim()
		if spec.form == "wall":
			dir = flat_aim() * (-1.0 if dir.dot(flat_aim()) < 0.0 else 1.0)
		else:
			dir = (dir + dir.cross(UP) * 0.42 + UP * 0.63).normalized()
		targets.append({"f": f, "at": pos, "from": eye, "way": dir, "k": 0.91,
			"distance": ev.tip.distance_to(pos)})
	_sweep(_chain, targets)


## A lane can be steered. A new connection never follows an old point
## that is now outside it. In a broken wall a missing bay breaks a link.
func _can_link(g: Dictionary, a: Vector3, b: Vector3) -> bool:
	if not a.is_finite() or not sees(a, b):
		return false
	if g.has("dir"):
		return inside(g, a)
	var n := maxi(1, ceili(a.distance_to(b) / 0.34))
	for i in n:
		if not _column(a.lerp(b, float(i) / n)).is_finite():
			return false
	return true


func _sweep(g: Dictionary, targets: Array) -> void:
	targets.sort_custom(func(a, b): return a.distance < b.distance)
	for q: Dictionary in targets:
		var f: Fighter = q.f
		var pos: Vector3 = q.at
		var way: Vector3 = q.way
		var p: VoxelPart = brushes(f, pos, 0.28) if f is Creature else f.torso
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		if way.is_zero_approx():
			way = flat_aim()
		if warded(f, way, pos, "air"):
			continue
		var k := clampf(float(q.k) * sqrt(spec.power), 0.48, 1.0)
		var h := blow(f, p, pos, way, budget * float(cfg.pressure_k) * k, "air", "blunt")
		if h == null:
			continue
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		eats(h, float(cfg.scar_m) * sqrt(k))
		var push := way
		if spec.form == "rune":
			push = (way + flat_aim() * 0.44).normalized()
		pay_off(f, push, float(cfg.recoil_mps) * k, Art.squall(), "air")
		note("pressure", f)
		if not g.armed:
			continue
		var from: Vector3 = g.previous if _can_link(g, g.previous, pos) else q.from
		var rod := Earth.stop(court, from, pos)
		if rod.is_finite():
			_trace(from, rod, false)
			note("grounded", rod)
			g.previous = Vector3.INF
			continue
		var conductor := Arc.wet(self, f) or Metal.conductive(self, f)
		var boost := float(cfg.conduct_k) if conductor else 1.0
		var share_k := Tuning.f("combo.payload_share") if g.count == 0 else Tuning.f("combo.chain_link_share")
		var power := k * share_k * boost
		# HitQueue merges two blows of the same cast on the same limb
		# within one step. Tag the exposed material now and seat the
		# electric contact after the pressure front has drained.
		_shocks.append({"p": p, "f": f, "at": p.to_local(pos), "way": way, "power": power,
			"index": g.count, "from": from, "to": pos, "boost": conductor})
		g.previous = pos
		g.count += 1


func _discharge() -> void:
	for q: Dictionary in _shocks:
		var f: Fighter = q.f
		var p: VoxelPart = q.p
		if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed:
			continue
		var power: float = q.power
		var pos := p.to_global(q.at)
		var j := blow(f, p, pos, q.way, budget * float(cfg.arc_k) * power, "lightning", "burn", float(cfg.heat) * power)
		if j == null:
			continue
		j.set_meta(&"bone_safe", true)
		j.set_meta(&"school_trial", true)
		j.set_meta(&"tempest_link", q.index)
		j.charge_e = float(cfg.charge) * power
		var secs := float(cfg.limp_s) * float(home.room.dazes(f)) * (1.0 if q.index == 0 else 0.72)
		if not Knockback.guarded(f) and RuneTrap.claim_control(f, secs):
			f.stagger = maxf(f.stagger, secs)
			note("limp", f)
		_trace(q.from, q.to, true)
		path.append({"f": f, "a": q.from, "b": q.to, "boost": q.boost, "power": power})
		note("links", path.size())
		cue("fuse_spit", pos)
	_shocks.clear()


func _trace(a: Vector3, b: Vector3, reached: bool) -> void:
	arcs.append({"from": a, "to": b, "born": age, "live": reached})
	splash(b, UP, 11, 3.8, 0.053, [Art.MIST, Art.HOT], 0.76)


func work(dt: float) -> void:
	arcs = arcs.filter(func(a): return age - a.born < float(cfg.after_s))
	if retired:
		columns.clear()
		_shocks.clear()
		wind.gusts.clear()
		_reply.clear()
		held = -1.0
		coat = 0.0
		return
	if not _shocks.is_empty():
		_discharge()
	if age >= spec.duration_s:
		columns.clear()
	if coat > 0.0 and source.grabbed_by is Fighter:
		_arm(source.torso.global_position, source.torso.global_position.direction_to(source.grabbed_by.torso.global_position))
	if not _reply.is_empty():
		_release()
	_stream(dt)
	var caught := sprung()
	if caught != null:
		_gust(trap.at + UP * 0.13, UP, 180.0, float(trap.r) + 0.38, float(cfg.blow_s))
		trap.clear()
	wind.step(dt)
	for g: Dictionary in wind.gusts:
		_front(g)
	if not columns.is_empty() and age >= _sample:
		_sample = age + float(cfg.trim_s)
		_watch()


## Earth cuts only the reached flow. A curtain can be breached one bay
## at a time. GroundArc.stop handles the other cast's actual electrodes.
func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "earth":
		return
	var cut := false
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		cut = true
	if coat > 0.0 and is_instance_valid(source) and at.distance_to(source.torso.global_position) <= r:
		coat = 0.0
		cut = true
	for base: Vector3 in columns.duplicate():
		var height := float(cfg.wall_h if spec.form == "wall" else cfg.vent_h)
		var nearest := Geometry3D.get_closest_point_to_segment(at, base, base + UP * height)
		if at.distance_to(nearest) <= r and sees(nearest, at):
			columns.erase(base)
			cut = true
	for g: Dictionary in wind.gusts.duplicate():
		if inside(g, at) and sees(g.from, at):
			wind.gusts.erase(g)
			if spec.form == "beam":
				held = -1.0
				lane = {}
			cut = true
	if cut:
		cue("impact_earth", at)
		note("grounded", at)


func hazard(at: Vector3) -> Vector3:
	if not columns.is_empty():
		return _column(at)
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for g: Dictionary in wind.gusts:
		if inside(g, at) and sees(g.from, at):
			return g.from
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	return [] if arcs.is_empty() else [{"at": arcs.back().to, "c": Art.HOT, "e": 1.18, "r": 1.73}]
