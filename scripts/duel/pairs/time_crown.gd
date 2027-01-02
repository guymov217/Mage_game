extends "res://scripts/duel/pairs/tide_clock.gd"
## A splash that stops as it opens. Whatever is in the air when it reaches the standing water stops in it: a shot, a broken
## plate, a man who was thrown. When the water moves again, everything goes on in the same instant, each at its own old speed.
## The floor is free: nobody who walks is held. Ice ends it for good and breaks what hangs in it; chaos sends each its own way.
const Held := preload("res://scripts/duel/pairs/held_air.gd")
const Crown := preload("res://scripts/duel/pairs/crown_art.gd")
const Clear := preload("res://scripts/duel/pairs/clear_matter.gd")
var air: Held
var _toss := {}                       # who was tossed off a rune, and when he hangs
var _pane := 0.0                      # an Imbue stops one shot
var _looks := {}                      # pocket id -> {node, cells(u, fall), born, end}
var _wet: Node = null
var _hushed := false


func start() -> void:
	air = Held.new(self)
	super()


func form_row() -> Dictionary:
	return cfg.forms[spec.form]


func radius() -> float:
	return float(form_row().r)


func factor() -> float:
	return Tuning.f("combo.time_crown.slow")


## The water is as tall as its form and stands on the floor when the floor is near.
func _pocket(a: Vector3, b: Vector3) -> Dictionary:
	if spec.form == "beam" and a != b:
		b = a + (b - a).limit_length(float(cfg.beam_wall_m))
	var q := super(a, b)
	if q.is_empty():
		return q
	var row_ := form_row()
	var foot := ground(q.a)
	q["tall"] = float(row_.tall)
	q["low"] = foot.y if foot.is_finite() and q.a.y - foot.y < 1.45 else minf(a.y, b.y) - float(row_.tall) * 0.45
	if spec.form == "beam":
		q.low = minf(a.y, b.y) - float(row_.tall) * 0.6
	q.end = age + float(row_.s)
	_dress(q)
	air.take(q, float(row_.man_s))
	if not _hushed:
		_hushed = true
		cue("snow_glint", q.a)
	return q


## Where the water stands: round its spine, from its foot to its points.
func inside(q: Dictionary, p: Vector3, pad: float) -> bool:
	if p.y < float(q.low) - 0.12 - pad or p.y > float(q.low) + float(q.tall) + pad:
		return false
	var a := Vector2(q.a.x, q.a.z)
	var b := Vector2(q.b.x, q.b.z)
	var at := Vector2(p.x, p.z)
	var near_ := a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(at, a, b)
	return at.distance_to(near_) <= float(q.r) + pad


func prepare(f: Fighter, p: VoxelPart, h: HitEvent, axis: Vector3, k: float, q: Dictionary) -> void:
	h.wet = 0.5 * clampf(spec.power * k, 0.16, 1.0)
	if not q.is_empty():
		q["mark"] = f
		q["side"] = p
		q["dir"] = axis
		q["k"] = k
		q["wet"] = h.wet
		_sync(0.0)
	if spec.form in ["rune", "raise"] and not f is Creature and not Knockback.guarded(f) and f.state == "stand" and f.on_ground:
		_toss[f.get_instance_id()] = {"f": f, "q": q, "t": age + 0.02}


func stations(at: Vector3) -> void:
	_pocket(at, at)
	_sync(0.0)


func answer() -> void:
	var at := source.torso.global_position
	_pocket(at, at)
	_sync(0.0)


func _still(q: Dictionary) -> bool:
	if not is_instance_valid(q.mark) or not _allowed(q.mark):
		return false
	var f: Fighter = q.mark
	if Knockback.guarded(f) or (f is Creature and (f as Creature).reactor() != null and (f as Creature).reactor().guarded()):
		return false
	var place := skin_at(f, q.a)
	return place.distance_to(q.a) <= float(q.r) and sees(q.a, place)


func advance(dt: float) -> void:
	for q: Dictionary in pockets:
		if q.has("mark") and not _still(q):
			q.erase("mark")
			note("escaped", q.a)
	_open_in_the_air()
	_lift(dt)
	_guard_him()
	_age_looks()
	for q: Dictionary in pockets:
		air.take(q, float(form_row().man_s), _toss)
	air.step(dt)


## Shot at something that flies: the water opens round it, no wall or body needed.
func _open_in_the_air() -> void:
	if spec.form not in ["bolt", "burst"]:
		return
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.contacts > 0:
			continue
		var ahead := p.pos + p.vel.normalized() * radius() * 0.55
		var met := Vector3.INF
		for o: SolidPieces.Piece in court.solid.pieces:
			if o.state == SolidPieces.FLY and o.cast != cast_id and o.caster != source and o.vel.length() > 2.0 and o.pos.distance_to(ahead) < radius() * 0.8 and (o.vel - p.vel).dot(o.pos - p.pos) < 0.0:
				met = o.pos
				break
		if not met.is_finite():
			for f: Fighter in others():
				if Held._flies(f) and not f is Creature and not friend(f) and f.torso.global_position.distance_to(p.pos) < radius() * 0.75:
					met = f.torso.global_position
					break
		if met.is_finite():
			p.state = SolidPieces.GONE
			_pocket(met, met)
			note("caught_in_air", met)


## The rune's and the fountain's water throws him up; at the top of it he stops with the drops.
func _lift(dt: float) -> void:
	for id: int in _toss.keys():
		var e: Dictionary = _toss[id]
		var f: Fighter = e.f if is_instance_valid(e.f) else null
		if f == null or not f.alive or age > float(e.t) + 0.9 or not pockets.has(e.q):
			_toss.erase(id)
			continue
		if age < float(e.t):
			continue
		if not e.has("up"):
			if f.in_air():
				_toss.erase(id)
				continue
			# The jet pushes for a seventh of a second (his legs let go of the floor in it), then he flies up on his own.
			e["up"] = sqrt(2.0 * f.gravity * float(cfg.toss_m)) * clampf(float(home.room.yields(f)), 0.0, 1.0)
			e["push"] = age + 0.14
			e["until"] = age + 0.14 + e.up / f.gravity
			f.jump_t = maxf(f.jump_t, float(e.up) / f.gravity * 2.2 + 0.1 + float(form_row().man_s))
			note("tossed", f)
		if age < float(e.push):
			for p: VoxelPart in f.parts:
				if _live(p) and not p.freeze:
					p.apply_central_impulse(UP * (float(e.up) - Knockback.com_velocity(f).y + f.gravity * dt) * p.mass)
		elif Knockback.com_velocity(f).y < 0.35 or age >= float(e.until):
			_toss.erase(id)
			air.man(f, e.q, float(form_row().man_s))


## The Imbue stops the first thing that flies at its wearer a hand's breadth from him, once.
func _guard_him() -> void:
	if coat <= 0.0 or _pane > 0.0 or spec.form != "imbue":
		return
	for p: SolidPieces.Piece in court.solid.pieces:
		if p.state != SolidPieces.FLY or p.cast == cast_id or p.caster == source or p.has_meta(Held.SHOT) or p.vel.length() < 2.0:
			continue
		var skin := skin_at(source, p.pos)
		var gap := skin - p.pos
		if gap.length() - p.radius > float(cfg.palm_m) + p.vel.length() / 120.0 or gap.dot(p.vel) <= 0.0:
			continue
		_pane = age + float(form_row().s)
		var way := p.vel.normalized()
		var at := p.pos
		_serial += 1
		air.shot_before(p, _serial, _pane)
		_looks[_serial] = {"cells": func(u: float, fall: float) -> Array: return Crown.pane(at + way * 0.05 - UP * fall * 0.6, way, 0.34, u * (1.0 - fall * 0.5)), "born": age, "end": _pane, "zone": _serial}
		cue("snow_glint", at)
		note("stopped_short", at)
		return


func finish(q: Dictionary) -> void:
	var n := air.let_go(int(q.id))
	if n > 0:
		note("goes_on_together", n)
	var at: Vector3 = q.a
	var way := flat_aim() if spec.form == "wall" else UP
	if not told.has("collapse"):
		note("collapse", at)
		cue("rain_fall", at)
		cue("bubble_pop", at)
	var low := Vector3(at.x, float(q.low) + 0.3, at.z)
	splash(low, way, 16 if spec.form != "wall" else 7, 2.9, 0.085, [Crown.WATER, Crown.DEEP, Crown.RIM], 0.35, 0.9)
	if not q.has("mark") or not _still(q):
		return
	var f: Fighter = q.mark
	var p: VoxelPart = q.side if is_instance_valid(q.side) else null
	if not _live(p) or p.fighter != f or p.global_position.distance_to(at) > float(q.r) + p.half_ext.length():
		# An arm can swing clear while the chest remains in the splash.
		p = brushes(f, at, float(q.r)) if f is Creature else f.torso
	if not _live(p) or not sees(at, p.global_position):
		return
	var d: Vector3 = q.dir
	if spec.form == "wall":
		d = flat_aim()
	elif (at - f.torso.global_position).slide(UP).length() > 0.18:
		d = (at - f.torso.global_position).slide(UP).normalized()
	if DuelWard.covers(f, d):
		note("screened", at)
		return
	var half := float(cfg.hit_k) * float(q.k)
	var payload := Tuning.f("combo.payload_share")
	var h := blow(f, p, p.global_position, d, budget * half * payload, "water")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"time_echo", true)
	h.wet = float(q.wet) * payload
	# The return is a wash of water going on. Impulse only, so it cannot
	# start a new stagger, break a bone or extend the first control.
	var v := d * minf(0.91, float(cfg.push_mps) * float(q.k) * payload) * clampf(float(home.room.yields(f)), 0.0, 1.0)
	if f.has_meta(&"hour_grip"):
		v *= float(f.get_meta(&"hour_grip").speed(f))
	for part: VoxelPart in f.parts:
		if _live(part) and not part.freeze:
			part.apply_central_impulse(v * part.mass)
	note("replay", p)


## Ice: the water is white ice, then shards, and what hung in it breaks or drops. Chaos: all of it goes, each where chance sends it.
func cancel(at: Vector3, r: float, school: String) -> void:
	for q: Dictionary in pockets:
		var mid := closest(q, at)
		if mid.distance_to(at) > r + float(q.r) or not sees(mid, at):
			continue
		if school == "ice":
			for e: Dictionary in air.held:
				if e.zone == q.id and e.kind == "shot" and e.body.state == SolidPieces.FLY:
					e.body.state = SolidPieces.GONE
					splash(e.body.pos, UP, 5, 2.2, 0.05, [Crown.ICE, Crown.RIM], 0.3)
			air.drop(int(q.id))
			if _looks.has(q.id):
				_looks[q.id]["ice"] = age
				_looks[q.id].end = age
			var low := Vector3(q.a.x, float(q.low) + float(q.tall) * 0.4, q.a.z)
			splash(low, UP, 14, 3.1, 0.095, [Crown.ICE, Crown.RIM, Color("a9d8f2")], 0.15, 0.9)
		else:
			air.scatter(int(q.id), rng)
			if _looks.has(q.id):
				_looks[q.id].end = age
	super(at, r, school)


func active() -> bool:
	return not air.held.is_empty() or not _toss.is_empty() or not _looks.is_empty()


func clear_objects() -> void:
	if air != null:
		air.clear()
	_toss.clear()
	for id: int in _looks.keys():
		_undress(id)


func _undress(id: int) -> void:
	var l: Dictionary = _looks[id]
	if l.has("node") and is_instance_valid(l.node):
		l.node.queue_free()
	_looks.erase(id)


## A picture lives as long as its water and the moment it needs to fall.
func _age_looks() -> void:
	if spec.form == "wall":
		var feet: Array = sites.map(func(s): return s.at) + pockets.map(func(q): return Vector3(q.a.x, q.low, q.a.z))
		if not feet.is_empty() and not _looks.has(-1) and not told.has("wave"):
			var mid := Vector3.ZERO
			for p: Vector3 in feet:
				mid += p / feet.size()
			note("wave", mid)
			_looks[-1] = {"cells": Crown.wave.bind(), "born": age, "end": INF, "zone": -1, "rise": float(cfg.arm_s)}
		elif feet.is_empty() and _looks.has(-1) and is_inf(float(_looks[-1].end)):
			_looks[-1].end = age
	for id: int in _looks.keys():
		if age > float(_looks[id].end) + float(cfg.fall_s) or not (_looks[id].cells as Callable).is_valid():
			_undress(id)


func retire() -> void:
	super()
	_pane = 1.0


# ------------------------------------------------------------------------------------------------ the picture

func _dress(q: Dictionary) -> void:
	var foot := Vector3(q.a.x, float(q.low), q.a.z)
	var r := float(q.r)
	var tall := float(q.tall)
	var made: Callable
	match spec.form:
		"beam":
			var a: Vector3 = q.a - UP * tall * 0.1
			var b: Vector3 = q.b - UP * tall * 0.1
			made = func(u: float, fall: float) -> Array: return Crown.sheet(a, b, tall, u, fall)
		"raise":
			made = func(u: float, fall: float) -> Array: return Crown.fountain(foot, r, tall, u, fall)
		"wall":
			return                                 # (one breaker for the whole row: _age_looks)
		_:
			made = func(u: float, fall: float) -> Array: return Crown.crown(foot, r, tall, u, fall)
	_looks[q.id] = {"cells": made, "born": age, "end": q.end, "zone": q.id}


func paint(_out: Array) -> void:
	if vox == null:
		return
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var t := 0.0 if calm else age
	if _wet == null:
		_wet = Clear.at(self)
	var moving := []
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.contacts == 0:
			moving.append_array(Crown.ball(p.pos, p.vel.normalized(), 0.17 if spec.form == "bolt" else 0.12, t))
	if not ray.is_empty() and pockets.is_empty():
		moving.append_array(Crown.sheet(ray.from, ray.to, 0.22, 1.0))
	if not trap.is_empty():
		var c: Vector3 = trap.at + UP * 0.03
		for i in 46:
			var a := TAU * i / 46.0
			var w := float(trap.r) * (0.82 + 0.06 * sin(a * 6.0 + t * 1.7))
			moving.append([c + Vector3(cos(a), 0.0, sin(a)) * w, Vector3(0.12, 0.05, 0.12), Crown.WATER, 0.2, 0.9])
			moving.append([c + Vector3(cos(a), 0.0, sin(a)) * w * 0.55, Vector3(0.1, 0.03, 0.1), Crown.DEEP, 0.3, 0.6])
		for i in 9:
			var a := TAU * i / 9.0 + t * 0.4
			Clear.drop(moving, c + Vector3(cos(a), 0.0, sin(a)) * float(trap.r) * 0.62 + UP * (0.12 + 0.06 * sin(t * 2.0 + i)), 0.04, Crown.RIM, 0.08, 1.0)
	if spec.form == "raise" and not sites.is_empty() and not sites[0].open:
		var u := clampf(age / maxf(0.02, float(sites[0].ready)), 0.0, 1.0)
		moving.append_array(Crown.crown(sites[0].at, 0.5, 0.4, u))
	if coat > 0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		var mid := source.torso.global_position
		for i in 12:
			var a := TAU * i / 12.0 + t * 0.9
			Clear.drop(moving, mid + Vector3(cos(a) * 0.44, 0.22 * sin(a * 3.0 + t), sin(a) * 0.44), 0.035 + 0.012 * (i % 3), Crown.RIM if i % 2 else Crown.WATER, 0.1, 1.0)
	_wet.set_cells(moving)
	for id: int in _looks.keys():
		var l: Dictionary = _looks[id]
		var fall := clampf((age - float(l.end)) / float(cfg.fall_s), 0.0, 1.0)
		if not l.has("node"):
			l["node"] = Clear.at(self)
			l["drawn"] = -1.0
		var u := smoothstep(0.0, float(l.get("rise", cfg.open_s)), age - float(l.born))
		var state := u + fall * 10.0 + (100.0 if l.has("ice") else 0.0)
		if is_equal_approx(state, float(l.drawn)):
			continue
		l.drawn = state
		var cells: Array
		if id == -1:
			cells = Crown.wave(told.wave, flat_aim(), float(cfg.half_m), float(form_row().tall), u, fall)
		else:
			cells = (l.cells as Callable).call(u, 0.0 if l.has("ice") else fall)
		if l.has("ice"):
			cells = Crown.whiten(cells)
			if fall > 0.45:
				cells = cells.filter(func(c): return Crown._rnd(int(c[0].x * 91.0), int(c[0].z * 57.0)) > (fall - 0.45) * 1.8)
		l.node.set_cells(cells)


func glows() -> Array:
	if not pockets.is_empty():
		return [{"at": Vector3(pockets[0].a.x, float(pockets[0].low) + 0.6, pockets[0].a.z), "c": Crown.RIM, "e": 1.1, "r": 3.2}]
	return []
