extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared ledger, pressure contact and cleanup. A summoned body exists
## only after the ground, material, and available summon slot agree.
const Walker := preload("res://scripts/duel/pairs/rib_walker.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Pivot := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
const Gale := preload("res://scripts/duel/pairs/gale.gd")
var walker: Walker
var posts := []
var jet := {}
var next_breath := 0.0
var pulses := []
var summoned := false


func start() -> void:
	# Count a waiting coat at release, before the first gust can wake a walker.
	if spec.form == "imbue":
		lasting = true
	court.solid.contacted.connect(_contact)
	super()


func busy() -> bool:
	return is_instance_valid(walker) or not posts.is_empty() or not pulses.is_empty()


func _space() -> bool:
	if not is_instance_valid(source):
		return false
	if duel == null:
		return home.room.d.projectiles.summon_space()
	var cap := Tuning.i("duel.max_summons")
	for node: Node in court.get_children():
		if node.get_meta(&"raised_by", -1) == source.get_instance_id() and not node.is_queued_for_deletion():
			cap -= 1
	return cap > 0


func assemble(stock: Dictionary, anchor: Vector3, way: Vector3, health_k: float) -> bool:
	if stock.is_empty() or not Hands.position(stock).is_finite():
		note("bare")
		return false
	if not _space() or summoned or is_instance_valid(walker):
		note("full")
		return false
	var side := way.cross(UP).normalized()
	var candidate := Walker.new()
	var spot := Vector3.INF
	for off: Vector3 in [Vector3.ZERO, side * 0.31, -side * 0.31, -way * 0.39, side * 0.72, -side * 0.72]:
		var ground_ := ground(anchor + off)
		if candidate.can_stand(self, ground_) and sees(stock.at + UP * 0.09, ground_ + UP * 0.58):
			spot = ground_
			break
	if not spot.is_finite() or not Hands.spend(stock):
		candidate.free()
		note("no_room")
		return false
	walker = candidate
	summoned = true
	lasting = true
	var hp := Tuning.f("necromancy.skeleton_J") * health_k
	walker.wake(self, spot, way, stock.at, hp)
	if duel == null:
		home.room.d.projectiles.register_summon(walker)
	home.scar.mark(spot, 0.46, "soil")
	cue("bone_click", spot)
	splash(spot, UP, 14, 2.71, 0.069, [Hands.IVORY, Rib.MINT], 0.42)
	note("gathered", stock.at)
	return true


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not is_instance_valid(walker) or p.ward_hit or hit.get("collider") != walker or not hit.get("first", false):
		return
	if p.school == "life":
		walker.retire()
		note("dust")
		return
	var landed := maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0)))
	walker.hp -= landed
	note("rattled", landed)
	cue("bone_click", hit.at)
	if walker.hp <= 0.0:
		walker.retire()


func dismiss(body: Walker) -> void:
	if walker != body:
		return
	walker = null
	if not retired:
		splash(body.global_position + UP * 0.85, UP, 22, 3.18, 0.09, [Hands.IVORY, Hands.BONE, Rib.MINT])
		cue("bone_crack", body.global_position)
	note("crumbled")


func eligible(f: Fighter) -> bool:
	return (is_instance_valid(f) and home.can_hit(f) and f != source and f.alive and is_instance_valid(f.torso)
		and (f is Creature or not friend(f)) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id()))


func pressure(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k: float, speed: float, repeat := false) -> float:
	if not eligible(f) or not is_instance_valid(part) or part.missing or part.severed:
		return 0.0
	if not repeat and struck.has(f.get_instance_id()):
		return 0.0
	var dir := way.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	if warded(f, dir, at, spec.subject):
		return 0.0
	var braced := Pivot.braced(f, dir, float(cfg.brace_m))
	var low := Pivot.low(f)
	var reduced := low or braced
	var amount := clampf(k, 0.1, 1.0) * (0.38 if reduced else 1.0)
	var h := blow(f, part, at, dir, budget * float(cfg.hit_k) * amount, spec.subject)
	if h == null:
		return 0.0
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	KnockbackModel.set_push(h, 0.09 if reduced else 0.25)
	eats(h, float(cfg.bite_m) * sqrt(amount))
	splash(h.point, UP - dir, 9, 2.64, 0.068, Rib.WIND)
	note("pressure", f)
	if reduced:
		note("braced" if braced else "low", f)
		return 0.0
	var v := speed * clampf(sqrt(spec.power * k), 0.68, 1.0)
	var push := minf(float(home.room.limits().dv_mps), v / maxf(0.1, Tuning.f("knockback.gain_hit")))
	var axis := (dir + UP * (0.25 if spec.form == "rune" else 0.04)).normalized()
	pay_off(f, axis, push, Rib.print_of(), "air")
	var mass := Knockback.body_mass(f)
	if f is Creature and is_instance_valid(source):
		mass = minf(mass, Knockback.body_mass(source)) * maxf(0.2, float(home.room.yields(f)))
	return push * mass


func wall() -> void:
	lasting = true
	posts = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not posts.is_empty():
		cue("bone_click", posts[posts.size() >> 1])


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func hazard(at: Vector3) -> Vector3:
	for p: Vector3 in posts:
		if near_flat(p, at, float(cfg.gate_m)):
			return p
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	return Vector3.INF


func pulse(at: Vector3, way: Vector3, radius: float, ring_: bool, span := 0.39) -> void:
	pulses.append({"a": at, "way": way, "r": radius, "ring": ring_, "born": age, "span": span})
	cue("snow_wind", at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "life":
		return
	if is_instance_valid(walker) and walker.gap(at) <= r:
		walker.retire()
		note("dust")
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap.clear()
		note("dust")
	for foot: Vector3 in posts.duplicate():
		if foot.distance_to(at) <= r or (foot + UP).distance_to(at) <= r:
			posts.erase(foot)
			note("dust")
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note("shed")


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if age >= spec.duration_s:
		posts.clear()
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	pulses = pulses.filter(func(e): return age < float(e.born) + float(e.span))
	if is_instance_valid(walker) and walker.step(dt):
		act(dt)


func act(_dt: float) -> void: pass


func retire() -> void:
	if retired:
		return
	super()
	if is_instance_valid(walker):
		walker.retire()
	posts.clear()
	pulses.clear()
	jet.clear()
	held = -1.0
	coat = 0.0
	trap.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	if is_instance_valid(walker) and not walker.is_queued_for_deletion():
		walker.pair = null
		walker.retire()
	super()
