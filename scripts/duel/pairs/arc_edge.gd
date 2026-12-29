extends "res://scripts/duel/pairs/razor.gd"
## A locked plane is either a full Razor on a fixed bearing (Pure Edge)
## or a shallow, guided cut across the fastenings (Unlace).
const CutArt := preload("res://scripts/duel/pairs/arc_edge_art.gd")
var cuts := []
var spent_force := false
var _plain := false
var _emitted := false
var _axis := Vector3.RIGHT
var _scale := 1.0
var _soft := false


func release_look() -> Dictionary:
	return {"chunks": CutArt.GLASS, "sparks": _impact_colors(), "n": 12, "light": CutArt.GLASS[2]}


func busy() -> bool:
	return super() or not cuts.is_empty()


func _impact_colors() -> Array:
	return [CutArt.PEARL, CutArt.GOLD] if spec.subject == "blades" else [CutArt.PEARL, CutArt.COPPER]


func _flash() -> Dictionary:
	return {"kind": "plaster", "colors": _impact_colors(), "size": 0.048, "fill": 0.087,
		"top": 0.96, "climb_s": 0.09, "burn_s": 0.13, "linger_s": 0.67}


func _send(at: Vector3, way: Vector3, k: float, _turn := 0.0, speed := -1.0) -> void:
	var p := throw_body(spec.subject, budget * k, _meets.bind(k, 0.0), CutArt.flying.bind(spec.subject == "blades", by_size("half_m")), at, way, speed)
	if p == null:
		return
	p.hits = 1
	p.kind = "cut"
	p.set_meta(&"range_from", at)
	if spent_force:
		p.set_meta(&"unbound", true)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if retired or p.has_meta(&"swallowed"):
		p.state = SolidPieces.GONE
		return
	_plain = p.has_meta(&"unbound") or p.has_meta(&"blunted")
	_emitted = true
	super(p, hit, k, turn)
	_emitted = false
	_plain = false


func _valid(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and f != source and home.can_hit(f) and (f is Creature or not friend(f)) and not DuelDodge.passing(f)


func _flat_edge(d: Vector3) -> Vector3:
	var e := d.cross(UP)
	return e.normalized() if e.length_squared() > 0.001 else Vector3.RIGHT.slide(d).normalized()


func _answer_razor() -> void:
	# A physical grip identifies a particular hand. Use it before the
	# generic sleeve path, which has only a sender and a contact point.
	if is_instance_valid(source) and source.grabbed_by is Fighter:
		var f := source.grabbed_by as Fighter
		if _valid(f) and not f is Creature and coat_from(f, _razor_reply) and f.holding is Dictionary:
			var side := String(f.holding.get("side", ""))
			if side in ["L", "R"] and f.holding.get("target") is Dictionary and f.holding.target.get("f") == source:
				var p: VoxelPart = f.arm[side].fore
				var a: Vector3 = _razor_reply.at
				_razor_reply = {}
				if is_instance_valid(p) and a.distance_to(p.global_position) <= float(cfg.reach_m) and sees(a, p.global_position):
					_slice(f, p, p.global_position, a.direction_to(p.global_position), 1.0)
					if struck.has(f.get_instance_id()):
						note("caught", p.part_name)
				return
	super()


func bearing(_f: Fighter, _part: VoxelPart, way: Vector3) -> Vector3:
	return _flat_edge(way)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if retired or not _valid(f) or not is_instance_valid(p) or p.missing or p.severed:
		return
	var id := f.get_instance_id()
	var first := not struck.has(id)
	if not first and spec.form not in ["burst", "beam"]:
		return
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	_soft = _plain if _emitted else spent_force
	var dull := spec.subject == "arcane" and (_soft or p.stone)
	if warded(f, d, at, spec.subject):
		return
	if not dull and SpellHits.turned_by_ice(p, "cut", spec.subject):
		note("deflected", p.part_name)
		cue("brand_clang", at)
		return
	_axis = Art.edge(d, turn) if _soft else bearing(f, p, d)
	_scale = maxf(0.1, f.S)
	var h := blow(f, p, at, d, k * budget, spec.subject, "blunt" if dull else "cut")
	if h == null:
		return
	if first:
		var push := d.slide(UP).normalized()
		var speed := minf(Tuning.f("combo.max_push"), float(cfg.recoil_mps) * sqrt(clampf(spec.power, 0.53, 1.18)))
		pay_off(f, flat_aim() if push.is_zero_approx() else push, speed, _flash(), spec.subject)
		cue("brand_clang" if dull else "impact_blades_body", at)
		note("blow" if dull else "cut", p.part_name)
	if f is Creature:
		note("beast_edge", f.get_instance_id())
		if not dull:
			flash_line(h.point, _axis, by_size("half_m") * 1.8)


func _prepare(h: HitEvent) -> void:
	h.set_meta(&"pair", spec.subject + "+" + spec.payload)
	h.set_meta(&"arc_axis", _axis)
	h.set_meta(&"arc_local", cast_id)


func strike(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "cut", heat := 0.0) -> HitEvent:
	var h := super(f, part, at, way, J, school, kind, heat)
	if h != null and h.kind == "cut":
		SpellHits.set_edge(h, _axis * by_size("half_m") * 2.0)
	return h


func landed_edge(_f: Fighter, _p: VoxelPart, _h: HitEvent, _res: Dictionary) -> void:
	pass


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or h.get_meta(&"arc_local", -1) != cast_id or h.kind != "cut" or h.get_meta(&"native_edge",h.get_meta(&"pair", "")) != spec.subject + "+" + spec.payload:
		return
	if not is_instance_valid(f) or f is Creature or not is_instance_valid(p) or p.severed or p.missing or p.stone or res.is_empty() or res.get("blocked", false) or res.get("deflected", false):
		return
	landed_edge(f, p, h, res)


func flash_line(at: Vector3, axis: Vector3, half: float) -> void:
	cuts.append({"at": at, "axis": axis, "half": half, "born": age})


func _key_contact(at: Vector3, r: float) -> bool:
	if not saw.is_empty() and Geometry3D.get_closest_point_to_segment(at, saw.from, saw.to).distance_to(at) <= r:
		return true
	if hunt.is_finite() and Geometry3D.get_closest_point_to_segment(at, hunt, hunt + UP * float(cfg.rise_m)).distance_to(at) <= r:
		return true
	if not trap.is_empty() and trap.at.distance_to(at) <= r:
		return true
	if coat > 0.0 and source.torso.global_position.distance_to(at) <= r:
		return true
	if fan.is_finite() and at.distance_to(fan) <= spec.radius_m + r:
		return true
	for p: Vector3 in posts:
		if Geometry3D.get_closest_point_to_segment(at, p, p + UP * float(cfg.wall_high_m)).distance_to(at) <= r:
			return true
	return false


func alter(at: Vector3, r: float, swallow: bool) -> bool:
	var changed := false
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.pos.distance_to(at) > r or not sees(at, p.pos):
			continue
		if swallow:
			p.set_meta(&"swallowed", true)
			p.state = SolidPieces.GONE
		else:
			p.set_meta(&"unbound", true)
			pairs_off(p)
		changed = true
	if _key_contact(at, r):
		changed = true
		spent_force = true
		if swallow:
			posts.clear()
			hunt = Vector3.INF
			fan = Vector3.INF
			saw.clear()
			held = -1.0
			trap.clear()
			coat = 0.0
	if changed:
		cue("brand_clang", at)
		splash(at, UP, 13, 2.8, 0.045, CutArt.GLASS, 0.57)
	return changed


func pairs_off(p: SolidPieces.Piece) -> void:
	for node in get_children():
		if node is Carrier and node.piece == p:
			node.paint = Art.flying.bind(0.0, by_size("half_m")) if spec.subject == "blades" else CutArt.dull


func work(dt: float) -> void:
	for l: Dictionary in cuts.duplicate():
		if age - float(l.born) >= float(cfg.line_s):
			cuts.erase(l)
	if retired or not is_instance_valid(source) or not source.alive:
		retire()
		return
	if coat > 0.0 and source.grabbed_by is Fighter and is_instance_valid(source.grabbed_by):
		coat = 0.0
		_razor_reply = coat_grab(source.grabbed_by, source.torso.global_position)
		note("burst_coat", source.torso.global_position)
	super(dt)


func retire() -> void:
	super()
	held = -1.0
	coat = 0.0
	_razor_reply.clear()
	posts.clear()
	seams.clear()
	cuts.clear()
	saw.clear()
	stuck.clear()
	hunt = Vector3.INF
	fan = Vector3.INF
	trap.clear()


func paint(out: Array) -> void:
	CutArt.paint(out, self)


func glows() -> Array:
	return CutArt.glow(self)
