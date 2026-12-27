extends "res://scripts/duel/pairs/optical_field.gd"
## Glitter catches motion, not a silhouette. Eddies use the measured
## displacement of solid bodies, thrown matter and loose scenery.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
var wind: Gale
var lanes := []
var wakes := []
var last := {}
var _span := 0.0


func start() -> void:
	_span = Tuning.f("combo.air_light.linger_s")
	wind = Gale.new(self, float(cfg.front_mps))
	wind.on_body = _pass
	super()


func _blow(a: Vector3, d: Vector3, arc: float, r: float) -> void:
	var g := wind.blow(a, d, arc, r, float(cfg.blow_s))
	g.aimed = true
	cue("snow_wind", a)
	note("gust", a)


func bolt() -> void:
	_blow(ev.tip, ev.aim_dir, float(cfg.cone_deg), float(cfg.cone_m))
	leave(ev.tip, ev.tip + ev.aim_dir * float(cfg.cone_m), "bolt")


func burst() -> void:
	_blow(ev.tip, ev.aim_dir, float(cfg.burst_deg), float(cfg.burst_m))
	leave(ev.tip, ev.tip + ev.aim_dir * float(cfg.burst_m), "burst")


func nova() -> void:
	var a := source.torso.global_position
	_blow(a, flat_aim(), 180.0, float(cfg.nova_m))
	leave(a, a, "nova")


func _pass(f: Fighter, way: Vector3, k: float, _dt: float, g: Dictionary) -> void:
	if not eligible(f) or struck.has(f.get_instance_id()):
		return
	for p: Vector3 in meets_at(f, g.from, g.dir, g.far):
		if float(wind.at(g, p)[0]) <= 0.0 or not sees(g.from, p):
			continue
		var part := brushes(f, p, 0.31) if f is Creature else f.torso
		if contact(f, part, p, way, k) and not in_shade(p) and not in_shade(g.from) and age >= _muted:
			Flash.flash(self, g.from, float(g.far) + 1.08, float(cfg.flash_s) * Tuning.f("combo.payload_share"), 1.0, false, f)
			waves.append({"at":p, "r":0.81, "born":age})
			cue("snow_glint", p)
		return


func _ray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < _beam_tick:
		return
	_beam_tick = age + float(cfg.beam_tick)
	var at: Vector3 = jet.from
	var reach := at.distance_to(jet.to)
	if reach > 0.1:
		_blow(at, jet.dir, 5.1, minf(float(cfg.beam_m), reach + 0.56))
		leave(at, jet.to, "beam")


func leave(a: Vector3, b: Vector3, kind: String) -> void:
	var r := 1.51
	var end := b
	if kind in ["bolt", "burst"]:
		var query := PhysicsRayQueryParameters3D.create(a, b, MASK)
		end = get_world_3d().direct_space_state.intersect_ray(query).get("position", b)
		r = 1.81 if kind == "burst" else 2.12
	elif kind == "nova":
		r = float(cfg.nova_m)
	elif kind == "raise":
		r = float(cfg.pillar_m)
	elif kind == "beam":
		r = 0.93
		if not lanes.is_empty() and end.distance_to(lanes[-1].b) <= 0.49:
			lanes[-1].end = age + _span
			return
	if lanes.size() >= 9:
		lanes.pop_front()
	lanes.append({"a":a, "b":end, "r":r, "kind":kind, "born":age, "end":age + _span})


func _inside(q: Dictionary, p: Vector3) -> bool:
	var a: Vector3 = q.a
	var b: Vector3 = q.b
	var r := float(q.r)
	if q.kind == "nova":
		var gap := (a - p).slide(UP).length()
		return absf(p.y - a.y) < 1.48 and absf(gap - r * 0.69) < 1.16 and sees(a, p)
	if q.kind in ["bolt", "burst"]:
		var along := (p - a).dot(a.direction_to(b))
		if along < 0.0 or along > minf(a.distance_to(b), (age - float(q.born)) * float(cfg.front_mps) + 0.45):
			return false
		r = lerpf(0.36, r, clampf(along / maxf(0.1, a.distance_to(b)), 0.0, 1.0))
	var origin := a if a == b else Geometry3D.get_closest_point_to_segment(p, a, b)
	return origin.distance_to(p) <= r and sees(origin, p) and sees(a, origin)


func _follow(key: int, p: Vector3, f: Fighter = null) -> void:
	var old: Vector3 = last.get(key, p)
	last[key] = p
	var v := p - old
	if v.length() < maxf(float(cfg.step_m), float(cfg.scan_s) * float(cfg.min_mps)) or v.length() > 2.25:
		return
	for q: Dictionary in lanes:
		if not _inside(q, p) or in_shade(p):
			continue
		if wakes.size() >= int(cfg.wake_cap):
			wakes.pop_front()
		wakes.append({"at":p, "dir":v.normalized(), "speed":v.length(), "born":age, "end":age + float(cfg.wake_s)})
		if is_instance_valid(f):
			keep(f, float(cfg.wake_s))
			if not told.has("wake"):
				note("wake", f)
		elif not told.has("solid"):
			note("solid", p)
		break


func scan() -> void:
	lanes = lanes.filter(func(q): return age < q.end)
	wakes = wakes.filter(func(q): return age < q.end)
	if lanes.is_empty():
		last.clear()
		return
	for f: Fighter in others() + [source]:
		if not is_instance_valid(f) or not home.can_hit(f) or f.torso.collision_layer == 0 or blocked.has(f.get_instance_id()):
			continue
		_follow(f.get_instance_id(), f.torso.global_position, f)
	for p: SolidPieces.Piece in court.solid.live():
		if (p.in_flight() or p.state == SolidPieces.LOOSE) and not p.energy and p.school not in ["shadow", "illusion", "light"]:
			_follow(p.get_instance_id(), p.pos)
	for b: Variant in Breakable.pieces:
		if is_instance_valid(b) and b is Breakable.Piece and not b.freeze and b.collision_layer != 0 and b.is_inside_tree() and court.is_ancestor_of(b):
			_follow(b.get_instance_id(), b.global_position)


func work(dt: float) -> void:
	if not retired:
		wind.step(dt)
	super(dt)


func busy() -> bool:
	return super() or not wind.gusts.is_empty() or not lanes.is_empty() or not wakes.is_empty()


func retire() -> void:
	super()
	wind.gusts.clear()
	lanes.clear()
	wakes.clear()
	last.clear()


func paint(out: Array) -> void:
	super(out)
	for g: Dictionary in wind.gusts:
		var at: Vector3 = g.from
		var front := wind.head(g)
		for i in 11:
			var angle := TAU * i / 11.0 if g.ring else (i - 5.0) * float(g.half) / 5.0
			var way: Vector3 = g.dir.rotated(UP, angle)
			var tip := at + way * front
			if sees(at, tip):
				for j in 4:
					out.append(VoxelShape.cube(tip - way * j * 0.154 + UP * (0.128 * sin(i * 2.12 + j * 0.63)), 0.137 - j * 0.021, Art.WHITE if j == 0 else Art.SUN, 0.76))
	for e: Dictionary in lanes:
		var k := smoothstep(0.0, 0.31, float(e.end) - age)
		var a: Vector3 = e.a
		var b: Vector3 = e.b
		var side := flat_aim().cross(UP)
		for i in (21 if lanes.size() > 3 else 52):
			var u := fposmod(i * 0.618 + age * 0.071, 1.0)
			var r := float(e.r)
			if e.kind in ["bolt", "burst"]:
				r = lerpf(0.36, r, u)
				if a.distance_to(b) * u > (age - float(e.born)) * float(cfg.front_mps):
					continue
			var p := a.lerp(b, u) + side * (sin(i * 3.65) * r * 0.76) + UP * r * cos(2.41 * i + age * 0.54) * 0.49
			if e.kind == "nova":
				p = a + side.rotated(UP, i * 2.4) * r * (0.68 + 0.16 * sin(i * 2.71)) + UP * sin(i + age * 0.41)
			out.append(VoxelShape.cube(p, k * (0.053 + 0.02 * cos(age * 1.79 + i)), Art.SUN if i % 4 else Art.WHITE, 0.74))
	for e: Dictionary in wakes:
		var k := clampf((age - float(e.born)) / float(cfg.wake_s), 0.0, 1.0)
		var d: Vector3 = e.dir
		var side := d.cross(UP).normalized()
		for i in 7:
			var angle := TAU * i / 7.0 + k * 3.5
			var p: Vector3 = e.at - d * (k * 0.58 + i * 0.03) + (side * cos(angle) + UP * sin(angle)) * (0.14 + 0.37 * k)
			out.append(VoxelShape.cube(p, (1.0 - k) * 0.115, Art.SUN if i % 2 else Art.SKY, 1.23))
