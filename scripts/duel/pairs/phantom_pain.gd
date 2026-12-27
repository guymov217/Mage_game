extends "res://scripts/duel/pairs/razor.gd"
## A real cut first. Never manufacture another wound, a fracture,
## raw drawing noise, or a new hit on the other side of the body.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Pain := preload("res://scripts/duel/pairs/phantom_art.gd")
var ghosts := []
var circle := {}
var _view := {}
var _spent := {}
var _flying: SolidPieces.Piece
var _checking := 0.0
var _reply := {}
var _waiting := []


func busy() -> bool:
	return super() or not ghosts.is_empty() or not circle.is_empty() or not _reply.is_empty() or not _waiting.is_empty()


func release_look() -> Dictionary:
	return {"chunks":[Pain.GILT, Pain.ROSE], "sparks":[Pain.PEARL, Pain.PINK], "light":Pain.PINK, "n":14}


func _impact_colors() -> Array:
	return [Pain.GILT, Pain.PINK, Pain.PEARL]


func _drawing() -> Callable:
	return Pain.flight


func _flash() -> Dictionary:
	return {"kind":"plaster", "colors":[Pain.GILT, Pain.PINK], "size":0.045, "fill":0.052, "emit":0.91,
		"climb_s":0.09, "burn_s":0.14, "linger_s":0.36, "top":0.71}


func _prepare(h: HitEvent) -> void:
	if spec.form in ["wall","raise","rune"]:
		h.can_sever = false
		h.set_meta(&"bone_safe", true)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if retired:
		return
	_flying = p
	super(p, hit, k, turn)
	_flying = null


func _seen(f: Fighter) -> bool:
	if _flying != null:
		return not _flying.has_meta(&"blunted") and bool(_view.get(_flying.id, {}).get(f, false))
	if spec.form == "wall" or spec.form == "rune":
		return bool(_view.get(0, {}).get(f, false))
	if spec.form == "nova":
		return Sight.sees(self, f, fan)
	return Sight.sees(self, f, Sight.point(source))


func _notice(f: Fighter, at: Vector3, key: int) -> void:
	if not at.is_finite() or not home.can_hit(f):
		return
	var gap := at.distance_to(Sight.point(f))
	if gap > float(cfg.glimpse_m) or gap < float(cfg.blink_m):
		return
	if Sight.sees(self, f, at):
		if not _view.has(key):
			_view[key] = {}
		_view[key][f] = true


func _watch() -> void:
	if age < _checking:
		return
	_checking = age + float(cfg.view_step_s)
	for f: Fighter in others():
		if not f is Creature and friend(f):
			continue
		for p: SolidPieces.Piece in thrown:
			if p.in_flight():
				_notice(f, p.pos, p.id)
		if not trap.is_empty():
			_notice(f, trap.at + UP * 0.16, 0)
		for foot: Vector3 in posts:
			_notice(f, foot + UP, 0)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float, turn := 0.0) -> void:
	if retired or not home.can_hit(f) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	super(f, p, at, dir, k, turn)


func strike(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, j: float, school: String, kind := "cut", heat := 0.0) -> HitEvent:
	var h := super(f, p, at, way, j, school, kind, heat)
	if h != null:
		h.set_meta(&"observed", _seen(f))
		if f is Creature and h.get_meta(&"observed"):
			_waiting.append({"f":f, "p":p, "point":at, "cells":f.visual.cell_count(), "tick":0})
	return h


func _landed(h: HitEvent, f: Fighter, part: VoxelPart, res: Dictionary) -> void:
	if retired:
		return
	if int(h.get_meta(&"razor", -1)) != cast_id:
		for g: Dictionary in ghosts.duplicate():
			if g.f == f and (h.momentum() > 0.05 or h.school == "light"):
				_clear(g, "new_hit")
		return
	if res.is_empty() or res.get("blocked", false) or part.severed or part.missing:
		return
	if not h.get_meta(&"observed", false):
		note("unseen", part)
		return
	# A Ward, a cloth-only snag or a deflection leaves no wound to copy.
	if (res.get("removed", []) as Array).is_empty() and float(res.get("dmg", 0.0)) <= 0.0:
		note("no_wound", part)
		return
	_copy(f, part, h.point)


static func opposite(f: Fighter, p: VoxelPart) -> VoxelPart:
	var name_ := String(p.part_name)
	if name_.ends_with("L") or name_.ends_with("R"):
		var paired := name_.left(-1) + ("R" if name_.ends_with("L") else "L")
		return f.by_name.get(paired)
	if f is Creature:
		var local := f.torso.to_local(p.global_position)
		local.x *= -1.0
		var other := f.torso.to_global(local)
		var best := INF
		var nearest: VoxelPart
		for candidate: VoxelPart in f.parts:
			if candidate == p or not is_instance_valid(candidate) or candidate.severed or candidate.missing:
				continue
			var at := f.torso.to_local(candidate.global_position)
			if at.x * local.x <= 0.0:
				continue
			var gap := other.distance_to(candidate.global_position)
			if gap < best:
				best = gap
				nearest = candidate
		return nearest
	return null


func _copy(f: Fighter, p: VoxelPart, at: Vector3) -> void:
	if _spent.has(f) or not home.can_hit(f) or DuelDodge.passing(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	var other := opposite(f, p)
	if not is_instance_valid(other) or other == p or other.severed or other.missing or other.freeze:
		note("unpaired", p)
		return
	_spent[f] = true
	var sec := Tuning.f("combo.phantom_pain_s") * float(home.room.dazes(f)) * minf(1.0, spec.power * 1.19)
	if Knockback.guarded(f) or not RuneTrap.claim_control(f, sec):
		return
	var limb := String(other.part_name)
	var foot := limb.begins_with("shin") or limb.begins_with("thigh")
	var local := p.to_local(at)
	var opposite_local := (local * Vector3(-1,1,1)).clamp(-other.half_ext, other.half_ext)
	ghosts.append({"f":f, "real":p, "mirror":other, "born":age, "ends":age + sec,
		"foot":foot, "here":local, "there":opposite_local})
	note("phantom", other)
	note("limp" if foot else "tremor", p)
	cue("snow_glint", other.to_global(opposite_local))


func _clear(g: Dictionary, why: String) -> void:
	ghosts.erase(g)
	note(why, g.mirror)


func _twitch(g: Dictionary, dt: float) -> void:
	var f: Fighter = g.f
	var p: VoxelPart = g.mirror
	if age >= g.ends or not home.can_hit(f) or not is_instance_valid(p) or p.freeze or p.severed or p.missing or not is_instance_valid(g.real) or g.real.severed or g.real.missing:
		_clear(g, "recovered")
		return
	var phase := (age - float(g.born)) * TAU * float(cfg.shake_hz)
	var scale := float(home.room.yields(f)) * Tuning.f("combo.payload_share") * clampf(spec.power, 0.58, 1.08)
	var push := Vector3.ZERO
	if g.foot:
		if f.slow_timer <= 0.0 or f.slow_factor >= Tuning.f("injury.leg_cut_walk"):
			f.slow(float(cfg.limp_s), Tuning.f("injury.leg_cut_walk"))
		push = (-p.linear_velocity.slide(UP) + UP * sin(phase * 0.47)).limit_length(1.0) * float(cfg.limp_mps2)
	else:
		push = (UP * sin(phase) + f.torso.global_basis.x * cos(phase * 1.44) * 0.54) * float(cfg.arm_mps2)
	var j := push * p.mass * dt * scale
	p.apply_central_impulse(j)
	f.torso.apply_central_impulse(-j)
	told["echo_Ns"] = float(told.get("echo_Ns", 0.0)) + j.length()


func _ring() -> void:
	var u := minf(1.0, age / float(cfg.ring_s))
	for found: Array in near(fan, spec.radius_m * u):
		var f: Fighter = found[0]
		if not struck.has(f.get_instance_id()):
			var p := leg(f)
			if is_instance_valid(p) and sees(fan, p.global_position):
				_slice(f, p, p.global_position, fan.direction_to(p.global_position), 1.0, -PI / 6.0)
	if u >= 1.0:
		fan = Vector3.INF


func _curtain() -> void:
	if age < float(cfg.arm_s):
		return
	for foot: Vector3 in posts:
		for item: Array in near(foot + UP, float(cfg.wall_half_m)):
			var f: Fighter = item[0]
			if struck.has(f.get_instance_id()):
				continue
			var p: VoxelPart = item[2] if f is Creature else Lips.hand(f, foot + UP)
			if is_instance_valid(p) and sees(foot + UP, p.global_position):
				_slice(f, p, p.global_position, flat_aim(), 0.83)


func _hunt() -> void:
	if not circle.is_empty():
		return
	var origin := hunt + UP * float(cfg.rise_m)
	for item: Array in near(origin, float(cfg.hunt_m)):
		var f: Fighter = item[0]
		if not f is Creature and friend(f):
			continue
		var p: VoxelPart = item[2]
		var dir := flat_aim()
		if not f is Creature:
			var caster: Caster = home.room.hand(f.slot)
			if is_instance_valid(caster):
				var side := "L" if caster.wizard.wand_side() == "R" else "R"
				p = f.by_name.get("forearm" + side, p)
				dir = f.torso.global_basis.x * (-1.0 if side == "L" else 1.0)
		circle = {"p":p, "f":f, "from":origin, "at":origin, "dir":dir, "born":age, "seen":false}
		hunt = Vector3.INF
		cue("stone_whistle", origin)
		break


func _orbit() -> void:
	var f: Fighter = circle.f
	var p: VoxelPart = circle.p
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		circle.clear()
		return
	var u := clampf((age - float(circle.born)) / float(cfg.orbit_s), 0.0, 1.0)
	var turn: Vector3 = circle.dir.rotated(UP, (u - 1.0) * PI * 0.57)
	var end := p.global_position + turn * float(cfg.orbit_m) + UP * (1.0 - u) * 0.37
	var next: Vector3 = circle.from.lerp(end, smoothstep(0.0, 0.54, u))
	if not sees(circle.at, next):
		circle.clear()
		return
	circle.at = next
	circle.seen = circle.seen or Sight.sees(self, f, next)
	if u >= 1.0:
		var n := thrown.size()
		_send(next, next.direction_to(p.global_position), 1.0, 0.0, cfg.hunt_mps)
		if thrown.size() > n and circle.seen:
			_view[thrown.back().id] = {f:true}
		circle.clear()


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if not retired and coat > 0.0 and is_instance_valid(sleeve):
		coat = 0.0
		_reply = coat_hit(h, sleeve.global_position)
		note("burst_coat")


func work(dt: float) -> void:
	if retired or not home.live():
		ghosts.clear()
		circle.clear()
		_reply.clear()
		_waiting.clear()
		fan = Vector3.INF
		posts.clear()
		stuck.clear()
		hunt = Vector3.INF
		coat = 0.0
		held = -1.0
		return
	_watch()
	super(dt)
	if not circle.is_empty():
		_orbit()
	if not _reply.is_empty():
		for f: Fighter in others():
			if not coat_from(f, _reply):
				continue
			var p := Lips.hand(f, _reply.at) if not f is Creature else brushes(f, _reply.at, float(cfg.reach_m))
			if is_instance_valid(p) and p.global_position.distance_to(_reply.at) <= float(cfg.reach_m) and sees(_reply.at, p.global_position):
				_slice(f, p, p.global_position, _reply.at.direction_to(p.global_position), 0.72)
		_reply.clear()
	for q: Dictionary in _waiting.duplicate():
		q.tick += 1
		if not home.can_hit(q.f) or q.tick >= 8:
			_waiting.erase(q)
		elif q.f.visual.cell_count() < q.cells:
			_waiting.erase(q)
			_copy(q.f, q.p, q.point)
	for g: Dictionary in ghosts.duplicate():
		_twitch(g, dt)


func felt(school: String, at: Vector3, r: float, energy: float, away: Vector3) -> void:
	super(school, at, r, energy, away)
	if school == "light":
		for g: Dictionary in ghosts.duplicate():
			if not home.can_hit(g.f) or not is_instance_valid(g.mirror):
				_clear(g, "recovered")
			elif at.distance_to(g.f.torso.global_position) < r + 0.62 or at.distance_to(g.mirror.global_position) < r:
				_clear(g, "cleared")


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	for g: Dictionary in ghosts.duplicate():
		if not home.can_hit(g.f) or not is_instance_valid(g.mirror):
			_clear(g, "recovered")
			continue
		var at: Vector3 = g.mirror.global_position
		if g.f == skin or Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) < width + float(cfg.mirror_m):
			_clear(g, "cleared")


func paint(out: Array) -> void:
	Pain.paint(self, out)


func glows() -> Array:
	if not ghosts.is_empty() and is_instance_valid(ghosts[0].mirror):
		return [{"at":ghosts[0].mirror.global_position, "c":Pain.PINK, "e":1.14, "r":1.34}]
	return []
