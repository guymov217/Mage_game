extends "res://scripts/duel/pairs/fire_gate.gd"
## The paid fireball spends its front first. Only a clear opening can
## pass a body, and only the foot that actually lands in hot ash burns.
const Transit := preload("res://scripts/duel/pairs/portal_transit.gd")
const Coal := preload("res://scripts/duel/pairs/coal_well_art.gd")
var drops := []
var claimed := {}
var burned := {}
var _spent := {}


func bolt() -> void:
	var quiet := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("fire", budget, _stop, Coal.flight.bind(quiet), ev.tip, ev.aim_dir, float(cfg.ball_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.can_sever = false
	cue("fire_wave", ev.tip)


func _stop(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var origin: Vector3 = hit.at + hit.normal * 0.11
	if is_instance_valid(hit.get("fighter")):
		var f: Fighter = hit.fighter
		if not impact(f, hit.part, hit.at, hit.dir, 1.0):
			return
		origin = f.torso.global_position
	var at := ground(origin)
	if at.is_finite() and sees(origin, at + UP * 0.13):
		place(at, float(cfg.bolt_m), 1.0)
	splash(hit.at, hit.normal, 16, 2.43, 0.086, View.FIRE, 0.98)


func burst() -> void:
	for i: int in [0, -1, 1]:
		var at := ground(feet_point() + flat_aim().rotated(UP, float(cfg.fan_rad) * i) * float(cfg.ring_m))
		if at.is_finite() and sees(ev.tip, at + UP * 0.43):
			place(at, float(cfg.burst_m), 0.83)


func place(at: Vector3, radius: float, k: float, single := 0, _along := Vector3.ZERO) -> void:
	if not at.is_finite() or gates.size() >= int(cfg.max_n):
		return
	var wait := float(cfg.arm_s) if spec.form in ["wall", "raise"] else float(cfg.lead_s)
	var exit := at + UP * Tuning.f("space.drop_height_m")
	gates.append({"at":at, "exit":exit, "span":radius, "r":float(cfg.scorch_m), "k":k, "single":single, "born":age,
		"due":age + wait, "end":age + wait + Tuning.f("combo.fire_space.patch_s"), "hot":true, "open":true})
	if gates.size() == 1:
		cue("charge_hum_rise", at)
	note("patch", at)


func _queued_front(f: Fighter) -> bool:
	if _front_wait.has(f.get_instance_id()):
		return true
	# Story queues one creature contact per tick. A busy room can keep
	# this one waiting longer. Other casts cannot clear or delay it.
	if f is Creature and trial_id > 0:
		for row: Dictionary in home.room.waiting:
			if row.cast == self and row.a == f and row.school == "fire":
				return true
	return false


func _prime(g: Dictionary, f: Fighter) -> bool:
	if struck.has(f.get_instance_id()):
		return true
	var from: Vector3 = g.at + UP * 0.83
	var point := skin_at(f, from)
	var part := brushes(f, point, 0.56) if f is Creature else f.torso
	var way := (point - source.torso.global_position).normalized()
	if not sees(from, point):
		return false
	return impact(f, part, point, way, g.k)


func _catch(g: Dictionary, f: Fighter) -> void:
	var id := f.get_instance_id()
	if not eligible(f, g.single) or claimed.has(id) or flat_gap(f, g.at) > float(g.span) or f.in_air():
		return
	if absf(f.torso.global_position.y - g.at.y) > 2.84 or not sees(g.at + UP * 0.44, f.torso.global_position):
		return
	if not _prime(g, f) or _queued_front(f):
		return
	if f.holding != null or is_instance_valid(f.grabbed_by):
		return
	claimed[id] = true
	if not g.open:
		return
	var q := Transit.begin(self, f, g.at, float(g.span))
	if q.is_empty():
		return
	q["patch"] = g
	drops.append(q)
	# A wall drops a crosser onto the point at which it caught him,
	# not onto the nearest post. The patch never follows the fall.
	g.at = q.at
	g.exit = q.exit
	g.open = false
	g.end = maxf(g.end, age + Tuning.f("combo.fire_space.patch_s"))
	note("entry", q.at)
	note("exit", q.exit)
	splash(q.exit, -UP, 21, 2.8, 0.072, [View.MINT, View.JADE], 0.89)


func _foot(f: Fighter, at: Vector3) -> VoxelPart:
	if f is Creature:
		return brushes(f, skin_at(f, at), 0.93)
	var best: VoxelPart
	var near_d := INF
	for p: VoxelPart in RuneTrap.shins_of(f):
		if is_instance_valid(p) and not p.severed and not p.missing:
			var d := p.global_position.distance_squared_to(at)
			if d < near_d:
				best = p
				near_d = d
	return best


func _singe(g: Dictionary, f: Fighter, foot_at: Vector3) -> void:
	var id := f.get_instance_id()
	if not g.hot or burned.has(id) or not eligible(f, g.single) or foot_at.distance_to(g.at) > float(g.r):
		return
	if not sees(g.at + UP * 0.09, foot_at + UP * 0.09):
		return
	var p := _foot(f, foot_at)
	if p == null:
		return
	burned[id] = true
	var at := p.to_global(p.to_local(foot_at).clamp(-p.half_ext, p.half_ext))
	if f is Creature:
		var h := blow(f, p, at, UP, budget * float(cfg.ember_k) * float(g.k), "fire", "burn")
		if h == null:
			return
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		eats(h, float(cfg.pit_m) * 0.43)
	if ignite(f, p, at, float(cfg.flame_s) * float(g.k)):
		note("boot", p)
		splash(at, UP, 12, 2.48, 0.073, View.FIRE, 0.88)


func _land(q: Dictionary) -> void:
	var f: Fighter = q.f
	if not eligible(f):
		return
	var p := _foot(f, q.foot)
	if p == null:
		return
	var value := Transit.fall_J(self, q, float(cfg.fall_k))
	var h := blow(f, p, p.global_position, -UP, value, "gravity")
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		eats(h, float(cfg.pit_m) * 0.45)
		note("landed", q.foot)
		cue("impact_floor", q.foot)
	_singe(q.patch, f, q.foot)


func _read(g: Dictionary) -> void:
	for f: Fighter in others():
		if not eligible(f, g.single):
			continue
		if g.open:
			_catch(g, f)
		if _queued_front(f) or not g.hot or f.in_air() or f.has_meta(Transit.OWNER) or flat_gap(f, g.at) > float(g.r):
			continue
		var a := ground(f.torso.global_position)
		if a.is_finite() and absf(f.torso.global_position.y - a.y) < 1.74:
			_singe(g, f, a)


func _line() -> void:
	if spec.form != "beam" or jet.is_empty() or gates.is_empty() or not gates.front().hot:
		return
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		var point := skin_at(f, jet.from)
		var line := Geometry3D.get_closest_point_to_segment(point, jet.from, jet.to)
		if point.distance_to(line) > float(cfg.beam_gap) or not sees(jet.from, point):
			continue
		var part := brushes(f, point, 0.46)
		if part != null and impact(f, part, point, jet.dir, 0.73):
			note("line", f)


func advance(dt: float, read: bool) -> void:
	if read:
		_line()
		for g: Dictionary in gates.duplicate():
			if age >= float(g.end):
				gates.erase(g)
			elif age >= float(g.due):
				_read(g)
	for q: Dictionary in drops.duplicate():
		var status := Transit.step(self, q, dt)
		if not status.is_empty():
			drops.erase(q)
			if status == "landed":
				_land(q)


func active() -> bool: return not drops.is_empty()


func close_gate(g: Dictionary, where: Vector3) -> void:
	g.open = false
	for q: Dictionary in drops.duplicate():
		if is_same(q.patch, g):
			Transit.end(self, q)
			drops.erase(q)
	note("closed", where)
	cue("bubble_pop", where)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if not retired and school == "levitation":
		for q: Dictionary in drops:
			if at.distance_to(q.exit) < r + 0.57 or (is_instance_valid(q.f) and brushes(q.f, at, r) != null):
				q.soft = true
				note("lifted", q.f)


func water(at: Vector3, r: float) -> void:
	if retired:
		return
	super(at, r)
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or _spent.has(p.id) or p.pos.distance_to(at) > r + p.radius or not sees(at, p.pos):
			continue
		_spent[p.id] = true
		p.vel = p.vel.rotated(UP, float(cfg.wet_turn))
		p.basis = SolidPieces.basis_fwd(p.vel)
		note("deflected", p.id)
		cue("steam_hiss", p.pos)
	for g: Dictionary in gates:
		if g.hot and at.distance_to(g.at) <= r + float(g.r) and sees(at + UP * 0.044, g.at + UP * 0.12):
			g.hot = false
			note("quenched", g.at)
			cue("steam_hiss", g.at)


func retire() -> void:
	if not retired:
		for q: Dictionary in drops:
			Transit.end(self, q)
		drops.clear()
		super()
