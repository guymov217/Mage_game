extends "res://scripts/duel/pairs/pair_forms.gd"
const Art := preload("res://scripts/duel/pairs/raft_art.gd")
var poles := []
var slabs := []
var _pending := false
var _counter := {}
var _next := 0.0
var _ridden := {}


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.GOLD, Art.INK], "sparks":[Art.WHITE, Art.GOLD], "light":Art.INK, "n":14}


func bolt() -> void:
	var rock := throw_body("earth", budget, _land, Art.flight, ev.tip, ev.aim_dir, by_size("speed_mps"))
	if rock != null:
		rock.can_sever = false
		rock.hits = rock.bounces + 1
	cue("rock_roll", ev.tip)


func burst() -> void:
	_pending = true
	cue("chunk_rise", ev.tip)


func nova() -> void:
	_pending = true
	cue("charge_hum_rise", feet_point())


func wall() -> void:
	poles = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not poles.is_empty():
		lasting = true
		_next = float(cfg.arm_s)
		cue("charge_hum_rise", poles[poles.size() / 2])


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		poles.append(base)
		lasting = true
		_next = float(cfg.arm_s)
		cue("fuse_light", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func imbue() -> void:
	set_coat(_shed)
	cue("rock_roll", ev.tip)


func _shed(h: HitEvent, part: VoxelPart) -> void:
	if retired or not is_instance_valid(part):
		return
	coat = 0.0
	_counter = {"at":part.global_position, "slot":h.caster_id}
	note("shed")


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in poles:
		if at.distance_to(foot) <= (float(cfg.rod_m) if spec.form == "raise" else 1.6):
			return foot
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not slabs.is_empty():
		return [{"at":slabs[0].at + UP * 0.1, "c":Art.INK, "e":1.94, "r":2.41}]
	if not poles.is_empty():
		return [{"at":poles[poles.size() / 2] + UP, "c":Art.INK, "e":1.75, "r":2.8}]
	return []


func busy() -> bool:
	return not slabs.is_empty() or not poles.is_empty() or _pending or not _counter.is_empty()


func _impact(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float) -> bool:
	if f == source or not home.can_hit(f) or (not f is Creature and friend(f)) or struck.has(f.get_instance_id()) or DuelDodge.passing(f):
		return false
	if not is_instance_valid(p) or p.missing or p.severed:
		return false
	if dir.is_zero_approx():
		dir = flat_aim()
	if warded(f, dir, at, "earth"):
		return false
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k) * k, "earth")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	var away := dir.slide(UP).normalized()
	pay_off(f, (flat_aim() if away.is_zero_approx() else away) + UP * 0.13, float(cfg.recoil_mps) * sqrt(k) / maxf(0.6, Tuning.f("knockback.gain_hit")), Art.print_of(), "earth")
	note("cracked", at)
	return true


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at + hit.normal * 0.13
	var f: Fighter = hit.get("fighter")
	if f != null:
		if not _impact(f, hit.part, hit.at, hit.dir, 1.0):
			return
		if not f is Creature:
			at = f.torso.global_position
	var base := ground(at)
	if base.is_finite() and sees(at, base + UP * 0.11):
		_split(base)
	splash(hit.at, UP, 12, 2.8, 0.066, Art.STONE)


func _split(base: Vector3, width := 0.0, height := 0.0, delay := 0.0) -> void:
	if not base.is_finite():
		return
	var wall_form := spec.form == "wall"
	var side := width if width > 0.0 else float(cfg.plate_m)
	var depth := float(cfg.wall_depth_m) if wall_form else side
	for q: Dictionary in slabs:
		if base.distance_to(q.base) < side * 0.74:
			return
	var frame := Basis.looking_at(flat_aim(), UP)
	var space := get_world_3d().direct_space_state
	var support := space.intersect_ray(PhysicsRayQueryParameters3D.create(base + UP * 0.13, base - UP * 0.15, MASK))
	if support.is_empty() or support.collider.has_meta(&"floating_stone"):
		return
	var prop := SolidPieces.breakable_of(support.collider)
	var material := "earth"
	if not Eye.mirrors(home, base, side * 0.45, 1).is_empty():
		material = "ice"
	elif (prop != null and prop.kind in ["wood","plank","oak","bridge"]) or String(support.collider.get_meta(&"kind", "")) in ["wood","plank"]:
		material = "wood"
	var lift := minf(Tuning.f("levitation.max_drift_m"), height if height > 0.0 else float(cfg.loft_m))
	var ceil_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(base + UP * 0.12, base + UP * (lift + 2.06), MASK))
	if not ceil_hit.is_empty():
		lift = minf(lift, float(ceil_hit.position.y) - base.y - 2.06)
	if lift < 0.22:
		return
	var wait := float(cfg.crack_s) + delay
	var duration := Tuning.f("levitation.hang_s") * Tuning.f("combo.payload_share")
	if spec.form == "raise":
		duration *= float(cfg.raise_time_k)
	slabs.append({"base":base, "at":base, "born":age, "frame":frame, "kind":material, "w":side, "d":depth,
		"ready":age + wait, "top":lift, "rise":0.0, "end":age + wait + duration, "body":null, "forced":false, "dust":0.0})
	note("split", base)
	cue("ice_crack" if material == "ice" else "stone_burst", base)


func _platform(q: Dictionary) -> bool:
	if court.solid.live().size() + get_tree().get_nodes_in_group(&"floating_stones").size() >= Tuning.i("duel.loose_pieces_cap"):
		return false
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	b.set_meta(&"floating_stone", true)
	b.set_meta(&"kind", q.kind)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(q.w, cfg.thick_m, q.d)
	cs.shape = box
	b.add_child(cs)
	add_child(b)
	b.add_to_group(&"floating_stones")
	b.global_transform = Transform3D(q.frame, q.at - UP * float(cfg.thick_m) * 0.5)
	q.body = b
	cue("chunk_rise", q.at)
	return true


func _ride(q: Dictionary, f: Fighter, dy: float, dt: float) -> void:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return
	var local: Vector3 = q.frame.inverse() * (f.torso.global_position - q.at)
	if absf(local.x) > q.w * 0.5 or absf(local.z) > q.d * 0.5:
		return
	var low := leg(f)
	if not is_instance_valid(low) or absf(low.low_y() - float(q.at.y)) > 0.32 or f.torso.linear_velocity.y > 5.0:
		return
	var id := f.get_instance_id()
	if not _ridden.has(id):
		var span := maxf(0.01, q.end - age)
		_ridden[id] = f == source or (not Knockback.guarded(f) and RuneTrap.claim_control(f, span))
		if _ridden[id]:
			note("rider", f)
	if not _ridden[id]:
		return
	if not f is Creature:
		for foot: Variant in f.feet.values():
			if foot != null and not foot.swing:
				foot.anchor += UP * dy
	# Only follow the deck upwards. No force ever pulls a jumper back.
	if dy <= 0.0:
		return
	var delta := clampf(dy / dt - f.torso.linear_velocity.y, 0.0, 21.0 * dt) * float(home.room.yields(f))
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.freeze and not part.severed and not part.missing:
			part.apply_central_impulse(UP * delta * part.mass)


func _remove(q: Dictionary) -> void:
	slabs.erase(q)
	if is_instance_valid(q.body):
		q.body.queue_free()
		splash(q.base, UP, 9, 1.37, 0.073, Art.STONE)
		home.scar.mark(q.base, q.w * 0.41, "soil")
		cue("impact_floor", q.base)
		note("settled", q.base)


func _move(q: Dictionary, dt: float) -> void:
	if age < q.ready and not q.forced:
		return
	if not is_instance_valid(q.body):
		if q.forced or not _platform(q):
			_remove(q)
			return
	var down: bool = q.forced or age >= q.end
	var rate := float(cfg.fall_mps) if q.forced else float(cfg.sink_mps)
	var height := move_toward(float(q.rise), 0.0 if down else float(q.top), dt * (rate if down else Tuning.f("combo.raft.rise_mps")))
	if down and height < 0.001:
		_remove(q)
		return
	var dy := height - float(q.rise)
	if dy != 0.0:
		for f: Fighter in others() + [source]:
			_ride(q, f, dy, dt)
		if age >= q.dust:
			q.dust = age + 0.097
			var offset: Vector3 = q.frame * Vector3(q.w * (rnd(_beat, 14) - 0.5), -cfg.thick_m, q.d * 0.45)
			fling(q.at + offset, Vector3.DOWN * 0.25, 0.05, Art.STONE[_beat % 4], 0.04, 0.65)
	q.rise = height
	q.at = q.base + UP * height
	q.body.global_position = q.at - UP * float(cfg.thick_m) * 0.5
	if height > float(told.get("peak", 0.0)):
		told["peak"] = height


func _chips(base: Vector3, r: float, fan := false) -> void:
	var origin := base + UP * 0.55
	for item: Array in near(origin, r):
		var f: Fighter = item[0]
		var part: VoxelPart = item[2]
		var dir := origin.direction_to(part.global_position)
		if fan and flat_aim().angle_to(dir.slide(UP)) > deg_to_rad(float(cfg.fan_deg)):
			continue
		if not f is Creature:
			part = leg(f)
		if is_instance_valid(part) and _impact(f, part, part.global_position, dir, 0.71):
			splash(part.global_position, dir, 12, 2.04, 0.083, Art.STONE)


func _wave() -> void:
	var base := feet_point()
	if spec.form == "burst":
		_split(base)
		_chips(base, float(cfg.burst_m), true)
	else:
		for foot: Vector3 in ring(int(cfg.nova_n), float(cfg.nova_r_m)):
			_split(foot, float(cfg.spread_m))
			_chips(foot, float(cfg.spread_m))


func work(dt: float) -> void:
	if not home.live() or retired:
		for q: Dictionary in slabs.duplicate():
			_remove(q)
		_pending = false
		held = -1.0
		_counter.clear()
		poles.clear()
		return
	if _pending:
		_pending = false
		_wave()
	if not _counter.is_empty():
		for item: Array in near(_counter.at, float(cfg.grab_m)):
			var f: Fighter = item[0]
			if f is Creature or f.slot == _counter.slot:
				var at := ground(f.torso.global_position)
				if at.is_finite():
					_split(at, float(cfg.spread_m), 1.22)
					_chips(at, float(cfg.grab_m))
				break
		_counter.clear()
	if held >= 0.0:
		var ray := stream(dt)
		if not ray.is_empty() and not told.has("split"):
			var base := ground(ray.to + UP * 0.23)
			if base.is_finite():
				_split(base)
				_split(ground(base - flat_aim() * 2.03), 1.59, 0.94, 0.12)
				_chips(base, float(cfg.ridge_m))
	if not poles.is_empty() and age >= _next:
		for base: Vector3 in poles:
			if spec.form == "wall":
				_split(base, float(cfg.wall_width_m), float(cfg.wall_lift_m))
				_chips(base, 0.9)
			else:
				_split(base, float(cfg.ridge_m))
				_chips(base, float(cfg.rod_m))
		poles.clear()
	var victim := sprung()
	if victim != null:
		var at: Vector3 = trap.at
		trap.clear()
		_split(at)
		_chips(at, float(cfg.rune_m) + 0.34)
	for q: Dictionary in slabs.duplicate():
		_move(q, dt)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "gravity":
		return
	for q: Dictionary in slabs:
		if at.distance_to(q.at) <= r + q.w * 0.61:
			q.forced = true
			note("dropped", q.at)


func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and not p.has_meta(&"deflected_rock") and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.vel = p.vel.rotated(UP, float(cfg.deflect_rad))
			p.set_meta(&"deflected_rock", true)
			note("deflected", p.pos)
