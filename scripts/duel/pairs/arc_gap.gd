extends "res://scripts/duel/pairs/razor.gd"
## Razor-Shock. A physical edge goes straight until an exposed conductor
## completes its circuit. No secondary arc, no remote sever or repeat hold.
const Sites := preload("res://scripts/duel/pairs/arc_gap_sites.gd")
const Spark := preload("res://scripts/duel/pairs/arc_gap_art.gd")
const Sink := preload("res://scripts/duel/pairs/ground_arc.gd")
var sparks := []
var _jolted := {}
var _jump := {}
var _bare := false
var _reach := 0.0
var _sweep_at := 0.0
var _reply := {}


func start() -> void:
	_reach = Tuning.f("combo.arc_gap.reach_m")
	if spec.form in ["bolt", "burst", "raise"]:
		court.solid.blade_walls.append(self)
	super()


func _exit_tree() -> void:
	if is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid.blade_walls.erase(self)
	super()


func busy() -> bool:
	return super() or not sparks.is_empty() or not _reply.is_empty()


func release_look() -> Dictionary:
	return {"chunks": [Spark.GOLD, Spark.TARNISH], "sparks": _impact_colors(), "light": Spark.ARC, "n": 12}


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": _impact_colors(), "fill": 0.06, "size": 0.042,
		"climb_s": 0.07, "burn_s": 0.15, "linger_s": 0.28, "emit": 1.35, "top": 0.66}


func _impact_colors() -> Array: return [Spark.GOLD, Spark.CORE] if _bare else [Spark.ARC, Spark.CORE]
func _drawing() -> Callable: return Spark.flying


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var n := thrown.size()
	super(at, way, k, turn, speed)
	if thrown.size() > n:
		thrown.back().set_meta(&"edge_turn", turn)
		thrown.back().set_meta(&"edge_k", k)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	_bare = p.has_meta(&"blunted") or p.has_meta(&"spent_charge")
	super(p, hit, k, turn)
	_bare = false


func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach_m := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if p.state != SolidPieces.FLY or p.ward_hit or not p.has_meta(&"unique_pair") or p.get_meta(&"unique_pair") != self:
		return {}
	if retired or p.has_meta(&"blunted") or p.has_meta(&"spent_charge"):
		return {}
	var best := {}
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var site := Sites.nearest(self, f, p.pos, p.pos + motion, p.radius + _reach)
		if site.is_empty():
			continue
		if best.is_empty() or site.fraction < best.fraction or (site.fraction == best.fraction and site.gap < best.gap):
			best = site
	if not best.is_empty():
		best.curtain = self
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if p.state != SolidPieces.FLY or retired:
		return false
	if _grounded(cut):
		# The rod ate the spark, but the physical edge still has to be swept.
		p.set_meta(&"spent_charge", true)
		return false
	var k := minf(float(p.get_meta(&"edge_k")), p.mass_kg * p.vel.length() / maxf(budget, 0.001))
	p.pos = cut.start
	p.state = SolidPieces.GONE
	p.outcome = "arc_gap"
	_discharge(cut, p.vel.normalized(), k, float(p.get_meta(&"edge_turn")))
	return true


func _grounded(site: Dictionary) -> bool:
	var stop := Sink.stop(court, site.start, site.at)
	if not stop.is_finite():
		return false
	sparks.append({"a": site.start, "b": stop, "born": age})
	note("grounded", stop)
	return true


func _discharge(site: Dictionary, way: Vector3, k: float, turn := 0.0) -> void:
	_jump = site
	super._slice(site.f, site.part, site.at, way, k * float(cfg.jump_k), turn)
	_jump = {}


func _prepare(h: HitEvent) -> void:
	if _bare:
		return
	h.charge_e = float(share.lightning) * float(cfg.shock_k if not _jump.is_empty() else cfg.sting_k) * h.momentum() / maxf(budget, 0.001)
	if not _jump.is_empty():
		h.can_sever = false
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"depth_k", float(cfg.jump_depth))
		h.set_meta(&"arc_gap", _jump.kind)
		h.heat = h.charge_e * 0.25


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", heat := 0.0) -> HitEvent:
	var h := super(f, part, at, way, J, school, kind, heat)
	if h == null or _jump.is_empty():
		return h
	var inv := part.global_basis.inverse()
	sparks.append({"a": _jump.start, "b": h.point, "p": part, "lp": part.to_local(h.point),
		"edge": inv * Art.edge(way, _sheet), "born": age})
	note("jump", _jump.kind)
	cue("fuse_spit", h.point)
	splash(h.point, -way, 8, 2.4, 0.035, _impact_colors(), 1.45)
	var id := f.get_instance_id()
	var span := float(cfg.limp_s) * float(home.room.dazes(f))
	if not _jolted.has(id) and not Knockback.guarded(f) and RuneTrap.claim_control(f, span):
		_jolted[id] = true
		if f is Creature:
			part.flinch_t = maxf(part.flinch_t, span)
			f.stagger = maxf(f.stagger, span)
		elif part in RuneTrap.shins_of(f):
			f.slow(span, 0.64)
		elif part.part_name in ["forearmL", "forearmR", "armL", "armR", "handL", "handR"]:
			f.slack_arms(span * 0.6, span * 0.4, 0.45)
		else:
			f.stagger = maxf(f.stagger, span)
		if not part.freeze:
			part.apply_central_impulse((way - UP * 0.75).normalized() * float(cfg.twitch_mps) * part.mass)
		note("limp", part.part_name)
	return h


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(sleeve):
		return
	coat = 0.0
	_reply = coat_hit(h, sleeve.global_position)
	note("burst_coat", sleeve.global_position)
	splash(sleeve.global_position, -h.velocity.normalized(), 14, 3.0, 0.045, _impact_colors(), 1.3)


func _answer() -> void:
	var sender := _reply
	_reply = {}
	if not is_instance_valid(source) or not source.alive:
		return
	var at: Vector3 = sender.at
	for f: Fighter in others():
		if not coat_from(f, sender) or DuelDodge.passing(f):
			continue
		var p := brushes(f, at, float(cfg.reach_m)) if f is Creature else Lips.hand(f, at)
		if not is_instance_valid(p):
			return
		var touch := p.global_position
		if f is Creature:
			touch = p.to_global(p.to_local(at).clamp(-p.half_ext, p.half_ext))
		if at.distance_to(touch) <= float(cfg.reach_m) and sees(at, touch):
			_slice(f, p, touch, at.direction_to(touch), 1.0)
			if struck.has(f.get_instance_id()):
				note("caught", p.part_name)
		return


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if spec.form == "beam" and not saw.is_empty() and is_instance_valid(p):
		var contact := Sites.nearest(self, f, saw.from, saw.to, _reach)
		if not contact.is_empty() and not _grounded(contact):
			_discharge(contact, way, k, turn)
			return
	# A rune takes a wet shin first. A coat only reaches a hand in contact.
	if spec.form in ["rune", "imbue"]:
		var root: Vector3 = trap.at + UP * 0.18 if spec.form == "rune" else source.torso.global_position
		var limbs := RuneTrap.shins_of(f) if spec.form == "rune" and not f is Creature else [p]
		for limb: VoxelPart in limbs:
			var site := Sites.nearest(self, f, limb.global_position, limb.global_position, limb.half_ext.length() + _reach, limb)
			if not site.is_empty() and sees(root, site.at):
				site.start = root
				if not _grounded(site):
					_discharge(site, way, k, turn)
					return
				_bare = true
				break
	super(f, p, at, way, k, turn)
	_bare = false


func _hunt() -> void:
	var at := hunt + UP * float(cfg.rise_m)
	var mark := Vector3.INF
	var high := float(cfg.wet_k)
	for f: Fighter in others():
		var aim := skin_at(f, at)
		if DuelDodge.passing(f) or at.distance_to(aim) > float(cfg.hunt_m) or not sees(at, aim):
			continue
		var weight := Sites.wetness(self, f)
		if weight > high:
			high = weight
			mark = aim
	if not mark.is_finite():
		super()
		return
	_send(at, at.direction_to(mark), 1.0, 0.0, float(cfg.hunt_mps))
	cue("stone_whistle", at)
	note("hunted", mark)
	note("wet_hunt")
	hunt = Vector3.INF


func _curtain() -> void:
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		for foot: Vector3 in posts:
			var site := Sites.nearest(self, f, foot, foot + UP * float(cfg.wall_high_m), float(cfg.wall_half_m) + _reach)
			if not site.is_empty() and not _grounded(site):
				var d := flat_aim()
				_discharge(site, d if d.dot(site.at - foot) >= 0.0 else -d, 1.0)
				break
	super()


func nova() -> void:
	super()
	fan = feet_point() + UP * float(cfg.hem_m)


func _ring() -> void:
	var span := spec.radius_m * minf(1.0, age / float(cfg.ring_s))
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var d := fan.direction_to(skin_at(f, fan)).slide(UP).normalized()
		var rim := fan + d * span
		var site := Sites.nearest(self, f, rim, rim, _reach + by_size("half_m"))
		if not site.is_empty() and sees(fan, rim) and not _grounded(site):
			_discharge(site, d, 1.0, -PI / 6.0)
	super()


func work(dt: float) -> void:
	sparks = sparks.filter(func(s): return age - s.born < float(cfg.scar_s if s.has("p") else cfg.snap_s))
	if not _reply.is_empty():
		_answer()
	super(dt)
	if saw.is_empty() or age < _sweep_at:
		return
	_sweep_at = age + float(cfg.beat_s)
	for f: Fighter in others():
		if f == saw.hit.get("fighter") or left_for(f) < 0.05 or blocked.has(f.get_instance_id()):
			continue
		var site := Sites.nearest(self, f, saw.from, saw.to, _reach)
		if not site.is_empty() and not _grounded(site):
			_discharge(site, saw.dir, float(cfg.saw_k), sin(age * 14.0) * 0.6)


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.wall_half_m) + _reach):
			return foot
	return super(at)


func paint(out: Array) -> void:
	Spark.paint(self, out)


func glows() -> Array:
	return Spark.glows(self)
