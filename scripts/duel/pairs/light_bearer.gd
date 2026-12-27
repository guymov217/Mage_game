extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared geometry for light-bearing pairs. A hit and a visible light
## are separate decisions. Ground samples never reach through cover.
var jet := {}
var anchors := []
var _pending := false
var _reply := Vector3.INF
var _scan := 0.0


func start() -> void:
	lasting = true
	super()


func _eligible(f: Fighter) -> bool:
	return home.can_hit(f) and (f is Creature or not friend(f)) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func _hit(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, style: Dictionary, k := 1.0) -> bool:
	if not _eligible(f) or not is_instance_valid(part) or part.severed or part.missing or struck.has(f.get_instance_id()):
		return false
	if way.is_zero_approx():
		way = flat_aim()
	if warded(f, way, at, spec.subject):
		return false
	var h := blow(f, part, at, way, budget * float(cfg.hit_k) * k, "light" if f is Creature and spec.subject == "telekinesis" else spec.subject)
	if h == null:
		return false
	var power := clampf(sqrt(spec.power * k), 0.71, 1.0)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.opening_m) * power)
	var dir := way.slide(UP).normalized()
	var speed := float(cfg.push_mps) * power / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if dir.is_zero_approx() else dir, speed, style, "light" if spec.subject == "telekinesis" else spec.subject)
	note("impact", h.point)
	return true


func reach(_f: Fighter, _p: VoxelPart, _at: Vector3, _dir: Vector3) -> void: pass
func touched(_at: Vector3) -> void: pass
func open_form() -> void: pass
func during(_dt: float) -> void: pass
func scan() -> void: pass
func left() -> bool: return false


func _range(at: Vector3, r: float, fan := false) -> void:
	if not at.is_finite():
		return
	for hit: Array in near(at, r):
		var f: Fighter = hit[0]
		if not _eligible(f) or struck.has(f.get_instance_id()):
			continue
		var lip := skin_at(f, at)
		var dir := at.direction_to(lip)
		if fan and dir.slide(UP).angle_to(flat_aim()) > deg_to_rad(float(cfg.fan_deg)):
			continue
		if spec.form == "wall" or dir.is_zero_approx():
			dir = flat_aim()
		reach(f, hit[2], lip, dir)


func _wall() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half_m)):
		if sees(ev.tip, foot + UP):
			anchors.append(foot + UP)


func _rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.27):
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	coat = 0.0
	_reply = p.global_position
	note("shed")


func work(dt: float) -> void:
	if retired:
		return
	if _pending:
		_pending = false
		open_form()
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var at: Vector3 = trap.at + UP * 0.81
			trap.clear()
			_range(at, float(cfg.rune_m) + 0.35)
			touched(at)
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_shed(null, source.torso)
	if _reply.is_finite():
		_range(_reply, float(cfg.coat_m))
		touched(_reply)
		_reply = Vector3.INF
	during(dt)
	if age >= float(cfg.life_s):
		anchors.clear()
	if age >= _scan:
		_scan = age + float(cfg.scan_s)
		for at: Vector3 in anchors:
			_range(at, float(cfg.raise_m) if spec.form == "raise" else float(cfg.wall_m))
		scan()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for p: Vector3 in anchors:
		if near_flat(p, at, float(cfg.raise_m) if spec.form == "raise" else float(cfg.wall_m)):
			return p
	return Vector3.INF


func busy() -> bool:
	return _pending or _reply.is_finite() or not anchors.is_empty() or left()


func retire() -> void:
	super()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	_pending = false
	_reply = Vector3.INF
	anchors.clear()
	jet.clear()
	trap.clear()
	held = -1.0
	coat = 0.0
