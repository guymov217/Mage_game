extends "res://scripts/duel/pairs/pair_forms.gd"
## A front that tips downwind and a column that falls from above.
## Both pay once at the real first surface. Only an incoming front
## meets a front Ward. A guard blocks control, never the warning.
const StormArt := preload("res://scripts/duel/pairs/tipped_air_art.gd")
var down := false
var jet := {}
var gates := []
var lifted := {}
var claims := {}
var impacts := []
var _next := 0.0
var _reply := {}
var _coat_target := 0


func start() -> void:
	down = spec.subject == "gravity"
	lasting = true
	super()


func release_look() -> Dictionary:
	var c := StormArt.MINT if spec.subject == "gravity" else StormArt.IRIS
	return {"chunks":[StormArt.INK, StormArt.SKY], "sparks":[c, StormArt.WHITE], "light":c, "n":12}


func ready_for(f: Fighter) -> bool:
	if retired or not home.can_hit(f) or f == source or blocked.has(f.get_instance_id()) or DuelDodge.passing(f):
		return false
	if f is Creature:
		return not _allied_summon(f)
	return not friend(f)


func can_claim(f: Fighter) -> bool:
	if not ready_for(f) or lifted.has(f.get_instance_id()) or Knockback.guarded(f) or is_instance_valid(f.grabbed_by):
		return false
	if f is Creature:
		return not (f as Creature).boss and float(home.room.yields(f)) > 0.0 and not (f as Creature).reactor().guarded()
	return f.state == "stand" and f.holding == null and f.keep_feet_t <= 0.0 and not bool(f.mods.get("unstoppable", false)) and "step" not in RuneTrap.takes(f)


func loose_chunk(b: Breakable.Piece) -> bool:
	return is_instance_valid(b) and b.is_inside_tree() and not b.is_queued_for_deletion() and b.get_world_3d() == get_world_3d() \
		and b.is_in_group(&"ammo") and not b.freeze and not b.has_meta(&"hour_debris") and b.mass <= 14.0


func open_line(a: Vector3, b: Vector3, chunk: Breakable.Piece = null) -> bool:
	if chunk == null:
		return sees(a, b)
	var omit: Array[RID] = [chunk.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK, omit)).is_empty()


func pressure(f: Fighter, from: Vector3, d: Vector3, k: float, radial := Vector3.ZERO) -> bool:
	if not ready_for(f) or struck.has(f.get_instance_id()):
		return false
	var at := skin_at(f, from)
	if not sees(from, at):
		return false
	var p: VoxelPart
	if f is Creature:
		p = brushes(f, at, 1.05)
	else:
		var trace := SpellPhysics.beam_contact(from, at, source)
		if not trace.is_empty() and trace.get("fighter") == f:
			p = trace.part
			at = trace.at
		elif from.distance_to(at) < 0.62:
			p = brushes(f, from, 0.69)
		else:
			return false
	if not is_instance_valid(p) or p.severed or p.missing:
		return false
	if d.is_zero_approx():
		d = flat_aim()
	d = d.normalized()
	if not down and warded(f, d, at, "air"):
		return false
	var value := budget * float(cfg.hit_k) * k
	if p == f.head:
		value *= 0.61
	var h := blow(f, p, at, d, value, spec.subject)
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.64, 1.0))
	var dv := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.71, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	var axis := radial.slide(UP).normalized() if down else d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = (f.torso.global_position - from).slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	pay_off(f, axis, dv, StormArt.pay(down), spec.subject)
	impacts.append({"at":h.point, "dir":d, "born":age})
	note("front", p)
	if can_claim(f) and not claims.has(f.get_instance_id()):
		claims[f.get_instance_id()] = true
		var span := duration() * clampf(float(home.room.dazes(f)), 0.0, 1.0)
		if span > 0.03 and RuneTrap.claim_control(f, span):
			begin(f, axis, span)
			note("control", f)
	return true


func site(_at: Vector3, _radius: float, _kind: String) -> void: pass
func duration() -> float: return 0.0
func begin(_f: Fighter, _axis: Vector3, _span: float) -> void: pass
func channel(_jet: Dictionary) -> void: pass
func advance(_dt: float) -> void: pass
func active() -> bool: return false
func interrupt(_at: Vector3, _r: float) -> void: pass


func wall() -> void:
	for p: Vector3 in row(int(cfg.posts), float(cfg.half_m)):
		if sees(ev.tip, p + UP * 0.51):
			site(p, float(cfg.wall_m), "wall")
	cue("charge_hum_rise", ev.tip)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.39):
		site(at, float(cfg.raise_m), "raise")


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.19):
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func _spring() -> void:
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if not ready_for(f) or f.in_air() or flat_gap(f, trap.at) > float(trap.r) or not sees(trap.at + UP * 0.21, f.torso.global_position):
			continue
		if trap.get("foot", 0) != f.get_instance_id():
			trap["foot"] = f.get_instance_id()
			return
		site(trap.at, maxf(float(trap.r), float(cfg.wall_m)), "rune")
		note("sprung", f)
		trap.clear()
		return
	trap.erase("foot")


func imbue() -> void:
	set_coat(_hit)
	cue("palm_runes_seal", ev.tip)


func _hit(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or h.momentum() <= 0.0 or h.kind == "burn":
		return
	coat = 0.0
	_reply = coat_hit(h, p.global_position if is_instance_valid(p) else source.torso.global_position)
	note("shed", p)


func _answer() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_reply = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("shed")
	if _reply.is_empty():
		return
	for f: Fighter in others():
		if not ready_for(f) or not coat_from(f, _reply):
			continue
		var p := brushes(f, _reply.at, float(cfg.coat_m))
		if is_instance_valid(p) and sees(_reply.at, p.global_position):
			if down:
				var foot := ground(p.global_position)
				if foot.is_finite():
					_coat_target = f.get_instance_id()
					site(foot, float(cfg.get("bolt_m", cfg.wall_m)), "imbue")
			else:
				pressure(f, _reply.at, p.global_position - _reply.at, 0.79)
		break
	_reply.clear()


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if not trap.is_empty():
		_spring()
	if coat > 0.0 or not _reply.is_empty():
		_answer()
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and age >= _next:
			_next = age + float(cfg.beat_s)
			channel(jet)
	else:
		jet.clear()
	impacts = impacts.filter(func(q): return age - float(q.born) < 0.31)
	advance(dt)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if not retired and school == "levitation":
		for f: Fighter in others():
			if ready_for(f) and brushes(f, at, r) != null and sees(at, skin_at(f, at)):
				lifted[f.get_instance_id()] = true
				note("lifted", f)
		interrupt(at, r)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for q: Dictionary in gates:
		if near_flat(q.at, at, float(q.r)):
			return q.at
	return Vector3.INF


func busy() -> bool:
	return not gates.is_empty() or not impacts.is_empty() or not _reply.is_empty() or active()


func retire() -> void:
	super()
	gates.clear()
	impacts.clear()
	_reply.clear()
	jet.clear()
	trap.clear()
	held = -1.0
	coat = 0.0


func paint(out: Array) -> void:
	StormArt.paint(self, out)


func glows() -> Array:
	if not impacts.is_empty():
		return [{"at": impacts.back().at, "c": StormArt.MINT if down else StormArt.IRIS, "e":1.32, "r":1.89}]
	if not gates.is_empty():
		return [{"at": gates[0].at + UP, "c": StormArt.MINT if down else StormArt.IRIS, "e":0.81, "r":1.97}]
	return []
