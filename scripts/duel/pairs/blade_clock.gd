extends "res://scripts/duel/pairs/stored_hour.gd"
## The rims and hands use world time. The fighter crossing them lives on
## the slower hour lease. Every blade has to travel through actual skin.

const Dial := preload("res://scripts/duel/pairs/blade_clock_art.gd")
const Lane := preload("res://scripts/duel/pairs/scythe_lane.gd")
var _edge_spend := {}
var _cast_edges := {}


func _allowed(f: Fighter) -> bool:
	return super(f) and not _allied_summon(f)


func release_look() -> Dictionary:
	return {"chunks": Dial.GILT, "sparks": Dial.PALE, "light": Dial.PALE[2], "n": 13, "shape": "block"}


func _send(d: Vector3, k: float) -> void:
	var p := throw_body("time", budget * k, _contact.bind(k), _flight, ev.tip, d, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.can_sever = false
		p.kind = "blunt"


func _flight(t: float, _speed: float) -> Array:
	var out := []
	Dial.Clock.glass(out, Vector3.ZERO, Vector3.RIGHT, 0.18, t)
	for i in 3:
		var axis := Vector3.RIGHT.rotated(UP, TAU * i / 3.0 + t * 9.1)
		Dial.tooth(out, axis * 0.25, axis.cross(UP), -PI / 6.0, 0.17, t, 5)
	return out


func _pocket(a: Vector3, b: Vector3) -> Dictionary:
	var q := super(a, b)
	if not q.is_empty():
		q.knives = []
		var foot := ground(a)
		q.level = foot.y + float(cfg.waist_m) if foot.is_finite() else a.y
		for i in int(cfg.teeth):
			q.knives.append({"id": i, "done": false, "hit": {}, "dir": flat_aim(), "pos": Vector3.INF})
		cue("stone_whistle", a)
	return q


func _spot(q: Dictionary, i: int, t: float) -> Vector3:
	var phi := TAU * (t * float(cfg.turn_hz) + float(i) / float(cfg.teeth))
	var orbit := flat_aim().rotated(UP, phi)
	var side := flat_aim().cross(UP)
	var mid: Vector3 = q.a
	var h := float(q.level)
	var spin := float(cfg.orbit_m)
	var elapsed := clampf(t / float(cfg.window_s), 0.0, 1.0)
	match spec.form:
		"beam":
			var k := fposmod(elapsed * 1.8 + float(i) / 3.0, 1.0)
			return (q.a as Vector3).lerp(q.b, k) + side * (0.163 * sin(phi))
		"wall":
			mid = (q.a as Vector3).lerp(q.b, 0.5 + 0.497 * sin(phi * 0.61))
			spin = 0.42
		"burst":
			var phase := 0.5 - 0.48 * cos(TAU * elapsed)
			mid = (q.a as Vector3).lerp(q.b, phase)
			mid += side * ((i - 1) * (0.16 + phase * 1.39))
			spin = minf(0.43, 0.18 + phase)
		"nova":
			spin = 0.66 + (float(q.r) - 0.71) * (0.5 - 0.5 * cos(elapsed * TAU))
		"raise":
			h += (i - 1) * 0.51
			spin = 0.27 + 0.29 * sin(phi * 0.52)
		"rune":
			h = lerpf(h - 0.64, h, smoothstep(0.0, 0.58, elapsed))
			spin = 0.35 + cos(phi * 0.56) * 0.32
		_:
			# The outer and inner teeth sweep through the centre too.
			spin = 0.46 + 0.42 * sin(1.51 * phi)
			if spec.form == "imbue":
				spin *= 0.75
	mid.y = h
	return mid + orbit * spin


func _duck(f: Fighter) -> bool:
	return not f is Creature and f.torso.global_position.y - f.ground_level < f.torso_y * 0.8


func _wound(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, knife: Dictionary) -> void:
	if warded(f, d, at, "blades") or p.stone or SpellHits.turned_by_ice(p, "cut", "blades"):
		knife.done = true
		note("edge_stopped", at)
		cue("brand_clang", at)
		return
	var id := f.get_instance_id()
	var cap := budget * Tuning.f("combo.payload_share")
	var share_ := minf(cap / float(cfg.teeth), cap - float(_edge_spend.get(id, 0.0)))
	if share_ <= 0.05:
		return
	var first := not struck.has(id)
	var h := blow(f, p, at, d, share_, "blades", "cut")
	if h == null:
		return
	h.can_sever = false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"time_tooth", int(knife.id))
	h.set_meta(&"depth_k", by_size("depth"))
	SpellHits.set_cast(h, _cast_edges)
	SpellHits.set_edge(h, d.cross(UP).normalized() * float(cfg.edge_m) * 2.0)
	_edge_spend[id] = float(_edge_spend.get(id, 0.0)) + share_
	if first:
		pay_off(f, d, 1.04, Dial.flash(), "blades")
	burst_at.append({"at": at, "dir": d, "born": age})
	cue("impact_blades_body", at)
	note("crescent", id)


func _swing(q: Dictionary, blade_: Dictionary, a: Vector3, b: Vector3) -> void:
	var lane := Lane.new(a, b, float(cfg.edge_m), float(cfg.edge_band), a)
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not _allowed(f) or blade_.hit.has(id) or (int(q.single) != 0 and int(q.single) != id):
			continue
		if _duck(f):
			note("ducked", id)
			continue
		var first: VoxelPart
		var point := Vector3.INF
		var gap := INF
		for p: VoxelPart in f.parts:
			if not _live(p):
				continue
			var hit := lane.box(p.global_transform, p.half_ext)
			if not hit.is_finite() or a.distance_squared_to(hit) >= gap or not sees(a, hit) or not inside(q, hit, 0.05):
				continue
			first = p
			point = hit
			gap = a.distance_squared_to(hit)
		if first != null:
			blade_.hit[id] = true
			_wound(f, first, point, lane.d, blade_)
			if blade_.done:
				return


func _tick_blades(q: Dictionary) -> void:
	for b: Dictionary in q.knives:
		if b.done:
			continue
		var before: Vector3 = b.pos
		var at := _spot(q, int(b.id), age - float(q.born))
		b.pos = at
		if not before.is_finite() or at.is_equal_approx(before):
			continue
		# Never cut across the reset of a beam lane.
		if spec.form == "beam" and (at - before).dot(q.b - q.a) < 0.0:
			continue
		b.dir = before.direction_to(at)
		if not sees(before, at):
			b.done = true
			cue("brand_clang", before)
			note("edge_stopped", before)
			continue
		_swing(q, b, before, at)


func advance(dt: float) -> void:
	burst_at = burst_at.filter(func(s): return age - float(s.born) < float(cfg.breathe_s))
	for q: Dictionary in pockets:
		if age >= float(q.get("test_at", 0.0)):
			q.test_at = age + float(cfg.scan_s)
			_entries(q)
		_tick_blades(q)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school not in ["ice", "earth"]:
		return
	for q: Dictionary in pockets:
		for b: Dictionary in q.knives:
			var point: Vector3 = b.pos if b.pos.is_finite() else q.a
			if not b.done and at.distance_to(point) <= r + float(cfg.edge_m) and sees(at, point):
				b.done = true
				note("blunted", point)
				cue("brand_clang", point)


func paint(out: Array) -> void:
	Dial.dial(self, out)
