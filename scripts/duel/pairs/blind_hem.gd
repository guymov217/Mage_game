extends "res://scripts/duel/pairs/pair_forms.gd"
## Shadow then Blades. An unbroken running stitch slips through the lining,
## cuts once on the far side and bleeds through after the flash has faded.
const Art := preload("res://scripts/duel/pairs/blind_hem_art.gd")
const Wisp := preload("res://scripts/duel/pairs/shadow_wisp.gd")
const Plates := preload("res://scripts/duel/pairs/fern_surface.gd")
var look := {"bright": false, "haze": false}
var seams := []
var stains := []
var jet := {}
var _pending := false
var _shed := {}
var _scan := 0.0
var _waiting_to := 0.0


func start() -> void:
	lasting = spec.form in ["wall", "raise", "rune", "imbue"]
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.INK, "sparks": [], "light": Color.BLACK, "n": 11}


func bolt() -> void:
	var p := throw_body("shadow", budget, _land, Art.wisp.bind(look), ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		Wisp.launch(self, p)
		cue("steam_hiss", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif hit.get("fighter") != null:
		_cut(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		note("cover")
		splash(hit.at, hit.normal, 8, 1.46, 0.057, Art.INK)


func burst() -> void:
	_pending = true


func nova() -> void:
	_pending = true


func wall() -> void:
	_pending = true
	_scan = float(cfg.arm_s)


func raise() -> void:
	_pending = true


func beam() -> void:
	super()
	cue("steam_hiss", ev.tip)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.23):
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed_coat)
	cue("mud_out", ev.tip)


func _shed_coat(h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	_shed = coat_hit(h, p.global_position) if h != null else coat_grab(source.grabbed_by, p.global_position)
	note("shed")


func _curtain(at: Vector3, r: float) -> void:
	if at.is_finite() and sees(ev.tip, at):
		seams.append({"at": at, "r": r})


func _unfold() -> void:
	_pending = false
	match spec.form:
		"burst":
			_reach(ev.tip, float(cfg.burst_m))
		"nova":
			_reach(feet_point() + UP, float(cfg.nova_m))
		"wall":
			for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
				_curtain(foot + UP * 1.04, float(cfg.wall_m))
		"raise":
			_curtain(spot_ahead() + UP * 1.12, float(cfg.raise_m))
	cue("steam_hiss", ev.tip)


func _reach(at: Vector3, r: float, reply := {}) -> void:
	for row_: Array in near(at, r):
		var f: Fighter = row_[0]
		if not reply.is_empty() and not coat_from(f, reply):
			continue
		if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var p: VoxelPart = row_[2]
		var dir := at.direction_to(p.global_position)
		if spec.form == "burst" and dir.slide(UP).angle_to(flat_aim()) > deg_to_rad(float(cfg.fan_deg)):
			continue
		if spec.form == "wall":
			dir = flat_aim()
		_cut(f, p, skin_at(f, at) if f is Creature else p.global_position, dir)


func _cut(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3) -> void:
	if retired or not home.can_hit(f) or f.untouchable or not is_instance_valid(p) or p.missing or p.severed \
			or (not f is Creature and friend(f)) or DuelDodge.passing(f) or struck.has(f.get_instance_id()):
		return
	var way := dir.normalized() if not dir.is_zero_approx() else flat_aim()
	if warded(f, way, at, "shadow"):
		return
	var lip := at if f is Creature else _comes_in(p, at, way)
	if p.stone or Plates.covered(f, p, lip, float(cfg.plate_m) * f.S):
		blocked[f.get_instance_id()] = true
		note("plate", lip)
		cue("orb_seat", lip)
		splash(lip, -way, 7, 1.61, 0.052, Art.INK)
		return
	var j := minf(float(cfg.max_j), budget * Tuning.f("combo.payload_share") * float(cfg.edge_k))
	var h := blow(f, p, lip, way, j, "blades", "cut")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"lining", get_instance_id())
	_waiting_to = age + 0.62
	# No second strike. A wizard's payoff follows the accepted queue event.
	# The creature director owns its own landing and material.
	if f is Creature:
		_mark(f, p, lip, way)


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or h.get_meta(&"lining", 0) != get_instance_id() or f is Creature or res.get("blocked", false):
		return
	if not is_instance_valid(p) or p.missing or p.severed or float(res.get("dmg", 0.0)) <= 0.0:
		return
	_mark(f, p, h.point, -h.normal)


func _mark(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3) -> void:
	var way := dir.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	var speed := lerpf(Tuning.f("shadow.impact_floor"), float(cfg.push_mps), clampf(spec.power, 0.0, 1.0))
	pay_off(f, way, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.silk(), "blades")
	var local := p.to_local(at)
	var facing := (p.global_transform.basis.orthonormalized().inverse() * -dir).normalized()
	stains.append({"p": p, "lip": local, "normal": facing, "born": age, "seen": false})
	note("nick", p)
	cue("steam_hiss", at)


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school == "light":
		Wisp.bend(self, look, at, r, from)
	elif school == "earth":
		for seam: Dictionary in seams.duplicate():
			if at.distance_to(seam.at) <= r + float(seam.r) and sees(at, seam.at):
				seams.erase(seam)
				note("buried")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for s: Dictionary in seams:
		if near_flat(s.at, at, float(s.r)):
			return s.at
	return Vector3.INF


func work(dt: float) -> void:
	if retired:
		return
	Wisp.travel(self, look)
	if _pending:
		_unfold()
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and jet.hit.get("fighter") != null:
			_cut(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var p := leg(f)
			var base: Vector3 = trap.at + UP * 0.19
			trap.clear()
			if not is_instance_valid(p) or p.severed or p.missing:
				p = f.torso
			if sees(base, p.global_position):
				_cut(f, p, p.global_position, (UP + flat_aim() * 0.39).normalized())
			splash(base, UP, 16, 2.7, 0.054, Art.INK)
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_shed_coat(null, source.torso)
	if not _shed.is_empty():
		_reach(_shed.at, float(cfg.coat_m), _shed)
		_shed.clear()
	if age >= float(cfg.life_s):
		seams.clear()
	elif age >= _scan:
		_scan = age + float(cfg.scan_s)
		for seam: Dictionary in seams:
			_reach(seam.at, seam.r)
	for spot: Dictionary in stains.duplicate():
		var elapsed := age - float(spot.born)
		if not is_instance_valid(spot.p) or spot.p.severed or spot.p.missing or elapsed >= float(cfg.fade_s):
			stains.erase(spot)
		elif not spot.seen and elapsed >= float(cfg.stain_s):
			spot.seen = true
			note("stain", spot.p)


func busy() -> bool:
	return age < _waiting_to or _pending or not _shed.is_empty() or not seams.is_empty() or not stains.is_empty() \
			or (spec.form in ["burst", "nova"] and age < float(cfg.flutter_s))


func retire() -> void:
	super()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	seams.clear()
	stains.clear()
	trap.clear()
	jet.clear()
	_shed.clear()
	_pending = false
	held = -1.0
	coat = 0.0


func paint(out: Array) -> void:
	Art.paint(self, out)
