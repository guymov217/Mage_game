extends "res://scripts/duel/pairs/pair_forms.gd"
## Earth -> Metal. A die with an iron cheek. It cannot attract a target.
## Each body takes one punch. A held Beam pulses on the same budget.
const Art := preload("res://scripts/duel/pairs/dent_art.gd")
var folds: Array = []                  # real armour cells, tracked after HitQueue
var anvils: Array = []                 # one-shot pistons, each opens its own gap
var front := {}
var ray := {}
var marks: Array = []
var _beat_at := 0.0
var _answer := false


func release_look() -> Dictionary:
	return {"chunks": Art.CLAY, "sparks": [Art.HOT, Art.TIN], "light": Art.HOT, "n": 13}


func start() -> void:
	court.hits.landed.connect(_landed)
	super()


func bolt() -> void:
	var p := throw_body("earth", budget, _arrive, Art.flight, ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		cue("rock_roll", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null:
		var k := clampf(p.mass_kg * float(hit.speed) / maxf(0.01, budget), 0.25, 1.0)
		_punch(f, hit.part, hit.at, hit.dir, float(cfg.hit_k) * k)
	else:
		_crack_stone(hit.at, -hit.dir)
		note("cover", hit.at)


func burst() -> void:
	_front(feet_point() + UP * 0.37, float(cfg.burst_m), deg_to_rad(float(cfg.fan_deg)))


func nova() -> void:
	_front(feet_point() + UP * 0.93, float(cfg.nova_m), PI)


func _front(start_at: Vector3, reach: float, half: float) -> void:
	front = {"centre": start_at, "far": reach, "half": half, "way": flat_aim(), "d": 0.0, "ribs": []}
	# Visible runs of individual dies stop at masonry. Contact uses the
	# swept leading edge between the ribs, so a fast crossing counts.
	var count := 11 if half < PI else 25
	for i in count:
		var way := flat_aim().rotated(UP, lerpf(-half, half, float(i) / (count - 1)))
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start_at, start_at + way * reach, MASK))
		front.ribs.append({"way": way, "far": start_at.distance_to(hit.position) if not hit.is_empty() else reach})
	cue("stone_burst", start_at)


func _sweep(dt: float) -> void:
	var centre: Vector3 = front.centre
	var before := float(front.d)
	var band := float(cfg.wave_m)
	front.d = before + float(cfg.wave_mps) * dt
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var p := brushes(f, centre, float(front.far) + band) if f is Creature else (leg(f) if spec.form == "burst" else f.torso)
		if not is_instance_valid(p):
			continue
		var at := p.global_position
		var off := (at - centre).slide(UP)
		var span := band + minf(0.62, p.half_ext.length())
		if off.length() > float(front.d) + span or off.length() < before - span:
			continue
		if absf(at.y - centre.y) > p.half_ext.y + (0.65 if f is Creature else band):
			continue
		if off.angle_to(front.way) > float(front.half) or not sees(centre, at):
			continue
		_punch(f, p, at, centre.direction_to(at), float(cfg.hit_k))
	if float(front.d) > float(front.far):
		front.clear()


func beam() -> void:
	super()
	cue("charge_hum_rise", ev.tip)


func wall() -> void:
	lasting = true
	for foot: Vector3 in row(7, float(cfg.wall_m)):
		if sees(foot + UP * 0.1, foot + UP * float(cfg.wall_h)):
			anvils.append({"at": foot, "body": null, "popped": -1.0, "h": float(cfg.wall_h) * (1.0 if anvils.size() % 2 == 0 else 0.73)})
	if not anvils.is_empty():
		cue("chunk_rise", anvils[0].at)


func _face(e: Dictionary) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var box := BoxShape3D.new()
	box.size = Vector3(float(cfg.wall_w), float(e.h), float(cfg.wall_d))
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_transform = Transform3D(Basis.looking_at(flat_aim(), UP), e.at + UP * float(e.h) * 0.5)
	e.body = body


func _clear(e: Dictionary) -> void:
	if is_instance_valid(e.body):
		e.body.collision_layer = 0
		e.body.queue_free()
		e.body = null


func _trip(e: Dictionary) -> void:
	var aim := flat_aim()
	var base: Vector3 = e.at
	for f: Fighter in others():
		if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
			continue
		var from := base + UP * float(e.h) * 0.57
		var p := brushes(f, from, float(cfg.punch_m)) if f is Creature else f.torso
		if p == null:
			continue
		var off := p.global_position - base
		var high := clampf(off.y, 0.09, float(e.h))
		var edge := float(cfg.wall_w) * 0.5
		if absf(off.dot(aim.cross(UP))) > edge + minf(0.62, p.half_ext.length()) or absf(off.dot(aim)) > float(cfg.punch_m):
			continue
		if absf(high - off.y) > p.half_ext.y + 0.13:
			continue
		var way := aim if off.dot(aim) >= 0.0 else -aim
		var lip := base + UP * high + way * (float(cfg.wall_d) * 0.5 + 0.05)
		if absf(off.dot(aim)) > float(cfg.wall_d) * 0.6 and not sees(lip, p.global_position):
			continue
		e.popped = age
		e.dir = way
		_clear(e)
		_punch(f, p, p.global_position, way, float(cfg.hit_k))
		note("piston", e.at)
		return
	if e.body == null:
		_face(e)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		lasting = true
		anvils.append({"at": at, "body": null, "popped": -1.0, "h": 1.93})
		cue("chunk_rise", at)


func _heave(e: Dictionary) -> void:
	var base: Vector3 = e.at
	for who: Array in near(base + UP * 0.64, float(cfg.raise_m)):
		var f: Fighter = who[0]
		var p: VoxelPart = who[2] if f is Creature else leg(f)
		if p == null or f.in_air() or not sees(base + UP * 0.255, p.global_position):
			continue
		var way := (p.global_position - base).slide(UP).normalized()
		_punch(f, p, p.global_position, (way + UP * 0.83).normalized(), float(cfg.hit_k))
	e.popped = age
	e.dir = UP
	home.scar.mark(base, 0.76, "soil")
	note("heave", base)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func imbue() -> void:
	set_coat(_shed)
	cue("brand_clang", ev.tip)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	_answer = true
	note("shed", p)


func _crack_stone(at: Vector3, normal: Vector3) -> void:
	splash(at, normal, 11, 3.2, 0.064, Art.CLAY)
	marks.append({"at": at, "n": normal, "born": age})
	cue("rock_knock", at)


func _punch(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if f == source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	if DuelDodge.passing(f) and spec.form in ["bolt", "beam"]:
		return
	var first := not struck.has(f.get_instance_id())
	var way := flat_aim() if dir.is_zero_approx() else dir.normalized()
	if (not first and spec.form != "beam") or warded(f, way, at, "earth"):
		return
	var h := blow(f, p, at, way, budget * k, "earth")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	var press := float(cfg.pit_m)
	if first and not f is Creature and not _plate(f, p, h.point).is_empty():
		press += float(cfg.bruise_m)
		h.set_meta(&"anvil_id", get_instance_id())
	eats(h, press if first else press * 0.54)
	if first:
		var away := way.slide(UP).normalized()
		var speed := float(cfg.push_mps) * clampf(sqrt(spec.power), 0.8, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
		var push := flat_aim() if away.is_zero_approx() else away
		if spec.form == "raise":
			push = (push + UP * 0.55).normalized()
		pay_off(f, push, speed, Art.stamp(), "earth")
		note("bruise" if h.has_meta(&"anvil_id") else "plain", p)
	_crack_stone(h.point, -way)


## A piece of armour is a set of real per-cell plates in Fighter. Do not
## turn a robe, bone spell, costume or a wizard hat into a metal joint.
func _plate(f: Fighter, p: VoxelPart, at: Vector3) -> Array:
	if not p.has_meta(&"armor"):
		return []
	for item: Array in f._armor_near(p, p.to_local(at), float(cfg.metal_m) * f.S):
		var ad: Dictionary = item[0]
		if ClashSound.is_metal(ad.mat) and not Fighter._cosmetic(ad.id) and not ad.get("anvil", {}).has(item[1]):
			return item
	return []


## Wait for ordinary plate wear. Bend the closest *surviving* tile,
## moving both its collision sample and the rendered armour shell.
func _landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if h.get_meta(&"anvil_id", -1) != get_instance_id() or retired or result.has("clot") or result.get("blocked", false):
		return
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing:
		return
	var row_ := _plate(f, p, h.point)
	if row_.is_empty():
		note("stripped")
		return
	var ad: Dictionary = row_[0]
	var ci: int = row_[1]
	var from: Vector3 = ad.pts[ci]
	var inward := -from.normalized()
	var depth := minf(from.length() * 0.36, float(cfg.depth_cm) * 0.01 * f.S)
	ad.pts[ci] = from + inward * depth
	if not ad.has("anvil"):
		ad.anvil = {}
	ad.anvil[ci] = get_instance_id()
	var xf := Physique.plate_xf(p, ad.cells[ci], ad.pts[ci], ad.id)
	if is_instance_valid(ad.node):
		ad.node.multimesh.set_instance_transform(ci, xf)
	FineArmor.sync(ad, ci, xf)
	f.armor_changed()
	var bind := not Knockback.guarded(f) and RuneTrap.claim_control(f, float(cfg.bind_s))
	folds.append({"ad": ad, "part": p, "f": f, "ci": ci, "before": from, "at": ad.pts[ci], "born": age, "bind": bind})
	note("dent", p)
	cue("brand_clang", p.to_global(from))
	splash(p.to_global(from), p.global_basis * -inward, 13, 2.5, 0.044, [Art.HOT, Art.TIN], 1.3, 0.8)


func _grind(d: Dictionary, dt: float) -> void:
	var p: VoxelPart = d.part
	var ad: Dictionary = d.ad
	var f: Fighter = d.f
	if not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or not ad.on[d.ci] or not is_instance_valid(ad.node) or ad.node.is_queued_for_deletion():
		folds.erase(d)
		note("loose")
		return
	var dash := DuelDodge.passing(f)
	if dash or age - float(d.born) >= float(cfg.bind_s):
		f._knock_plate(p, ad, d.ci, p.global_basis * (d.before as Vector3).normalized(), 39.0)
		f.armor_changed()
		folds.erase(d)
		note("ripped" if dash else "worked_free", p)
		return
	if d.bind and f.state == "stand" and not Knockback.guarded(f):
		var k := float(cfg.joint_mult)
		if p == f.torso or p.part_name.begins_with("shin") or p.part_name.begins_with("thigh"):
			if f.slow_timer <= dt or f.slow_factor >= k:
				f.slow(dt * 2.0, k)
		elif not p.freeze and p != f.head and is_instance_valid(p.parent_part):
			var relative := p.angular_velocity - p.parent_part.angular_velocity
			p.angular_velocity -= relative.limit_length(7.0) * (1.0 - pow(k, dt * 30.0))


func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"crosswind") and p.pos.distance_to(at) <= r and sees(at, p.pos):
			p.vel = p.vel.rotated(UP, float(cfg.wind_rad) if (at - p.pos).cross(p.vel).y >= 0.0 else -float(cfg.wind_rad))
			p.set_meta(&"crosswind", true)
			note("deflected", p.pos)
	if not front.is_empty() and absf((at - (front.centre as Vector3)).slide(UP).length() - float(front.d)) <= r:
		front.clear()
		note("scattered")


func work(dt: float) -> void:
	marks = marks.filter(func(e): return age - float(e.born) < float(cfg.fling_s))
	for d: Dictionary in folds.duplicate():
		_grind(d, dt)
	if retired:
		return
	if _answer:
		_answer = false
		_front(feet_point() + UP * 0.84, float(cfg.coat_m), PI)
	if not front.is_empty():
		_sweep(dt)
	ray = stream(dt)
	if not ray.is_empty() and age >= _beat_at:
		_beat_at = age + float(cfg.beat_s)
		var hit: Dictionary = ray.hit
		if hit.get("fighter") != null:
			_punch(hit.fighter, hit.part, ray.to, ray.dir, float(cfg.beam_k))
		else:
			_crack_stone(ray.to, -ray.dir)
	if not trap.is_empty():
		var f := sprung(true)
		if f != null:
			var p := leg(f)
			var from: Vector3 = trap.at
			if is_instance_valid(p) and sees(from + UP * 0.13, p.global_position):
				_punch(f, p, p.global_position, (flat_aim() + UP * 0.4).normalized(), float(cfg.hit_k))
				anvils.append({"at": from, "body": null, "popped": age, "dir": UP, "h": 0.66})
			trap.clear()
	for e: Dictionary in anvils.duplicate():
		if float(e.popped) >= 0.0:
			if age - float(e.popped) > float(cfg.fling_s):
				anvils.erase(e)
		elif age >= float(cfg.wall_s):
			_clear(e)
			anvils.erase(e)
		elif age >= float(cfg.arm_s):
			if spec.form == "wall":
				_trip(e)
			else:
				_heave(e)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for e: Dictionary in anvils:
		if float(e.popped) < 0.0 and near_flat(e.at, at, float(cfg.punch_m)):
			return e.at
	return Vector3.INF


func retire() -> void:
	super()
	for e: Dictionary in anvils:
		_clear(e)
	anvils.clear()
	front.clear()
	coat = 0.0
	_answer = false
	held = -1.0
	ray.clear()


func busy() -> bool:
	return not folds.is_empty() or not front.is_empty() or not marks.is_empty() or not anvils.is_empty() or _answer


func paint(out: Array) -> void:
	Art.paint(self, out)
