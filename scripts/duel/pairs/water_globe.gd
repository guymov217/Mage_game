extends "res://scripts/duel/pairs/pair_forms.gd"
## Levitation + Water. The slow globe keeps actual loose spell matter
## inside it. Drop the whole catch by hitting the reservoir with gravity.
const Catch := preload("res://scripts/duel/pairs/hanging_water.gd")
const Art := preload("res://scripts/duel/pairs/water_globe_art.gd")
const TOKEN := &"water_globe"
var beads: Array = []
var drops: Array = []
var steam: Steam
var beam_end := Vector3.INF
var _watch_hand := false
var _scavenge := 0.0
var _hang := 0.0


func start() -> void:
	lasting = true
	_hang = Tuning.f("levitation.hang_s")
	Catch.new().bind(self)
	super()


func release_look() -> Dictionary:
	return {"light": Art.RIM, "chunks": Art.WATER, "sparks": [Art.LILAC, Art.WHITE], "n": 17}


func busy() -> bool:
	return not beads.is_empty() or not drops.is_empty() or (is_instance_valid(steam) and not steam.parcels.is_empty())


func _make(at: Vector3, to: Vector3, r: float, limit: int) -> Dictionary:
	var b := {"at": at, "to": to, "r": r, "hold": [], "limit": limit, "born": age, "icy": false,
		"parked": at.is_equal_approx(to), "end": age + _hang, "seq": beads.size()}
	if not b.parked:
		b.end += at.distance_to(to) / float(cfg.drift_mps)
	beads.append(b)
	return b


func _send(dir: Vector3, r: float, limit: int) -> void:
	var dist := clampf(ev.tip.distance_to(ev.lock_point), 1.16, float(cfg.range_m))
	_make(ev.tip, ev.tip + dir * dist, r, limit)


func bolt() -> void:
	_send(ev.aim_dir, float(cfg.globe_m), int(cfg.limit))
	cue("bubble_out", ev.tip)


func burst() -> void:
	for i in [0, -1, 1]:
		_send(ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * float(i)), float(cfg.globe_m) * 0.63, 1)
	cue("bubble_out", ev.tip)


func beam() -> void:
	super()
	_make(ev.tip, ev.tip, float(cfg.beam_r), int(cfg.limit))
	cue("rain_blown", ev.tip)


func wall() -> void:
	for foot: Vector3 in row(4, float(cfg.wall_half_m)):
		var at := foot + UP * 1.03
		_make(at, at, float(cfg.wall_m), 1)
	cue("bubble_out", ev.tip)


func nova() -> void:
	var centre := source.torso.global_position
	for i in 7:
		var ray := flat_aim().rotated(UP, TAU * i / 7.0)
		var point := centre + ray * float(cfg.nova_m)
		if sees(centre, point):
			_make(centre + ray * 0.62, point, float(cfg.nova_r), 1)
	cue("bubble_out", centre)


func rune() -> void:
	var foot := spot_ahead()
	if not foot.is_finite():
		return
	set_trap(foot, float(cfg.rune_m))
	var at := foot + UP * float(cfg.rune_h)
	var b := _make(at, at, float(cfg.globe_m) * 0.72, int(cfg.limit))
	b.end = spec.duration_s
	cue("rune_carve", foot)


func raise() -> void:
	var foot := spot_ahead()
	if not foot.is_finite():
		return
	_make(ev.tip, foot + UP * 1.13, float(cfg.raise_m), 1)
	cue("bubble_out", ev.tip)


func imbue() -> void:
	set_coat(_tear)
	var at := source.torso.global_position
	_make(at, at, float(cfg.skin_m), 1)
	cue("rain_blown", at)


func _tear(_h: HitEvent, _part: VoxelPart) -> void:
	if not beads.is_empty():
		_pop(beads[0], "shed")


func _drench(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3) -> void:
	if struck.has(f.get_instance_id()) or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	if DuelDodge.passing(f) or warded(f, way, at, "levitation"):
		return
	var k := clampf(spec.power, Tuning.f("combo.min_body_impact"), 1.0)
	var h := blow(f, p, at, way, budget * float(cfg.push_k) * k, "levitation", "blunt")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.opening_m) * sqrt(k))
	h.wet = float(cfg.wet)
	var dir := way.slide(UP).normalized()
	pay_off(f, flat_aim() if dir.is_zero_approx() else dir, float(cfg.recoil_mps) * sqrt(k), Art.wash(), "water")
	note("soaked", p)
	var secs := float(cfg.slow_s) * float(home.room.dazes(f))
	if not Knockback.guarded(f) and RuneTrap.claim_control(f, secs):
		f.slow(secs, float(cfg.stride))
		note("slowed", f)


func _touch(b: Dictionary) -> void:
	if b.icy or spec.form in ["rune", "imbue"]:
		return
	for f: Fighter in others():
		var id := f.get_instance_id()
		if struck.has(id) or blocked.has(id) or DuelDodge.passing(f):
			continue
		var p := brushes(f, b.at, float(b.r))
		if p == null:
			continue
		var contact := p.to_global(p.to_local(b.at).clamp(-p.half_ext, p.half_ext))
		if not sees(b.at, contact):
			continue
		var d := (b.at as Vector3).direction_to(p.global_position)
		if d.is_zero_approx():
			d = flat_aim()
		_drench(f, p, contact, d)
		if blocked.has(id):
			_pop(b, "repelled")
			return
		# A caught forearm never controls the trajectory of the victim.
		# The globe stops at the real entry, not the intended aim point.
		if spec.form in ["bolt", "burst", "raise"]:
			_park(b)
			return


func _park(b: Dictionary) -> void:
	if not b.parked:
		b.parked = true
		b.to = b.at
		b.end = age + _hang
		note("parked", b.at)
		cue("snow_glint", b.at)


func _opened() -> bool:
	if spec.form not in ["bolt", "burst"]:
		return false
	var hand: Caster = home.room.hand(ev.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input):
		return false
	var down := hand.input.fire_held and hand.input.fire_hand == ev.hand
	if down and age >= float(cfg.park_s):
		_watch_hand = true
	return _watch_hand and not down


func _drift(b: Dictionary, dt: float, stop: bool) -> void:
	if not b.icy and spec.form == "imbue":
		if coat <= 0.0 or not is_instance_valid(source):
			_pop(b, "shed")
			return
		b.at = source.torso.global_position
	elif not b.icy and (not b.parked or beam_end.is_finite()):
		var speed := float(cfg.beam_mps if beam_end.is_finite() else cfg.drift_mps)
		var goal: Vector3 = beam_end if beam_end.is_finite() else b.to
		var at: Vector3 = b.at
		var next := at.move_toward(goal, speed * dt)
		# Probe the leading edge too. A centre point alone would park
		# half the volume through the far side of a thin wall.
		var leading := next + at.direction_to(next) * float(b.r)
		if stop or not sees(at, leading):
			_park(b)
		else:
			b.at = next
			if next.is_equal_approx(goal):
				_park(b)
		if beam_end.is_finite():
			b.end = age + _hang
	_touch(b)
	if b in beads:
		_suspend(b)


func accepts(b: Dictionary, p: SolidPieces.Piece) -> bool:
	if b not in beads or b.icy or p.has_meta(TOKEN):
		return false
	if spec.form == "imbue" and p.caster == source:
		return false
	return b.hold.size() < int(b.limit) or p.school in ["fire", "ice", "gravity"] or _breaks(p)


func _breaks(p: SolidPieces.Piece) -> bool:
	return p.kind == "blunt" and p.mass_kg * p.vel.length() >= float(cfg.burst_J)


func catch_piece(b: Dictionary, p: SolidPieces.Piece, at: Vector3) -> bool:
	if p.school == "gravity":
		_pop(b, "gravity")
		return false
	if spec.form == "imbue":
		# Only the first incoming body pays drag. A slowed shot is still
		# a live shot and can subsequently meet the owner's Ward.
		p.pos = at
		p.vel *= 1.0 - float(cfg.drag)
		_pop(b, "burst_coat")
		return true
	if p.school == "fire":
		p.pos = at
		p.state = SolidPieces.GONE
		p.outcome = "steam"
		if not is_instance_valid(steam):
			steam = Steam.new(self)
			add_child(steam)
		steam.burst(at, 8, 1.6, 0.29, float(cfg.steam_s))
		note("steam", at)
		cue("steam_hiss", at)
		return true
	if p.school == "ice":
		p.pos = at
		p.state = SolidPieces.GONE
		p.outcome = "frozen"
		_freeze(b)
		return true
	if _breaks(p):
		_pop(b, "blunt")
		return false
	_keep(b, p, at)
	return true


func _keep(b: Dictionary, p: SolidPieces.Piece, at: Vector3) -> void:
	# Keep the existing mesh and identity. It is now spent matter,
	# never an armed projectile masquerading as loose rock.
	p.state = SolidPieces.LOOSE
	p.set_meta(TOKEN, self)
	p.ground = false
	p.hits = p.bounces + 1
	p.on_contact = Callable()
	p.can_sever = false
	p.clash = false
	p.vel = Vector3.ZERO
	p.charge = 0.0
	p.heat = 0.0
	p.g = SolidPieces.rf("fly.gravity")
	p.g_after = 0.0
	p.pos = at
	p.prev = at
	p.outcome = "held"
	b.hold.append({"piece": p, "offset": (at - (b.at as Vector3)).limit_length(float(b.r) * 0.57), "born": age})
	note("caught", int(told.get("caught", 0)) + 1)
	cue("bubble_out", at)


func _suspend(b: Dictionary) -> void:
	for item: Dictionary in b.hold:
		var p: SolidPieces.Piece = item.piece
		if p.state == SolidPieces.GONE or not p.has_meta(TOKEN) or p.get_meta(TOKEN) != self:
			continue
		var offset: Vector3 = item.offset
		if not b.icy:
			offset = offset.rotated(UP, (age - float(item.born)) * 0.84)
		var dest: Vector3 = b.at + offset
		if sees(p.pos, dest):
			p.prev = p.pos
			p.pos = p.pos.lerp(dest, 0.19)


func _free_catch(b: Dictionary) -> void:
	for item: Dictionary in b.hold:
		var p: SolidPieces.Piece = item.piece
		if not p.has_meta(TOKEN) or p.get_meta(TOKEN) != self:
			continue
		p.remove_meta(TOKEN)
		if p.state != SolidPieces.GONE:
			p.outcome = "dropped"
			p.vel = Vector3.DOWN * 0.48
			if p.energy:
				p.state = SolidPieces.GONE
	b.hold.clear()


func _scoop() -> void:
	if spec.form != "beam" or not beam_end.is_finite() or beads.is_empty() or age < _scavenge:
		return
	_scavenge = age + 0.08
	var b: Dictionary = beads[0]
	if b.icy:
		return
	for p: SolidPieces.Piece in court.solid.live():
		if b.hold.size() >= int(b.limit):
			return
		if p.state not in [SolidPieces.LOOSE, SolidPieces.REST] or p.has_meta(TOKEN) or p.energy:
			continue
		if p.pos.distance_to(b.at) <= float(b.r) and sees(b.at, p.pos):
			_keep(b, p, p.pos)
			note("scooped", p.id)


func _pop(b: Dictionary, why: String) -> void:
	if b not in beads:
		return
	beads.erase(b)
	_free_catch(b)
	if spec.form == "rune":
		trap.clear()
	if spec.form == "imbue":
		coat = 0.0
	if spec.form == "beam":
		held = -1.0
		beam_end = Vector3.INF
	var centre: Vector3 = b.at
	var foot := ground(centre, 7.0)
	if foot.is_finite() and not retired:
		var time := maxf(0.054, sqrt(2.0 * centre.distance_to(foot) / 9.8))
		drops.append({"from": centre, "to": foot, "time": time, "born": age, "r": b.r, "ice": b.icy})
	note(why, centre)
	cue("ice_crack" if b.icy else "bubble_pop", centre)


func _rain() -> void:
	for q: Dictionary in drops.duplicate():
		if age - float(q.born) < float(q.time):
			continue
		drops.erase(q)
		var radius := minf(float(q.r), float(cfg.pool_m))
		home.water_floor.lay(q.to, radius, float(cfg.pool_s))
		if q.ice:
			home.water_floor.contact("ice", q.to, radius)
		note("puddle", q.to)
		splash(q.to, UP, 22, 3.3, 0.092, Art.WATER, 0.23, 0.87)


func _freeze(b: Dictionary) -> void:
	if b.icy:
		return
	_park(b)
	b.icy = true
	b.end = age + float(cfg.ice_s)
	note("frozen", b.at)
	cue("ice_grow", b.at)


func _rune() -> void:
	var f := sprung()
	if f == null or beads.is_empty():
		return
	var b: Dictionary = beads[0]
	if b.icy:
		return
	var p := brushes(f, b.at, float(trap.r) + float(cfg.rune_h))
	if p != null and sees(b.at, p.global_position):
		_drench(f, p, p.global_position, (b.at as Vector3).direction_to(p.global_position))
		_pop(b, "fell")


func work(dt: float) -> void:
	if retired:
		return
	_rain()
	_rune()
	var ray := stream(dt)
	beam_end = ray.to if not ray.is_empty() else Vector3.INF
	var stop := _opened()
	for b: Dictionary in beads.duplicate():
		if age >= float(b.end):
			_pop(b, "spent")
		else:
			_drift(b, dt, stop)
	_scoop()


func cold(at: Vector3, r: float) -> void:
	for b: Dictionary in beads:
		if at.distance_to(b.at) <= r + float(b.r) and sees(at, b.at):
			_freeze(b)


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school != "gravity" and not (school in ["earth", "metal"] and energy >= float(cfg.burst_J)):
		return
	for b: Dictionary in beads.duplicate():
		if at.distance_to(b.at) <= r + float(b.r) and sees(at, b.at):
			_pop(b, "gravity" if school == "gravity" else "blunt")


func gust(at: Vector3, r: float) -> void:
	if is_instance_valid(steam):
		steam.scatter(at, r)


func obscures(a: Vector3, b: Vector3) -> bool:
	return is_instance_valid(steam) and steam.obscures(a, b)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, trap.r):
		return trap.at
	for b: Dictionary in beads:
		if not b.icy and near_flat(b.at, at, float(b.r)):
			return b.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func retire() -> void:
	super()
	for b: Dictionary in beads:
		_free_catch(b)
	beads.clear()
	drops.clear()
	trap.clear()
	coat = 0.0
	held = -1.0
	beam_end = Vector3.INF


func _exit_tree() -> void:
	for b: Dictionary in beads:
		_free_catch(b)
	super()
