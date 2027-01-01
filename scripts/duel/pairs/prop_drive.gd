extends "res://scripts/duel/pairs/pair_forms.gd"
## One real object per release. The first curve is its recall to the
## hand. The charge itself is one ordinary straight swept body.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
class Post extends Node:
	var cast: Node
	func retire() -> void:
		if has_meta(&"raised_by"):
			remove_meta(&"raised_by")
		queue_free()
		if is_instance_valid(cast) and not cast.is_queued_for_deletion():
			cast.retire()


var post: Post
var prop := {}
var wake := {}
var gate: Breakable
var base := Vector3.INF
var cross := Vector3.INF
var thread := {}
var _next := 0.0
var _turns := 0
var _answer := {}
var _touched := {}


func start() -> void:
	if ev!=null and ev.has_meta(&"ord_prop_pick") and get_meta(&"rolled_receipt","")=="animation+chaos":
		prop = ev.get_meta(&"ord_prop_pick")
	elif has_method(&"wake_stock"):
		prop = call(&"wake_stock")
	else:
		prop = Stock.nearest(court, source.torso.global_position, spec.payload == "earth", spec.payload == "beasts", float(cfg.nova_m) if spec.payload=="beasts" and spec.form=="nova" else 0.0)
	if get_meta(&"rolled_receipt","")=="chaos+fire":
		if prop.get("kind","") not in ["wood","paper","straw"]:
			prop = {}
		elif prop.get("body") is Breakable and is_instance_valid(Matter.current) and float(Matter.current.prop_state(prop.body).wet)>=Tuning.f("matter.douse_wet"):
			prop = {}
	if not (call(&"take_pool",prop) if prop.has("ord_red_pool") and has_method(&"take_pool") else Stock.take(prop)):
		prop = {}
		note("no_prop")
		cue("rock_knock", ev.tip)
		return
	note("lifted", prop.at)
	cue("hand_out", prop.at)
	super()


func busy() -> bool:
	return not wake.is_empty() or is_instance_valid(gate) or base.is_finite() or not _answer.is_empty() or _busy_payload()


func _busy_payload() -> bool: return false
func _advance(_dt: float) -> void: pass
func _payload(_f: Fighter, _p: VoxelPart, _at: Vector3, _d: Vector3, _k: float) -> void: pass
func _break(_at: Vector3, _way: Vector3) -> void: pass
func _flight() -> Callable: return Callable()
func _flash() -> Dictionary: return {}
func _drop_payload() -> void: pass


func bolt() -> void:
	_charge(ev.tip, ev.aim_dir, 1.0)


func _charge(from: Vector3, dir: Vector3, k: float) -> void:
	wake = {"from": from, "dir": dir.normalized(), "k": k, "go": age + float(cfg.wind_s)}
	note("aim", dir.normalized())


func _fire() -> void:
	var from: Vector3 = wake.from
	var k := float(wake.k) * float(prop.k)
	var native := budget * float(cfg.launch_k) * k
	var p := throw_body("animation", native, _arrive.bind(k, native), _flight(), from, wake.dir, by_size("speed_mps"))
	wake.clear()
	if p == null:
		return
	p.kind = "blunt"
	p.can_sever = false
	p.hits = p.bounces + 1
	note("charges", int(told.get("charges", 0)) + 1)
	cue("stone_whistle", from)


func _arrive(p: SolidPieces.Piece, hit: Dictionary, k: float, native: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false) or retired:
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		# hits was spent before launch, so the sweep cannot deal a
		# second automatic blow. Only its remaining momentum arrives.
		var fraction := clampf(p.mass_kg * float(hit.speed) / maxf(native, 0.01), 0.0, 1.0)
		_body(f, hit.part, hit.at, hit.dir, k * fraction)
	_break(hit.at, hit.normal)


func _body(f: Fighter, limb: VoxelPart, at: Vector3, dir: Vector3, k: float) -> void:
	if not home.can_hit(f) or not is_instance_valid(limb) or limb.severed or limb.missing or f == source or DuelDodge.passing(f):
		return
	if (not f is Creature and friend(f)) or warded(f, dir, at, "animation"):
		return
	var h := blow(f, limb, at, dir, budget * (float(cfg.body_k) + float(cfg.launch_k)) * k, spec.payload)
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	eats(h, float(cfg.chip_m) * sqrt(k))
	var way := dir.slide(UP).normalized()
	if not _touched.has(f.get_instance_id()):
		_touched[f.get_instance_id()] = true
		pay_off(f, flat_aim() if way.is_zero_approx() else way, float(cfg.recoil_mps) * sqrt(k), _flash(), spec.payload)
	_payload(f, limb, at, dir, k)


func burst() -> void:
	_scatter(true)


func nova() -> void:
	_scatter(false)


func _scatter(cone: bool) -> void:
	var at := source.torso.global_position
	cross = at
	for target: Array in near(at, float(cfg.burst_m if cone else cfg.nova_m)):
		var p: VoxelPart = target[2]
		var d := at.direction_to(p.global_position)
		if cone and flat_aim().dot(d.slide(UP).normalized()) < cos(deg_to_rad(float(cfg.burst_deg))):
			continue
		_body(target[0], p, p.global_position - d * p.half_ext.z, d, float(prop.k))
	_break(at, flat_aim() if cone else UP)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, minf(2.16, spec.radius_m))
		cue("rune_carve", spot)


func wall() -> void:
	var spot := spot_ahead()
	if not spot.is_finite():
		return
	var size := Vector3(2.0 * float(cfg.wall_half_m), float(cfg.wall_height_m), float(cfg.wall_depth_m))
	var shape := BoxShape3D.new()
	shape.size = size
	var axis := flat_aim()
	var yaw := atan2(axis.x, axis.z)
	var height := UP * (0.5 * size.y)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = MASK | VoxelPart.LAYER_BODY
	# A large body can overhang the floor below the reticle. Fit the
	# near edge on the caster's side. Never jump a solid or a ledge.
	# A thing standing on the line pushes it aside along its own length, still across the way he aimed.
	var chosen := Vector3.INF
	var across := axis.cross(UP)
	for shift: float in [0.0] + Tuning.arr("combo.wall_aside_m"):
		if absf(shift) > float(cfg.wall_half_m):
			continue
		var line := spot if shift == 0.0 else ground(spot + across * shift + UP * 0.12)
		if not line.is_finite() or absf(line.y - spot.y) > 0.18 or not sees(spot + UP * size.y, line + UP * size.y):
			continue
		for step in 9:
			var delta := float(cfg.wall_touch_m) * step / 8.0
			var foot := line if step == 0 else ground(line - axis * delta + UP * 0.12)
			if not foot.is_finite() or absf(foot.y - spot.y) > 0.18:
				break
			query.transform = Transform3D(Basis(UP, yaw), foot + height + UP * 0.045)
			var overlap := get_world_3d().direct_space_state.intersect_shape(query, 32)
			if overlap.is_empty():
				chosen = foot
				break
			if overlap.any(func(hit: Dictionary): return not hit.collider is VoxelPart):
				break
		if chosen.is_finite():
			break
	if not chosen.is_finite():
		note("occupied")
		return
	spot = chosen
	var kind := "stone" if spec.payload == "earth" else "wood"
	gate = Breakable.make(court, "ac_low_wall", kind, spot, yaw, shape, height, [], {}, false, 0.37)
	gate.has_chunk_model = false
	gate.set_meta(&"awake_wall", true)
	lasting = true
	note("barricade", spot)
	cue("chunk_rise", spot)


func _wall_contacts() -> void:
	if gate.broken:
		gate = null
		return
	var late := gate.global_position
	var side := flat_aim().cross(UP)
	for f: Fighter in others():
		if _touched.has(f.get_instance_id()):
			continue
		var foot := late + side * clampf((f.torso.global_position - late).dot(side), -float(cfg.wall_half_m), float(cfg.wall_half_m))
		if flat_gap(f, foot) > float(cfg.wall_touch_m):
			continue
		var reach := Vector3(foot.x, late.y + float(cfg.wall_height_m), foot.z)
		var p := brushes(f, reach, float(cfg.wall_touch_m))
		if p == null:
			continue
		var q := PhysicsRayQueryParameters3D.create(reach, p.global_position, MASK, [gate.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		var d := reach.direction_to(p.global_position)
		_body(f, p, p.global_position - d * p.half_ext.z, d, float(prop.k))


func raise() -> void:
	base = spot_ahead()
	if base.is_finite():
		lasting = true
		post = Post.new()
		post.cast = self
		post.set_meta(&"raised_by", source.get_instance_id())
		court.add_child(post)
		if duel == null:
			home.room.d.projectiles.register_summon(post)
		else:
			var mine := []
			for child: Node in court.get_children():
				if not child.is_queued_for_deletion() and child.get_meta(&"raised_by", -1) == source.get_instance_id():
					mine.append(child)
			while mine.size() > Tuning.i("duel.max_summons"):
				mine.pop_front().retire()
		cue("chunk_rise", base)
		note("post", base)


func _repeat() -> void:
	if age < _next or not wake.is_empty() or thrown.any(func(p): return p.in_flight()):
		return
	_next = age + 0.09
	var at := base + UP * 0.82
	var closest := float(cfg.raise_m)
	var to := Vector3.INF
	var prey: Fighter
	for item: Array in near(at, closest):
		if preload("res://scripts/duel/pairs/scent_hunt.gd").prefer(item[0], source, prey, float(item[1]), closest):
			prey = item[0]
			closest = float(item[1])
			to = item[2].global_position
	if to.is_finite():
		_turns += 1
		_charge(at, at.direction_to(to), 1.0 / float(cfg.raise_max))
		_next = age + float(Tuning.value("combo.animation").charge_interval)
		if _turns >= int(cfg.raise_max):
			base = Vector3.INF


func imbue() -> void:
	set_coat(_answer_blow)


func _answer_blow(h: HitEvent, p: VoxelPart) -> void:
	if not _answer.is_empty() or h.velocity.is_zero_approx():
		return
	# Story blows have no seat. Return along the real incoming ray,
	# never select a creature by proximity or strike during queue drain.
	if h.caster_id < 0 and (duel != null or h.school.is_empty()):
		return
	var at := h.point if h.point.distance_to(p.global_position) < 0.9 else p.global_position
	_answer = {"from": at, "dir": -h.velocity.normalized()}
	coat = 0.0
	note("burst_coat")


func work(dt: float) -> void:
	if prop.is_empty() or retired:
		return
	if not _answer.is_empty():
		_charge(_answer.from + _answer.dir * 0.16, _answer.dir, 1.0)
		_answer.clear()
	if not wake.is_empty() and age >= float(wake.go):
		_fire()
	var ray := stream(dt)
	if not ray.is_empty() and thread.is_empty():
		thread = ray
		_charge(ray.from, ray.dir, 1.0)
	if ray.is_empty():
		thread.clear()
	if age >= spec.duration_s or not is_instance_valid(source) or not source.alive:
		base = Vector3.INF
		_remove_wall()
	if is_instance_valid(gate):
		_wall_contacts()
	if base.is_finite():
		_repeat()
	if not base.is_finite() and wake.is_empty():
		_free_post()
	var stepper := sprung()
	if stepper != null:
		var at: Vector3 = trap.at
		trap.clear()
		var p := leg(stepper)
		if p != null and sees(at + UP * 0.14, p.global_position):
			var dir := (p.global_position - at + flat_aim() * 0.31).normalized()
			_body(stepper, p, p.global_position, dir, float(prop.k))
			_break(at, UP)
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	_advance(dt)


func _owns_prop(p: SolidPieces.Piece) -> bool:
	# While the Catcher closes its fingers the original caster still
	# appears on the Piece. The hold token transfers ownership first.
	return p.caster==source and not p.has_meta(&"catcher_hold")


func _points() -> Array:
	var points := []
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_prop(p):
			points.append(p.pos)
	if is_instance_valid(gate):
		points.append(gate.global_position + UP * 0.4)
	if not trap.is_empty():
		points.append(trap.at)
	if not wake.is_empty():
		points.append(wake.from)
	if base.is_finite():
		points.append(base)
	if coat > 0.0 and is_instance_valid(source):
		points.append(source.torso.global_position)
	return points


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "necromancy" or retired:
		return
	for spot: Vector3 in _points():
		if at.distance_to(spot) <= r + 0.34:
			note("seized", spot)
			cue("hand_close", spot)
			retire()
			return


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if base.is_finite() and near_flat(base, at, float(cfg.raise_m)):
		return base
	if is_instance_valid(gate) and gate.global_position.distance_to(at) < float(cfg.wall_half_m) + float(cfg.wall_touch_m):
		return gate.global_position
	return Vector3.INF


func _free_post() -> void:
	if is_instance_valid(post) and not post.is_queued_for_deletion():
		post.cast = null
		post.retire()
	post = null


func _remove_wall() -> void:
	if is_instance_valid(gate) and gate.is_inside_tree() and not gate.broken:
		gate.away()
	gate = null


func retire() -> void:
	super()
	_free_post()
	_remove_wall()
	base = Vector3.INF
	wake.clear()
	trap.clear()
	coat = 0.0
	_answer.clear()
	held = -1.0
	thread.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _owns_prop(p):
			p.state = SolidPieces.GONE
	_drop_payload()


func _exit_tree() -> void:
	_free_post()
	_remove_wall()
	super()
