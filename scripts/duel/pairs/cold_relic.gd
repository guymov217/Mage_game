extends "res://scripts/duel/pairs/wind_bones.gd"
## The shared ledger is the only wind-bones behaviour used here.
## Both orders pierce on contact. Their follow-up movement is separate.
const Frost := preload("res://scripts/duel/pairs/cold_relic_art.gd")
var _answer := {}
var _probe := 0.0
var _beamed := false


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":Frost.ICE, "sparks":[Rib.MINT, Frost.WHITE], "light":Frost.CYAN, "n":14}


func prick(f: Fighter, p: VoxelPart, at: Vector3, direction: Vector3, again := false, heavy := false) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.severed or p.missing:
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and not again:
		return false
	var d := flat_aim() if direction.is_zero_approx() else direction.normalized()
	if warded(f, d, at, spec.subject):
		return false
	var k := float(cfg.hit_k) if first else 0.24
	var h := blow(f, p, at, d, budget * k, spec.subject, "blunt" if heavy else "stab")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	KnockbackModel.set_push(h, 0.21 if heavy else 0.1)
	eats(h, float(cfg.bite_m) * (1.0 if first else 0.51))
	if not heavy and spec.subject == "ice":
		p.frozen_until = maxf(float(p.frozen_until), VoxelPart.clock() + 0.19)
	if first:
		var flat := d.slide(UP).normalized()
		var speed := float(cfg.push_mps) / maxf(0.1, Tuning.f("knockback.gain_hit"))
		pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), speed, Frost.mark(), spec.subject)
	note("weight" if heavy else "pierced", f)
	splash(h.point, UP - d * 0.4, 8, 2.01, 0.055, Frost.ICE)
	return true


func bolt() -> void:
	var p := throw_body(spec.subject, budget, _land, Frost.shard if spec.subject == "ice" else Frost.spear, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		p.kind = "stab"
		p.can_sever = false
		p.hits = p.bounces + 1
		if spec.subject == "ice":
			p.mass_kg = 0.4
			p.heat = -1.0
	cue("ice_grow", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		prick(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		splash(hit.at, hit.normal, 13, 2.13, 0.088, Frost.ICE)
	cue("ice_crack", hit.at)
	if not p.has_meta(&"melted"):
		follow(hit.at + hit.normal * 0.109, "bolt")


func follow(_at: Vector3, _mode: String) -> void:
	pass


func volley(at: Vector3, r: float, fan := false) -> void:
	pulses.append({"a":at,"way":flat_aim(),"r":r,"ring":not fan,"born":age,"span":0.38})
	for q: Array in near(at, r):
		var p: VoxelPart = q[2]
		var d := at.direction_to(p.global_position)
		if not fan or d.slide(UP).dot(flat_aim()) > 0.32:
			prick(q[0], p, p.global_position, d)
	cue("ice_crack", at)


func burst() -> void:
	var at := source.torso.global_position
	volley(at, float(cfg.burst_m), true)
	follow(at + flat_aim() * 1.93, "burst")


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		volley(at + UP * 0.63, float(cfg.raise_m))
		follow(at, "raise")


func imbue() -> void:
	set_coat(_shed)
	cue("ice_grow", ev.tip)


func _shed(h: HitEvent, _part: VoxelPart) -> void:
	coat = 0.0
	_answer = coat_hit(h, source.torso.global_position)
	note("shed")


func _answer_grab() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_answer = coat_grab(source.grabbed_by, source.torso.global_position)
		if not _answer.is_empty():
			coat = 0.0
			note("shed")
	if _answer.is_empty():
		return
	var a: Vector3 = _answer.at
	for item: Array in near(a, float(cfg.grab_m)):
		var f: Fighter = item[0]
		if not coat_from(f, _answer):
			continue
		var p := brushes(f, a, float(cfg.grab_m))
		if p != null and sees(a, p.global_position):
			prick(f, p, p.global_position, a.direction_to(p.global_position))
		break
	_answer.clear()


func _row() -> void:
	for at: Vector3 in posts:
		var a := at + UP * 0.66
		for item: Array in near(a, float(cfg.gate_m)):
			var p: VoxelPart = item[2]
			prick(item[0], p, p.global_position, a.direction_to(p.global_position))


func _trap() -> void:
	var f := sprung(true)
	if f == null:
		return
	var post: Vector3 = trap.at
	trap.clear()
	var p := brushes(f, post, float(cfg.rune_m) + 0.4) if f is Creature else leg(f)
	if p != null and sees(post + UP * 0.24, p.global_position):
		prick(f, p, p.global_position, UP)
	follow(post, "rune")


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if held >= 0.0:
		jet = stream(dt)
		if not _beamed and not jet.is_empty() and jet.hit.get("fighter") != null:
			if prick(jet.hit.fighter, jet.hit.part, jet.to, jet.dir):
				_beamed = true
				follow(jet.to, "beam")
	if coat > 0.0 or not _answer.is_empty():
		_answer_grab()
	if not trap.is_empty():
		_trap()
	if age >= _probe and age >= float(cfg.arm_s) and not posts.is_empty():
		_probe = age + float(cfg.probe_s)
		_row()


func busy() -> bool:
	return super() or not _answer.is_empty()


func retire() -> void:
	_answer.clear()
	super()


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.set_meta(&"melted", true)
			if spec.subject == "ice":
				p.state = SolidPieces.GONE
			note("melted", p.pos)
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap.clear()
	if coat > 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		coat = 0.0
	posts = posts.filter(func(a): return not near_flat(a, at, r))


func paint(out: Array) -> void:
	Frost.paint(self, out)
