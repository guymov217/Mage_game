extends "res://scripts/duel/pairs/pair_forms.gd"
## Necromancy then Earth. One drawing spends at most one blow on each
## body. A guardian that already hit you can still shelter its maker.
const Art := preload("res://scripts/duel/pairs/ossuary_art.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Guard := preload("res://scripts/duel/pairs/ossuary_guard.gd")
var guard: Guard
var cover: Array[Guard] = []
var claws: Array[Grip] = []
var wave := {}
var fan := []
var jet := {}
var plates := []
var fallen := []
var laid := []


func start() -> void:
	court.hits.landed.connect(_landed)
	court.solid.contacted.connect(_contact)
	super()


func release_look() -> Dictionary:
	return {"chunks": Art.STONE, "sparks": [Hands.IVORY, Art.EYE], "light": Art.EYE, "shape": "block", "n": 14}


func busy() -> bool:
	return not cover.is_empty() or not wave.is_empty() or not fallen.is_empty() or not claws.is_empty()


func bolt() -> void:
	var p := throw_body("necromancy", budget, _land, Art.spear, ev.tip, ev.aim_dir, by_size("speed_mps"))
	if p != null:
		p.kind = "blunt"
		p.can_sever = false
		p.hits = p.bounces + 1
	cue("stone_whistle", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
	elif hit.get("fighter") != null:
		slam(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		splash(hit.at, hit.normal, 12, 2.5, 0.088, Art.STONE)
		cue("rock_knock", hit.at)


func beam() -> void:
	super()
	cue("rock_roll", ev.tip)


func burst() -> void:
	var at := source.torso.global_position
	var half := deg_to_rad(float(cfg.fan_deg))
	var r := float(cfg.burst_m)
	wave = {"at": at, "r": r, "head": 0.0}
	for i in range(-3, 4):
		var dir := flat_aim().rotated(UP, half * i / 3.0)
		var q := PhysicsRayQueryParameters3D.create(at, at + dir * r, MASK)
		var b: Vector3 = get_world_3d().direct_space_state.intersect_ray(q).get("position", at + dir * r)
		fan.append({"at": at, "dir": dir, "span": at.distance_to(b)})
	cue("rock_knock", ev.tip)


func nova() -> void:
	var at := feet_point()
	wave = {"at": at, "r": spec.radius_m, "head": 0.0}
	for b: Vector3 in ring(19, spec.radius_m, at):
		fan.append({"at": at, "dir": at.direction_to(b), "span": at.distance_to(b)})
	cue("chunk_rise", at)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		home.scar.mark(at, 0.42, "soil")
		cue("rock_roll", at)


func _wave_step(dt: float) -> void:
	var at: Vector3 = wave.at
	var r := float(wave.r)
	var before := float(wave.head)
	var head := before + float(cfg.wave_mps) * dt
	if spec.form == "nova":
		for f: Fighter in others():
			var gap := flat_gap(f, at)
			if gap <= minf(r, head + 0.17) and gap >= before - 0.17:
				_grab(f, at)
	else:
		for q: Array in near(at, r):
			var f: Fighter = q[0]
			var point := skin_at(f, at)
			var dir := at.direction_to(point)
			var gap := point.distance_to(at)
			if gap > head + 0.22 or gap < before - 0.22 or dir.slide(UP).angle_to(flat_aim()) > deg_to_rad(float(cfg.fan_deg)):
				continue
			if sees(at, point):
				slam(f, q[2], point, dir)
	wave.head = head
	if head >= r:
		wave.clear()
		fan.clear()


func _grab(f: Fighter, from: Vector3) -> bool:
	if unavailable(f) or (not f is Creature and f.in_air()):
		return false
	var ankle := brushes(f, from + UP * 0.15, 99.0) if f is Creature else leg(f)
	if not is_instance_valid(ankle):
		return false
	var at := skin_at(f, from + UP * 0.15) if f is Creature else ankle.global_position
	var anchor := ground(at)
	if not anchor.is_finite() or at.y - anchor.y > 1.3 or not sees(from + UP * 0.2, at):
		return false
	var dir := (at - from).slide(UP).normalized()
	if not slam(f, ankle, at, flat_aim() if dir.is_zero_approx() else dir):
		return false
	var seconds := float(cfg.grip_s)
	if f is Creature:
		if float(home.room.yields(f)) <= 0.0 or (f as Creature).reactor().guarded():
			return true
		seconds *= 0.53 * float(home.room.dazes(f))
	var g := hold(f, anchor, seconds, {"limbs": [ankle], "colors": Art.BONE, "width_m": 0.052, "strands": 1, "turns": 1.4})
	if g != null:
		claws.append(g)
		home.scar.mark(anchor, 0.34, "soil")
		note("gripped", ankle)
	return true


func unavailable(f: Fighter) -> bool:
	return not is_instance_valid(f) or not f.alive or not home.can_hit(f) or friend(f) or struck.has(f.get_instance_id()) \
		or blocked.has(f.get_instance_id()) or DuelDodge.passing(f)


func slam(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3) -> bool:
	if unavailable(f) or not is_instance_valid(p) or p.missing or p.severed:
		return false
	var dir := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, dir, at, "necromancy"):
		return false
	var k := guard.k if is_instance_valid(guard) else 1.0
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k) * k, "earth", "blunt")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"ossuary", cast_id)
	eats(h, float(cfg.crush_m) * k * clampf(sqrt(spec.power), 0.6, 1.0))
	var flat := dir.slide(UP).normalized()
	var speed := float(cfg.recoil_mps) * k / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if flat.is_zero_approx() else flat, speed, {"kind": "plaster", "colors": Art.BONE,
		"size": 0.068, "fill": 0.17, "climb_s": 0.15, "burn_s": 0.2, "linger_s": 0.94, "top": 0.73}, "earth")
	splash(h.point, -dir + UP * 0.35, 11, 2.4, 0.071, Art.BONE)
	cue("rock_knock", h.point)
	return true


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if int(h.get_meta(&"ossuary", -1)) != cast_id or res.is_empty() or res.get("clot", false) or f is Creature or not f.alive:
		return
	if spec.form not in ["bolt", "raise"] or Knockback.guarded(f) or p.severed or p.missing or p.fracture > 0 or p.fractured:
		return
	if not (p.part_name.begins_with("shin") or p.part_name.begins_with("forearm") or p.part_name.begins_with("thigh") or p.part_name.begins_with("upperArm")):
		return
	var local := p.to_local(h.point)
	for i in p.voxels_within(local, 0.12):
		if i < p.bone.size() and p.bone[i] != 0:
			f._fracture(p, local, h.momentum(), res, 1, p.global_basis.inverse() * h.velocity.normalized())
			if p.fracture > 0:
				cue("bone_crack", h.point)
				note("cracked", p)
			return


func wall() -> void:
	var at := spot_ahead()
	if not at.is_finite():
		return
	var n := int(cfg.wall_n)
	var width := spec.radius_m * 2.0 / n
	var side := flat_aim().cross(UP)
	for i in n:
		var x := i - (n - 1) * 0.5
		var foot := ground(at + side * (x * width))
		var high := 2.57 if i == (n >> 1) else (1.9 if i % 2 == 0 else 1.09)
		var bay := Guard.new()
		bay.number = i
		if bay.plant(self, foot, Vector3(width * 0.96, high, float(cfg.wall_depth_m)), flat_aim(), false):
			cover.append(bay)
			home.scar.mark(foot, 0.42, "soil")
		else:
			bay.free()
	if not cover.is_empty():
		lasting = true
		cue("chunk_rise", at)
		note("bays", cover.size())


func _budget_summons() -> void:
	if duel == null:
		home.room.d.projectiles.register_summon(guard)
		return
	var mine := []
	for child: Node in court.get_children():
		if child.get_meta(&"raised_by", -1) == source.get_instance_id() and not child.is_queued_for_deletion():
			mine.append(child)
	var cap := Tuning.i("duel.max_summons")
	while mine.size() > cap:
		mine.pop_front().retire()


func raise() -> void:
	var aim := spot_ahead()
	if not aim.is_finite() or Tuning.i("duel.max_summons") <= 0:
		return
	var dir := flat_aim()
	var side := dir.cross(UP)
	# A cast at a body rises from the free floor beside it.
	for off: Vector3 in [Vector3.ZERO, -dir * 1.16, side * 1.35, -side * 1.35, -dir * 1.88]:
		var at := ground(aim + off)
		if not at.is_finite() or not sees(aim + UP * 0.24, at + UP * 0.24):
			continue
		var found := Hands.nearest(self, at, float(cfg.bone_m))
		var k := 1.0 if not found.is_empty() else float(cfg.bare_k)
		var made := Guard.new()
		made.k = k
		if not made.plant(self, at, Vector3(1.06, 2.45, 1.06) * k, dir, true):
			made.free()
			continue
		if Hands.spend(found):
			made.origin = found.at
			note("gathered", found.at)
		else:
			note("bare")
		guard = made
		cover.append(made)
		lasting = true
		_budget_summons()
		home.scar.mark(at, 0.72 * k, "soil")
		splash(at, UP, 20, 3.1, 0.09, Art.STONE)
		cue("chunk_rise", at)
		return
	note("no_room")


func _contact(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if p.ward_hit or not hit.get("first", false) or p.school in ["air", "life"]:
		return
	var block := hit.get("collider") as Guard
	if not is_instance_valid(block) or block not in cover:
		return
	# SolidPieces records J for dynamic bodies. A kinematic slab takes the
	# incoming momentum too, even though it cannot be pushed by the shot.
	block.hp -= maxf(float(hit.J), p.mass_kg * float(hit.get("speed", 0.0)))
	splash(hit.at, hit.normal, 8, 1.9, 0.062, Art.STONE)
	if block.hp <= 0.0:
		block.retire()


func collapse(block: Guard) -> void:
	cover.erase(block)
	var at := block.global_position
	if block == guard:
		guard = null
		for i in 3:
			var dir := flat_aim().rotated(UP, TAU * i / 3.0)
			_drop(at + UP * (0.48 + 0.34 * i), dir)
	splash(at, UP, 16, 2.8, 0.12, Art.STONE)
	cue("stone_burst", at)
	note("crumbled")


func _drop(at: Vector3, dir: Vector3) -> void:
	var m := float(cfg.rock_m)
	var p := court.solid.spawn({"cast": cast_id, "school": "earth", "mat": "stone_chunk", "cls": "stone",
		"mass_kg": float(cfg.rock_kg), "size_m": m, "kind": "blunt", "can_sever": false, "pos": at,
		"vel": dir * 0.89 + UP * 0.28, "cubes": [VoxelShape.cube(Vector3.ZERO, m, Art.STONE[1], 0.0),
			VoxelShape.cube(UP * m * 0.4, m * 0.75, Art.STONE[2], 0.0)]})
	p.state = SolidPieces.LOOSE
	p.hits = p.bounces + 1
	p.set_meta(&"unique_pair", self)
	fallen.append({"piece": p, "at": at, "until": age + float(cfg.rock_s)})


func _rubble() -> void:
	for s: Dictionary in fallen.duplicate():
		var p: SolidPieces.Piece = s.piece
		s.at = p.pos
		if p.state == SolidPieces.GONE or age > float(s.until):
			fallen.erase(s)
			laid.erase(s)
		elif p.state == SolidPieces.REST and not laid.has(s):
			laid.append(s)
			note("loose", s.at)
		elif p.state != SolidPieces.REST:
			laid.erase(s)


## Same atomic hand-off as a spent Cleaver back, for Quarry and Throughshot.
func take_cleaver_back(s: Dictionary) -> bool:
	if not laid.has(s) or s.piece.state != SolidPieces.REST:
		return false
	s.piece.state = SolidPieces.GONE
	laid.erase(s)
	fallen.erase(s)
	note("reclaimed", s.at)
	return true


func imbue() -> void:
	if source.has_meta(&"ossuary_coat"):
		var old: Variant = source.get_meta(&"ossuary_coat")
		if is_instance_valid(old):
			old._shed()
	source.set_meta(&"ossuary_coat", self)
	set_coat(_answer)
	for p: VoxelPart in [source.torso] + RuneTrap.shins_of(source):
		if is_instance_valid(p) and not p.missing and not p.severed:
			var count := (p.get_meta("armor", []) as Array).size()
			source._add_armor(p, "lorica" if p == source.torso else "greaves")
			var armor: Array = p.get_meta("armor", [])
			if armor.size() > count:
				var plate: Dictionary = armor.back()
				plate.mat = "stone" if p == source.torso else "bone"
				plate.ossuary = cast_id
				plates.append({"part": p, "plate": plate})
	note("plated", plates.size())
	cue("brand_clang", source.torso.global_position)


func _answer(h: HitEvent, p: VoxelPart) -> void:
	if plates.any(func(item): return item.part == p):
		splash(h.point, UP, 12, 2.1, 0.066, Art.BONE)
		_shed()


func _shed() -> void:
	coat = 0.0
	for item: Dictionary in plates:
		if not is_instance_valid(item.part):
			continue
		var p: VoxelPart = item.part
		var remain := []
		for ad: Dictionary in p.get_meta("armor", []):
			if int(ad.get("ossuary", -1)) != cast_id:
				remain.append(ad)
				continue
			FineArmor.clear(ad)
			if is_instance_valid(ad.node):
				p.draw_with.erase(ad.node)
				ad.node.queue_free()
		p.set_meta("armor", remain)
	plates.clear()
	if is_instance_valid(source):
		if source.has_meta(&"ossuary_coat") and source.get_meta(&"ossuary_coat") == self:
			source.remove_meta(&"ossuary_coat")
		source.armor_changed()
		source._armor_dirty = true
	note("shed")


func work(dt: float) -> void:
	jet = stream(dt)
	if not jet.is_empty() and jet.hit.get("fighter") != null:
		slam(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	if not wave.is_empty():
		_wave_step(dt)
	if not trap.is_empty() and age >= float(trap.arm):
		for f: Fighter in others():
			if flat_gap(f, trap.at) <= float(trap.r) and _grab(f, trap.at):
				note("sprung", f)
				trap.clear()
				break
	for g: Grip in claws.duplicate():
		if not is_instance_valid(g) or g.done:
			claws.erase(g)
		elif is_instance_valid(g.f) and g.f is Creature and not (g.f as Creature).reactor().guarded():
			var rx := (g.f as Creature).reactor()
			rx.reel_t = maxf(rx.reel_t, dt * 2.0)
	if not plates.is_empty():
		if coat <= 0.0:
			_shed()
		elif source.slow_timer <= dt * 3.0:
			source.slow(dt * 3.0, float(cfg.plate_slow_k))
	for block: Guard in cover.duplicate():
		if not is_instance_valid(block):
			cover.erase(block)
		elif retired or age > (float(cfg.life_s) if block.walks else spec.duration_s) or not is_instance_valid(source) or not source.alive:
			block.retire()
		else:
			block.step(dt)
	_rubble()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, trap.r):
		return trap.at
	for block: Guard in cover:
		if block.gap(at) < (float(cfg.reach_m) if block.walks else float(cfg.touch_m)):
			return block.global_position
	return Vector3.INF


func gust(at: Vector3, r: float) -> void:
	if is_instance_valid(guard) and guard.gap(at) <= r:
		guard.stumble()


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "life":
		return
	for block: Guard in cover.duplicate():
		if block.gap(at) <= r:
			block.retire()
			note("dust")
	for g: Grip in claws:
		if is_instance_valid(g) and g.anchor.distance_to(at) < r + 0.48:
			g.release("life")
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap.clear()
		note("dust")
	if coat > 0.0 and is_instance_valid(source) and source.torso.global_position.distance_to(at) <= r + 0.4:
		_shed()


func retire() -> void:
	super()
	for block: Guard in cover.duplicate():
		block.retire()
	for g: Grip in claws:
		if is_instance_valid(g):
			g.release("retired")
	if not plates.is_empty():
		_shed()


func _exit_tree() -> void:
	for block: Guard in cover:
		if is_instance_valid(block) and not block.is_queued_for_deletion():
			block.queue_free()
	if not plates.is_empty():
		_shed()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
