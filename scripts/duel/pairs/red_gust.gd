extends "res://scripts/duel/pairs/pair_forms.gd"
## A moving front has a finite back edge. Each new ribbon, bead or gust
## shares the same payment and the same list of bodies already touched.
const Wind := preload("res://scripts/duel/pairs/gale.gd")
var wind: Wind
var posts: Array = []
var pulse_at := 0.0
var scan_at := 0.0
var jet := {}
var answer := {}


func start() -> void:
	wind = Wind.new(self, float(cfg.wind_mps))
	super()


func wave(at: Vector3, way: Vector3, half: float, reach: float) -> void:
	if reach <= 0.01 or not at.is_finite():
		return
	var g := wind.blow(at, way if not way.is_zero_approx() else flat_aim(), half, reach, float(cfg.front_s))
	g.aimed = true
	# Clip the picture in short sectors. Contacts use their own precise
	# sight lines every step, so breaking cover still opens the lane.
	var ends := PackedFloat32Array()
	var span := 18 if g.ring else 9
	for i in span:
		var turn := TAU * i / span if g.ring else lerpf(-float(g.half), float(g.half), i / float(span - 1))
		var tip := at + (g.dir as Vector3).rotated(UP, turn) * reach
		var ray := PhysicsRayQueryParameters3D.create(at, tip, MASK)
		var stop := get_world_3d().direct_space_state.intersect_ray(ray)
		ends.append(reach if stop.is_empty() else at.distance_to(stop.position))
	g.ends = ends


static func front_limit(g: Dictionary, angle: float) -> float:
	var ends: PackedFloat32Array = g.ends
	if g.ring:
		return ends[roundi(angle * ends.size() / TAU) % ends.size()]
	var u := inverse_lerp(-float(g.half), float(g.half), angle)
	return ends[roundi(clampf(u, 0.0, 1.0) * (ends.size() - 1))]


func upright(wide: bool) -> void:
	lasting = true
	var feet := row(int(cfg.wall_n), float(cfg.wall_half_m)) if wide else [spot_ahead()]
	for foot: Vector3 in feet:
		if foot.is_finite() and sees(ev.tip, foot + UP * 0.86):
			posts.append(foot)
	scan_at = float(cfg.arm_s)


func plate() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.21):
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func wear() -> void:
	lasting = true
	set_coat(_torn)


func _torn(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	answer = coat_hit(h, p.global_position)
	coat = 0.0
	note("shed")


func eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or not f.alive or f == source or not is_instance_valid(f.torso):
		return false
	var id := f.get_instance_id()
	if struck.has(id) or blocked.has(id) or DuelDodge.passing(f):
		return false
	# A summoned image has no wizard seat and casts no physical shadow.
	if not f is Creature:
		if duel != null and (f.slot < 0 or f.slot >= court.wizards.size() or court.wizards[f.slot].f != f):
			return false
		if friend(f):
			return false
	return home.can_hit(f)


func contact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, origin: Vector3, point := false) -> bool:
	if not eligible(f) or not is_instance_valid(p) or p.severed or p.missing or not sees(origin, at):
		return false
	var dir := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, dir, at, spec.subject):
		return false
	var blood := spec.subject == "blood"
	var share_k := 1.0
	if blood and not point:
		# The dart alone keeps the subject's blood multiplier. Spray has
		# ordinary air contact, no wet stacks and no second wound.
		share_k = Tuning.f("combo.payload_share") / Tuning.f("blood.power")
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k) * share_k, "blood" if point else "air", "cut" if point else "blunt")
	if h == null:
		return false
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	if point:
		h.wet = float(Grammar.element("blood").wet)
		h.set_meta(&"depth_k", float(cfg["depth_k"]))
		note("pierced", p)
	var k := clampf(sqrt(spec.power / (Tuning.f("blood.power") if blood and not point else 1.0)), 0.65, 1.0)
	eats(h, float(cfg.bite_m) * k * (0.87 if blood and not point else 1.0))
	var flat := dir.slide(UP).normalized()
	var speed := float(cfg.recoil_mps) * k / maxf(0.1, Tuning.f("knockback.gain_hit"))
	if blood and not point:
		speed *= sqrt(Tuning.f("combo.payload_share"))
	on_skin(f, p, h.point, dir, origin)
	var floor_ := ground(h.point)
	if floor_.is_finite() and sees(h.point, floor_ + UP * 0.06):
		home.scar.mark(floor_, 0.34 if blood else 0.23, "soil")
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), speed, flash_look(), h.school)
	return true


func flash_look() -> Dictionary: return {}
func on_skin(_f: Fighter, _p: VoxelPart, _at: Vector3, _dir: Vector3, _from: Vector3) -> void: pass
func breathe() -> void: pass
func spring(_foot: Vector3, _f: Fighter) -> void: pass
func across(_foot: Vector3, _f: Fighter, _p: VoxelPart, _at: Vector3) -> void: pass
func extra() -> void: pass
func lingers() -> bool: return false


func _streamers() -> void:
	var bodies := others()
	for g: Dictionary in wind.gusts:
		for f: Fighter in bodies:
			if not eligible(f):
				continue
			for at: Vector3 in meets_at(f, g.from, g.dir, float(g.far)):
				var cell := wind.at(g, at)
				if float(cell[0]) <= 0.0:
					continue
				var p := brushes(f, at, 0.46) if f is Creature else f.torso
				if contact(f, p, at, cell[1], g.from):
					break


func _standing() -> void:
	for floor_: Vector3 in posts:
		var here := floor_ + UP * 0.91
		for q: Array in near(here, float(cfg.gate_m) if spec.form == "wall" else float(cfg.raise_m)):
			var f: Fighter = q[0]
			if eligible(f):
				across(floor_, f, q[2], skin_at(f, here))
	if trap.is_empty():
		return
	var caught := sprung(true)
	if caught == null or not eligible(caught):
		return
	var foot: Vector3 = trap.at
	trap.clear()
	spring(foot, caught)


func _return_to_sender() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		answer = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("shed")
	if answer.is_empty():
		return
	var reply := answer
	answer = {}
	for q: Array in near(reply.at, float(cfg.coat_m)):
		var f: Fighter = q[0]
		if coat_from(f, reply) and eligible(f):
			var at := skin_at(f, reply.at)
			if contact(f, q[2], at, at - (reply.at as Vector3), reply.at):
				if get_meta(&"rolled_receipt", "") == "air+chaos":
					note("returned", f.get_instance_id())
				else:
					note("returned", f)
			break


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if ev.open_cut > 0.0:
		ev.sync_cut(casting_arm())
	_return_to_sender()
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and age >= pulse_at:
			pulse_at = age + float(cfg.beat_s)
			breathe()
	if age > minf(spec.duration_s, float(cfg.stand_s)):
		posts.clear()
	if (not posts.is_empty() or not trap.is_empty()) and age >= scan_at:
		scan_at = age + float(cfg.scan_s)
		_standing()
	if not wind.gusts.is_empty():
		wind.step(dt)
		_streamers()
	extra()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.gate_m) if spec.form == "wall" else float(cfg.raise_m)):
			return foot
	return Vector3.INF


func busy() -> bool:
	return not posts.is_empty() or not wind.gusts.is_empty() or not answer.is_empty() or lingers()


func retire() -> void:
	super()
	posts.clear()
	jet.clear()
	wind.gusts.clear()
	trap.clear()
	answer.clear()
	coat = 0.0
	held = -1.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
