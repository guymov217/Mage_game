extends "res://scripts/duel/pairs/pair_forms.gd"
## One real source and one summon slot. Both orders use the same body
## and heat ledger. What the raised bones do on contact belongs to each.
const Walker := preload("res://scripts/duel/pairs/ember_walker.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Bones := preload("res://scripts/duel/pairs/ember_bones_art.gd")
var walker: Walker
var jet := {}
var ribs := []
var wave := {}
var reply := {}
var spent_bone := false
var fire_out := false
var _next_probe := 0.0
var _beam_met := false


func start() -> void:
	lasting = true
	court.solid.contacted.connect(_contact)
	super()


func _slot() -> bool:
	if duel == null:
		return home.room.d.projectiles.summon_space()
	var cap := Tuning.i("duel.max_summons")
	for child: Node in court.get_children():
		if child.get_meta(&"raised_by", -1) == source.get_instance_id() and not child.is_queued_for_deletion():
			cap -= 1
	return cap > 0


func awaken(at: Vector3, radius := -1.0, beside := false) -> bool:
	if spent_bone or not at.is_finite() or retired or not is_instance_valid(source) or not source.alive:
		return false
	var heavy := spec.subject == "necromancy"
	var found := Hands.nearest(self, at, radius if radius > 0.0 else float(cfg.bone_m))
	if found.is_empty():
		if not told.has("bare"):
			note("bare", at)
		return false
	if not _slot():
		note("full")
		return false
	var aim: Vector3 = feet_point() if beside else ground(found.at + UP * 0.14, 5.0)
	if not aim.is_finite():
		return false
	var d := flat_aim()
	var side := d.cross(UP)
	var size := Vector3(0.79, 1.62, 0.62) if heavy else Vector3(0.61, 1.26, 0.53)
	for offset: Vector3 in [Vector3.ZERO, side * 1.08, -side * 1.08, -d * 1.26, d * 1.26]:
		var foot := ground(aim + offset + UP * 0.13)
		if not foot.is_finite() or not sees(aim + UP * 0.29, foot + UP * 0.29):
			continue
		var body := Walker.new()
		if not body.plant(self, foot, size, d, true):
			body.free()
			continue
		if not Hands.spend(found):
			body.pair = null
			body.retire()
			return false
		spent_bone = true
		walker = body
		if duel == null:
			home.room.d.projectiles.register_summon(body)
		body.wake(heavy)
		if fire_out:
			body.quench()
		splash(foot, UP, 14, 2.46, 0.063, [Bones.EYE, Hands.BONE, Hands.IVORY], 0.37)
		cue("chunk_rise", foot)
		note("raised", foot)
		return true
	note("no_room")
	return false


func available(f: Fighter) -> bool:
	return f != source and home.can_hit(f) and (f is Creature or not friend(f)) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func ignite(f: Fighter, p: VoxelPart, at: Vector3, scale_ := 1.0) -> void:
	if not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed:
		return
	var heat := float(cfg.cloth_heat) * clampf(spec.power, 0.57, 1.19) * scale_
	if is_instance_valid(Matter.current) and float(Matter.current.read(p).wet) >= Tuning.f("matter.douse_wet"):
		Matter.current.add_part(p, "wet", -minf(0.21, heat))
		cue("steam_hiss", at)
		return
	var cloth := not f is Creature and ClothLayer.ignite(f, p, at, heat)
	var spot := {} if cloth else Fire.add_spot(p, "fire", minf(float(cfg.skin_s), heat * 1.8), at)
	if cloth or not spot.is_empty():
		note("ember", p)
		cue("wildfire_catch", at)


func strike_bone(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, lit: bool, k := -1.0, again := false, shard: Dictionary = {}) -> bool:
	if not available(f) or not is_instance_valid(p) or p.severed or p.missing:
		return false
	var first := not struck.has(f.get_instance_id())
	if not first and not again:
		return false
	var way := flat_aim() if d.is_zero_approx() else d.normalized()
	if warded(f, way, at, spec.subject):
		return false
	var amount := float(cfg.hit_k) if k < 0.0 else k
	var h := blow(f, p, at, way, budget * amount, spec.subject)
	if h == null:
		return false
	if not shard.is_empty():
		court.solid.after_strike(h, p, shard)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * (1.0 if first else 0.47))
	if first:
		var flat := way.slide(UP).normalized()
		var speed := float(cfg.push_mps) / maxf(0.1, Tuning.f("knockback.gain_hit"))
		pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), speed, Bones.mark(), spec.subject)
	if lit:
		ignite(f, p, h.point, 1.0 if first else 0.57)
	return true


func pulse(at: Vector3, r: float, hot: bool, fan := false) -> void:
	wave = {"at":at, "r":r, "born":age, "fan":fan, "hot":hot}
	for item: Array in near(at, r):
		var p: VoxelPart = item[2]
		var d := at.direction_to(p.global_position)
		if fan and d.slide(UP).dot(flat_aim()) < 0.31:
			continue
		strike_bone(item[0], p, p.global_position, d, hot)
	cue("wildfire_catch" if hot else "rock_knock", at)


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not is_instance_valid(walker) or walker.spent or hit.get("collider") != walker or not hit.get("first", false):
		return
	if p.school == "life":
		walker.fall("dust")
	elif p.school in ["water", "ice"]:
		walker.quench()
	elif p.school != "air":
		var force := maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0)))
		if not break_arm(walker, p, hit.at, force):
			walker.hp -= force
			if walker.hp <= 0.0:
				walker.fall("cracked")


func break_arm(_body: Walker, _p: SolidPieces.Piece, _at: Vector3, _force: float) -> bool:
	return false


func encounter(_body: Walker, _f: Fighter, _p: VoxelPart, _at: Vector3) -> void:
	pass


func fallen(_at: Vector3, _reason: String, _lit: bool) -> void:
	pass


func collapse(body: Walker) -> void:
	if walker != body:
		return
	walker = null
	if retired:
		return
	var at := body.global_position
	var why := body.reason
	note(why if not why.is_empty() else "dismissed", at)
	cue("bone_crack", at)
	splash(at + UP * 0.54, UP, 10, 1.6, 0.086, [Hands.BONE, Hands.JOINT, Bones.EYE])
	fallen(at, why, body.lit)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "life":
		return
	if is_instance_valid(walker) and walker.gap(at) <= r:
		walker.fall("dust")
	ribs = ribs.filter(func(q): return not near_flat(q.at, at, r))
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap.clear()
	if coat > 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r):
		coat = 0.0


func water(at: Vector3, r: float) -> void:
	if is_instance_valid(walker) and walker.gap(at) <= r:
		walker.quench()
	for q: Dictionary in ribs:
		if near_flat(q.at, at, r):
			q.hot = false
	if (not trap.is_empty() and near_flat(trap.at, at, r)) or (coat > 0.0 and is_instance_valid(source) and near_flat(source.torso.global_position, at, r)):
		fire_out = true


func wall() -> void:
	for a: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half)):
		ribs.append({"at":a, "hot":true, "end":age + float(cfg.wall_s)})
	cue("chunk_rise", ev.lock_point)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite():
		set_trap(a, float(cfg.rune_m))
		cue("rune_carve", a)


func imbue() -> void:
	set_coat(_shed)
	cue("brand_clang", source.torso.global_position)


func _shed(h: HitEvent, _part: VoxelPart) -> void:
	coat = 0.0
	reply = coat_hit(h, source.torso.global_position)
	note("shed")


func _cloak() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		coat = 0.0
		reply = coat_grab(source.grabbed_by, source.torso.global_position)
		note("shed")
	if reply.is_empty():
		return
	var a: Vector3 = reply.at
	for item: Array in near(a, float(cfg.coat_m)):
		var f: Fighter = item[0]
		if coat_from(f, reply):
			var p: VoxelPart = item[2]
			strike_bone(f, p, p.global_position, a.direction_to(p.global_position), not fire_out)
			break
	if spec.subject == "fire":
		awaken(a)
	reply.clear()


func _gate() -> void:
	for q: Dictionary in ribs:
		var a: Vector3 = q.at + UP * 0.64
		for item: Array in near(a, float(cfg.wall_m)):
			var p: VoxelPart = item[2]
			if strike_bone(item[0], p, p.global_position, a.direction_to(p.global_position), q.hot):
				if spec.subject == "fire" and q.hot:
					awaken(q.at)


func _ray() -> void:
	if _beam_met or jet.is_empty():
		return
	# A swept Pyre beam can light a real bone against cover without
	# first striking a fighter. Search on a fixed cadence, once per cast.
	if spec.subject == "fire" and not spent_bone and age >= _next_probe:
		_next_probe = age + float(cfg.probe_s)
		awaken(jet.to)
	if jet.hit.get("fighter") == null:
		return
	if strike_bone(jet.hit.fighter, jet.hit.part, jet.to, jet.dir, not fire_out):
		_beam_met = true
		if spec.subject == "necromancy":
			awaken(jet.to)


func step_bones(dt: float) -> void:
	if not wave.is_empty() and age - float(wave.born) > 0.43:
		wave.clear()
	if held >= 0.0:
		jet = stream(dt)
		_ray()
	if coat > 0.0 or not reply.is_empty():
		_cloak()
	if not ribs.is_empty() and age >= _next_probe:
		_next_probe = age + float(cfg.probe_s)
		ribs = ribs.filter(func(q): return age < q.end)
		if age >= float(cfg.arm_s):
			_gate()
	if is_instance_valid(walker):
		walker.step(dt)


func busy() -> bool:
	return is_instance_valid(walker) or not ribs.is_empty() or not wave.is_empty() or not reply.is_empty()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if is_instance_valid(walker) and walker.gap(at) < 1.5:
		return walker.global_position
	for q: Dictionary in ribs:
		if near_flat(q.at, at, float(cfg.wall_m)):
			return q.at
	return Vector3.INF


func _dismiss() -> void:
	if is_instance_valid(walker):
		walker.pair = null
		walker.retire()
		walker = null


func retire() -> void:
	super()
	_dismiss()
	ribs.clear()
	wave.clear()
	reply.clear()
	trap.clear()
	jet.clear()
	coat = 0.0
	held = -1.0


func _exit_tree() -> void:
	_dismiss()
	super()


func paint(out: Array) -> void:
	Bones.paint(self, out)
