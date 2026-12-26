extends "res://scripts/duel/pairs/pair_forms.gd"
## Illusion then Space. One projectile, three soundless pictures. One
## physical crossing per cast, however many lanes or exits can be seen.
const Art := preload("res://scripts/duel/pairs/shell_game_art.gd")
const Routes := preload("res://scripts/duel/pairs/shell_routes.gd")
var gate := {}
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
	return not gate.is_empty() or not field.is_empty() or not drift.is_empty() or _reply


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
	note("four", gate.base)
	cue("orb_seat", Routes.mouth(gate, int(gate.index)))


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
		if elapsed >= float(cfg.fade_s):
			gate.clear()
		return
	if not is_instance_valid(gate.f) or not home.can_hit(gate.f) or flat_gap(gate.f, gate.base) > float(cfg.mouth_m):
		note("escaped")
		gate.clear()
	elif elapsed >= float(cfg.escape_s if gate.f == source else cfg.warn_s):
		var result := Routes.cross(self, gate)
		note(result, gate.to)
		if gate.passed:
			cue("prism_split", gate.to)
		else:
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
	if gate.is_empty():
		return []
	return [{"at": Routes.mouth(gate, int(gate.index)), "r": 2.7, "e": 0.92, "c": Art.SEAM}]
