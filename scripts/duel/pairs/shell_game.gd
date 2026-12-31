extends "res://scripts/duel/pairs/pair_forms.gd"
## Illusion then Space. One projectile, three soundless pictures. One
## physical crossing per cast, however many lanes or exits can be seen.
const Art := preload("res://scripts/duel/pairs/shell_game_art.gd")
const Routes := preload("res://scripts/duel/pairs/shell_routes.gd")
const Passage := preload("res://scripts/duel/passage.gd")
var gate := {}
var holes := []                      # one torn floor for each choice, in the same order: three are only a way out
var field := []
var jet := {}
var drift := {}
var exposed := false
var radius := 0.0
var _next := 0.0
var _reply := false
var _spent := false


func release_look() -> Dictionary:
	return {"chunks": Art.MIX, "sparks": [Art.SEAM, Art.LILAC], "light": Art.SEAM, "n": 15}


func busy() -> bool:
	return holes.any(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion()) or not gate.is_empty() or not field.is_empty() or not drift.is_empty() or _reply


func bolt() -> void:
	var p := throw_body("illusion", budget, _arrive, Art.flight, ev.tip, ev.aim_dir, by_size("speed_mps"))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or hit.get("curtain", false) or not hit.get("first", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		_ward_tail(p)
		return
	var f: Fighter = hit.get("fighter")
	if f != null:
		_strike(f, hit.part, hit.at, hit.dir)
	else:
		splash(hit.at, hit.normal, 10, 2.14, 0.056, Art.MIX)
		note("cover", hit.at)


## The three Ward ghosts are only coordinates for the painter. They have
## no bodies, callbacks, sound, dynamic lights or contact permissions.
func _ward_tail(p: SolidPieces.Piece) -> void:
	if told.has("ward"):
		return
	note("ward")
	if not exposed:
		drift = {"at": p.pos, "dir": ev.aim_dir, "born": age}


func _strike(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3) -> bool:
	if not home.can_hit(f) or f == source or (not f is Creature and friend(f)) or DuelDodge.passing(f):
		return false
	if not is_instance_valid(p) or p.missing or p.severed or struck.has(f.get_instance_id()):
		return false
	dir = dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if spec.form in ["beam", "bolt", "burst"] and warded(f, dir, at, "illusion"):
		return false
	var impulse := minf(budget, maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.hit_k)))
	var h := blow(f, p, at, dir, impulse, "illusion")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	var scale := clampf(sqrt(spec.power), 0.64, 1.0)
	eats(h, float(cfg.groove_m) * scale)
	var away := dir.slide(UP).normalized()
	if away.is_zero_approx():
		away = flat_aim()
	pay_off(f, away, float(cfg.recoil_mps) * scale / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.shimmer(), "illusion")
	if spec.form != "nova":
		_offer(f)
	return true


func _offer(f: Fighter) -> void:
	if _spent or not is_instance_valid(f):
		return
	_spent = true
	gate = Routes.exits(self, f)
	if gate.is_empty():
		note("blocked")
		return
	_tear_open()
	note("four", gate.base)
	cue("passage_strain", gate.base)
	cue("orb_seat", Routes.mouth(gate, int(gate.index)))


## The floor cracks under him and four torn floors gather overhead, all alike: the real one is the other side of his.
func _tear_open() -> void:
	var wait := float(cfg.escape_s if gate.f == source else cfg.warn_s)
	for i in 4:
		var real: bool = i == gate.index
		var way: Vector3 = Routes.mouth(gate, i) - gate.base
		var p := Passage.open(self, {"at": gate.base + UP * 0.012, "shift": way, "r": float(cfg.mouth_m), "seed": cast_id * 5 + i, "warn_s": wait,
			"alone": not real, "tint": Color(Art.LILAC, 0.34)})
		holes.append(p)


## He goes: out of the floor here and out of the mouth there in the same instant, boots first.
func falls_out(g: Dictionary) -> void:
	var f: Fighter = g.f
	var hole: Node3D = holes[g.index]
	var by: Vector3 = hole.shift
	hole.enter(f)
	Passage.carry(f, by, -f.torso.linear_velocity.limit_length(4.5) + UP * -0.36)
	for foot: Variant in f.feet.values():
		if foot != null:
			for key: String in ["from", "anchor", "land"]:
				foot[key] += by.slide(UP)
	f.jump_t = maxf(f.jump_t, 0.2)
	# (The same landing as when he appeared just over the floor: the way is longer by his own length, the blow is not.)
	g["fall"] = {"v": 0.36, "end": sqrt(0.13 + 2.0 * 9.8 * float(cfg.fall_g_k) * float(g.rise)), "t": 0.0}


func _fall_out(dt: float) -> void:
	var d: Dictionary = gate.fall
	var f: Fighter = gate.f
	var hole: Node3D = holes[gate.index]
	d.t += dt
	var low := INF
	if is_instance_valid(f) and is_instance_valid(f.torso):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				low = minf(low, p.global_position.y - p.half_ext.y)
	if low == INF or not f.alive or not home.can_hit(f) or d.t > 1.2 or is_instance_valid(f.grabbed_by) or low - float(gate.to.y) <= float(d.v) * dt + 0.02:
		if low != INF:
			if low - float(gate.to.y) > 0.3:
				hole.hurry(f, 0.1)
			else:
				hole.leave(f)
		gate.erase("fall")
		return
	d.v = minf(minf(float(d.v) + float(cfg.out_g) * dt, float(cfg.out_mps)), sqrt(float(d.end) * float(d.end) + 2.0 * float(cfg.out_brake) * maxf(0.0, low - float(gate.to.y))))
	var off: Vector3 = ((gate.to as Vector3) - f.torso.global_position).slide(UP)
	var dv := ((off / 0.25).limit_length(3.0) - f.torso.linear_velocity.slide(UP)) * minf(1.0, dt * 10.0)
	dv.y = -float(d.v) - f.torso.linear_velocity.y
	for body: RigidBody3D in Routes.Path.limbs(f):
		body.linear_velocity += dv
	f.jump_t = maxf(f.jump_t, 3.0 * dt)
	f.prev_vy = -float(d.v)
	# (His hat is through the floor: it shuts behind him, and the mouth over there once he is out of it.)
	var gone := float(gate.to.y) + float(gate.rise) + Routes.MOUTH - low
	if gone > 1.95:
		hole.shut(0.12, true)


func _shut_all(seconds: float, but := -1) -> void:
	for i in holes.size():
		if i != but and is_instance_valid(holes[i]):
			holes[i].shut(seconds, true)
			holes[i].finish(0.7)


func _sweep(r: float, half: float) -> void:
	var from := source.torso.global_position
	for q: Array in near(from, r):
		var f: Fighter = q[0]
		var at := skin_at(f, from)
		var way := (at - from).slide(UP)
		if half < PI and way.angle_to(flat_aim()) > half:
			continue
		if sees(from, at) and _strike(f, q[2], at, way) and spec.form == "burst":
			break


func burst() -> void:
	_set_field(ground(source.torso.global_position + flat_aim() * 1.64))
	_sweep(float(cfg.burst_m), deg_to_rad(float(cfg.burst_deg)))


func nova() -> void:
	_sweep(maxf(spec.radius_m, float(cfg.nova_m)), PI)
	_offer(source)


func wall() -> void:
	radius = float(cfg.wall_m)
	_set_field(spot_ahead())


func raise() -> void:
	radius = float(cfg.raise_m)
	_set_field(spot_ahead())


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		radius = spec.radius_m
		set_trap(at, radius)
		_set_field(at)
		cue("rune_carve", at)


## The spell always aims the solid aperture at the chosen mark.
## Other posts carry no bodies, sounds, traps or collision queries.
func _set_field(mid: Vector3) -> void:
	if not mid.is_finite():
		return
	field.append(mid)
	lasting = spec.form != "burst"
	var side := flat_aim().cross(UP)
	for i: int in [-1, 1, 2, -2, 3, -3]:
		var shift := side * (1.23 * i)
		if spec.form != "wall":
			shift = flat_aim().rotated(UP, TAU * (i + 0.5) / 5.0) * 1.49
		var p := ground(mid + shift)
		if p.is_finite() and Routes.clear_line(self, mid, p):
			field.append(p)
		if field.size() == 4:
			break


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", source.torso.global_position)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	_reply = true
	note("shed", p)


func _scan() -> void:
	if field.is_empty() or radius <= 0.0 or (not trap.is_empty() and age < float(trap.arm)):
		return
	var mid: Vector3 = field[0] + UP * 0.24
	for f: Fighter in others():
		if f.in_air() or flat_gap(f, mid) > radius or absf(f.torso.global_position.y - mid.y) > 2.9:
			continue
		var at := skin_at(f, mid)
		if not sees(mid, at):
			continue
		var p := brushes(f, mid, radius + 1.34) if f is Creature else f.torso
		if _strike(f, p, at, (at - mid).slide(UP)):
			if not trap.is_empty():
				note("sprung", f)
			trap.clear()
			field.clear()
			break


func work(dt: float) -> void:
	if retired:
		return
	if _reply:
		_reply = false
		_offer(source)
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			_ward_tail(p)
	if not drift.is_empty() and age - float(drift.born) > 0.18:
		drift.clear()
	jet = stream(dt)
	if not jet.is_empty() and not _spent and jet.hit.get("fighter") != null:
		_strike(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	if not field.is_empty():
		if age >= (float(cfg.fade_s) if spec.form == "burst" else spec.duration_s):
			field.clear()
		elif age >= _next:
			_next = age + float(cfg.check_s)
			_scan()
	if gate.is_empty():
		return
	var elapsed := age - float(gate.born)
	if gate.passed:
		if gate.has("fall"):
			_fall_out(dt)
			gate.born = age
		elif elapsed >= float(cfg.fade_s):
			_shut_all(0.1)
			gate.clear()
		return
	if not is_instance_valid(gate.f) or not home.can_hit(gate.f) or flat_gap(gate.f, gate.base) > float(cfg.mouth_m):
		note("escaped")
		_shut_all(0.14)
		gate.clear()
	elif elapsed >= float(cfg.escape_s if gate.f == source else cfg.warn_s):
		var result := Routes.cross(self, gate)
		note(result, gate.to)
		if gate.passed:
			for p: Variant in holes:
				if is_instance_valid(p):
					p.tear(gate.f.torso.global_position - (p.shift if gate.has("fall") else Vector3.ZERO))
			_shut_all(0.3, int(gate.index))
			cue("passage_tear", gate.base)
			cue("prism_split", gate.to)
		else:
			_shut_all(0.14)
			gate.clear()


func _near(at: Vector3, mark: Vector3, r: float) -> bool:
	return at.distance_to(mark) <= r + float(cfg.ring_m) and sees(at, mark)


func _lit(at: Vector3, r: float, real: bool) -> bool:
	if not gate.is_empty() and not gate.passed:
		if _near(at, gate.base + UP * 0.08, r):
			return true
		for i in gate.choices.size():
			if (not real or i == gate.index) and _near(at, Routes.mouth(gate, i), r):
				return true
	for i in field.size():
		if real and i > 0:
			break
		var centre := Art.centre(self, field[i])
		if _near(at, centre, r) or _near(at, field[i] + UP * 0.08, r):
			return true
	if coat > 0.0 and is_instance_valid(source) and _near(at, source.torso.global_position, r):
		return true
	return false


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or exposed or school != "light":
		return
	var found := _lit(at, r, false)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			found = true
	if found:
		exposed = true
		for i in holes.size():
			if is_instance_valid(holes[i]) and holes[i].alone:
				holes[i].shut(0.05, true)
				holes[i].finish(0.3)
		note("revealed", at)
		cue("snow_glint", at)


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	if exposed or skin != null:
		return
	var points := []
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			points.append(p.pos)
	for foot: Vector3 in field:
		points.append(Art.centre(self, foot))
	if not gate.is_empty() and not gate.passed:
		points.append(gate.base + UP * 0.08)
		for i in 4:
			points.append(Routes.mouth(gate, i))
	for centre: Vector3 in points:
		var at := Geometry3D.get_closest_point_to_segment(centre, a, b)
		if centre.distance_to(at) < float(cfg.ring_m) + width:
			felt("light", at, width, 0.0, a)
			if exposed:
				break


func arcane(at: Vector3, r: float) -> void:
	if retired or not _lit(at, r, true):
		return
	note("shut", at)
	cue("snow_glint", at)
	if gate.has("fall") and is_instance_valid(gate.f):
		holes[gate.index].hurry(gate.f, 0.1)
	_shut_all(0.08)
	gate.clear()
	trap.clear()
	field.clear()
	coat = 0.0
	_spent = true


func hazard(at: Vector3) -> Vector3:
	if not gate.is_empty() and not gate.passed and gate.f != source and near_flat(gate.base, at, float(cfg.mouth_m)):
		return gate.base
	for i in field.size():
		if exposed and i > 0:
			break
		if radius > 0.0 and near_flat(field[i], at, radius):
			return field[i]
	return Vector3.INF


func retire() -> void:
	super()
	if gate.has("fall") and is_instance_valid(gate.f) and not holes.is_empty() and is_instance_valid(holes[gate.index]):
		holes[gate.index].hurry(gate.f, 0.1)
	_shut_all(0.1)
	gate.clear()
	field.clear()
	trap.clear()
	jet.clear()
	drift.clear()
	held = -1.0
	_reply = false
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	var out := []
	var order := holes.filter(func(p): return is_instance_valid(p))
	order.sort_custom(func(a, b): return not a.alone and b.alone)
	for p: Node3D in order:
		out.append_array(p.lamps())
	return out
