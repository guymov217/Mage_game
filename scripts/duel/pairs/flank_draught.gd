extends "res://scripts/duel/pairs/gate_wind.gd"
## An outlet on the exposed end of a wall. The mouth, warning and
## impact agree. No target search or moving an exit after its chime.
const Smoke := preload("res://scripts/duel/pairs/flank_smoke.gd")
var _channelled := false
var _carried := false
var _relay := {}
var _rocked := {}
var _smoke_next := 0.0
var _gust_hit := {}


func _flank(at: Vector3, axis: Vector3) -> Vector3:
	var side := axis.cross(UP).normalized()
	# Find the nearest solid face toward the caster and run along
	# its tangent. Reject oblique angles which could reel him in.
	var best := float(cfg.seek_m)
	for i: int in [0, -1, 1]:
		var from := at + UP * 0.96 + side * i * 0.52
		var probe := PhysicsRayQueryParameters3D.create(from, from - axis * best, MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(probe)
		if hit.is_empty() or absf(hit.normal.y) > 0.34:
			continue
		var candidate := (hit.normal as Vector3).cross(UP).normalized()
		if absf(candidate.dot(axis)) > 0.39:
			continue
		best = from.distance_to(hit.position)
		side = candidate if candidate.dot(axis) > 0.0 else -candidate
	return side


func _place(at: Vector3, radius: float, kind: String, axis: Vector3, reverse := false) -> bool:
	if not at.is_finite() or retired or gates.size() >= int(cfg.max_n):
		return false
	var side := _flank(at, axis)
	var lift := float(cfg.low_y) if kind == "rune" else float(cfg.rim_y)
	if reverse:
		side = -side
	if side.dot(axis) < -0.001:
		side = side.slide(axis).normalized()
	for i in (1 if reverse else 2):
		var way := side if i == 0 else -side
		if way.dot(axis) < -0.001:
			continue
		var mouth := at - way * float(cfg.exit_m) + UP * lift
		if not sees(ev.tip, at + UP * 0.84) and not sees(ev.tip, mouth):
			continue
		var g := Door.gate(self, at, mouth, float(cfg.rim_m))
		if g.is_empty():
			continue
		g["axis"] = axis
		if get_meta(&"rolled_receipt","")=="space+chaos" and absf(g.dir.y)<0.91:
			g.axis = (g.dir as Vector3).cross(UP).normalized()
		g["kind"] = kind
		g["span"] = radius
		g["rim"] = g.r
		g["open"] = false
		g["second"] = reverse
		if reverse:
			g.due = float(g.due) + float(cfg.reply_s)
		elif kind in ["raise","wall"]:
			g.due = maxf(g.due, age + float(cfg.arm_s))
		var lasting_s := float(cfg.stand_s) if kind in ["raise", "wall"] else float(cfg.jet_s)
		g["until"] = float(g.due) + lasting_s
		g["next"] = float(g.due)
		gates.append(g)
		return true
	note("sheltered", at)
	return false


func _aim(point: Vector3, kind: String) -> void:
	if not point.is_finite():
		return
	var a := ground(point)
	# When the wand picked the front of thin cover, a visible open
	# side can serve the far floor. A closed recess cannot.
	var axis := flat_aim()
	var q := PhysicsRayQueryParameters3D.create(ev.tip, point + axis * 0.31, MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and absf(hit.normal.y) < 0.35:
		var beyond: Vector3 = hit.position + axis * float(cfg.beyond_m)
		var there := ground(beyond + UP * 0.51)
		if there.is_finite() and _place(there, float(cfg.bolt_m), kind, axis):
			return
	if a.is_finite():
		_place(a, float(cfg.bolt_m), kind, axis)


func bolt() -> void:
	_aim(ev.lock_point, "bolt")


func burst() -> void:
	var at := ground(feet_point() + flat_aim() * float(cfg.ring_m))
	if _place(at, float(cfg.burst_m), "burst", flat_aim()):
		var first: Dictionary = gates[0]
		if (first.dir as Vector3).dot(_flank(at, flat_aim())) > 0.98:
			_place(at, float(cfg.burst_m), "burst", flat_aim(), true)


func nova() -> void:
	for p: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
		_place(p, float(cfg.nova_m), "nova", (p - feet_point()).slide(UP).normalized())


func channel(ray: Dictionary) -> void:
	if not _channelled:
		_channelled = true
		_aim(ray.to if not ray.hit.is_empty() else ev.lock_point, "beam")


func site(at: Vector3, radius: float, kind: String) -> void:
	_place(at, radius, kind, flat_aim())


func after_pressure(f: Fighter, way: Vector3, low: bool) -> void:
	if low or not can_claim(f) or f.in_air() or Brace.braced(f, way, 0.51):
		return
	var span := float(cfg.reel_s) * clampf(float(home.room.dazes(f)), 0.0, 1.0)
	if span > 0.03 and RuneTrap.claim_control(f, span):
		f.stagger = maxf(f.stagger, span)
		note("control", f)


func _across(g: Dictionary, f: Fighter) -> Vector3:
	# An off-centre body may be closer to a flank than the mark is.
	# Project out any pull toward the caster at actual contact.
	var way: Vector3 = g.dir
	if get_meta(&"rolled_receipt","")=="space+chaos":
		return way
	var outward := (f.torso.global_position - source.torso.global_position).slide(UP).normalized()
	if way.dot(outward) < 0.0:
		way = way.slide(outward).normalized()
	return way if way.dot(g.dir) >= 0.68 else Vector3.ZERO


func _second(g: Dictionary, f: Fighter, at: Vector3, way: Vector3) -> void:
	var id := f.get_instance_id()
	if not _relay.has(id) or _rocked.has(id) or Brace.low(f) or f.in_air() or not can_claim(f):
		return
	if not f is Creature and SpellPhysics.beam_contact(g.exit, at, source).get("fighter") != f:
		return
	if (g.dir as Vector3).dot(_relay[id]) > -0.93 or Door.guarded(self, f, g, at, "air"):
		return
	_rocked[id] = true
	var dv := minf(float(cfg.rock_mps), float(home.room.limits().dv_mps))
	var mass := Knockback.body_mass(f)
	if f is Creature:
		mass = minf(mass, Knockback.body_mass(source)) * clampf(float(home.room.yields(f)), 0.0, 1.0)
	var impulse := dv * mass / maxf(0.1, Tuning.f("knockback.gain_hit") * Knockback.school_k("air"))
	Knockback.push_only(f, impulse, way, f.torso.global_position, "air")
	note("rocked", f)


func _in_gust(g: Dictionary, at: Vector3) -> bool:
	var ray := at - (g.exit as Vector3)
	if ray.dot(g.dir) <= 0.11 or absf(ray.y) > 1.73:
		return false
	var approach := ray if get_meta(&"rolled_receipt","")=="space+chaos" and absf(g.dir.y)>0.99 else ray.slide(UP)
	if absf(ray.dot(g.axis)) > float(g.span) or approach.normalized().dot(g.dir) < 0.47:
		return false
	return sees(g.exit, at)


# A creature's broad body can contain the outlet itself. Sample along the
# fixed jet, then test the live cell, never the box or the probe location.
func _gust_skin(g: Dictionary, beast: Creature) -> Dictionary:
	var mouth: Vector3 = g.exit
	var mark: Vector3 = g.at
	var across: Vector3 = g.dir
	var span := float(g.span)
	var depth := (mark - mouth).dot(across)
	for d: float in [maxf(0.12, depth - span), depth, depth + span * 0.5]:
		var cell := beast._nearest(mouth + across * d)
		if not beast.visual.cells.has(cell):
			continue
		var at := beast.cell_world(cell)
		if (at - mark).slide(UP).length() > span or not _in_gust(g, at):
			continue
		var part := beast.body_for(beast._section(cell))
		if is_instance_valid(part) and part.fighter == beast and not part.freeze and not part.severed and not part.missing:
			return {"f":beast, "mouth":mouth, "at":at, "part":part}
	return {}


# GateWind.pressure owns the Ward, budget, recoil and damage. Keep its
# point and limb on the same voxel for this synchronous pressure call.
func skin_at(f: Fighter, from: Vector3) -> Vector3:
	if _gust_hit.get("f") == f and _gust_hit.mouth == from:
		return _gust_hit.at
	return super(f, from)


func brushes(f: Fighter, at: Vector3, reach: float) -> VoxelPart:
	if _gust_hit.get("f") == f and _gust_hit.at == at:
		return _gust_hit.part
	return super(f, at, reach)


func _sweep(g: Dictionary) -> void:
	for f: Fighter in others():
		if not ready_for(f) or flat_gap(f, g.at) > float(g.span) or (_coat_target != 0 and f.get_instance_id() != _coat_target):
			continue
		var touch := {}
		var at: Vector3
		if f is Creature:
			touch = _gust_skin(g, f as Creature)
			if touch.is_empty():
				continue
			at = touch.at
		else:
			at = skin_at(f, g.exit)
			if not _in_gust(g, at):
				continue
		var id := f.get_instance_id()
		var way := _across(g, f)
		if way.is_zero_approx():
			continue
		if struck.has(id):
			if g.second:
				_second(g, f, at, way)
			continue
		_gust_hit = touch
		var paid := pressure(f, g.exit, way, 0.87 if g.kind in ["nova","burst","wall"] else 1.0)
		_gust_hit = {}
		if paid and g.kind == "burst" and not g.second:
			_relay[id] = g.dir


func advance(_dt: float) -> void:
	for g: Dictionary in gates.duplicate():
		if g.kind == "beam" and held >= 0.0:
			g.until = maxf(float(g.until), age + float(cfg.beat_s))
		if age >= float(g.until) or (g.kind == "beam" and held < 0.0):
			gates.erase(g)
			continue
		if age < float(g.next):
			continue
		g.next = age + float(cfg.read_s)
		if not g.open:
			if not Door.pass_once(self, g):
				gates.erase(g)
				note("closed", g.exit)
				continue
			g.open = true
			note("flank", g.exit)
			cue("hand_out", g.exit)
		elif not Door.clear(self, g.at, g.exit, g.r):
			gates.erase(g)
			note("closed", g.exit)
			continue
		_sweep(g)
		if not _carried and age >= _smoke_next:
			_smoke_next = age + float(cfg.smoke_s)
			_carried = Smoke.ferry(self, g)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for g: Dictionary in gates:
		if near_flat(g.at, at, float(g.span)):
			return g.at
	return Vector3.INF
