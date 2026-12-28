extends "res://scripts/duel/pairs/force_order.gd"
## One impact leaves a neutral block. Floors, obstacles and feet get real
## colliders. Only the two moving orbiters use projectile-only sweeps.
var blocks := []
var orbit := []
var _stairs := {}
var _size := 0.0
var _duration := 0.0


func start() -> void:
	_size = float(cfg.side_m)
	_duration = Tuning.f("combo.tk_arcane.cube_s")
	court.solid.contacted.connect(_land)
	super()


func _block(at: Vector3, w: float, motion := false) -> Dictionary:
	if not at.is_finite() or retired or blocks.size() >= 10:
		return {}
	if court.solid.live().size() + get_tree().get_nodes_in_group(&"floating_stones").size() >= Tuning.i("duel.loose_pieces_cap"):
		return {}
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * w
	var tr := Transform3D(Basis.looking_at(flat_aim(), UP), at)
	if not motion:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform = tr
		q.collision_mask = MASK | VoxelPart.LAYER_BODY
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return {}
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta(&"floating_stone", true)
	body.set_meta(&"force_step", cast_id)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	court.add_child(body)
	body.global_transform = tr
	body.add_to_group(&"floating_stones")
	var entry := {"at": at, "w": w, "body": body, "end": age + _duration, "born": age}
	blocks.append(entry)
	note("parked", at)
	cue("orb_seat", at)
	return entry


func stopped(hit: Dictionary) -> void:
	# Place on the incoming side even after a glancing impact. Slide the
	# candidate a little back toward the launch if the struck arm occupies it.
	var d: Vector3 = hit.dir
	var n: Vector3 = hit.normal
	var w := _size * (0.75 if spec.form == "burst" else 1.0)
	for i in 4:
		var point: Vector3 = hit.at + n * (w * 0.54 + 0.04) - d * (0.094 + i * 0.156)
		if sees(hit.at + n * 0.07, point) and not _block(point, w).is_empty():
			return
	note("crowded", hit.at)


func line(_dt: float) -> void:
	if _stairs.is_empty():
		_stairs = {"a": feet_point(), "d": flat_aim(), "next": age, "n": 0, "reach": (ray.from as Vector3).distance_to(ray.to)}
	if age < float(_stairs.next) or _stairs.n >= int(cfg.stair_n):
		return
	var i := int(_stairs.n)
	_stairs.n = i + 1
	_stairs.next = age + float(cfg.stair_s)
	var w := _size * 0.81
	var reach := 1.25 + i * (w + 0.035)
	var h := w * 0.5 + 0.052 + i * float(cfg.step_m)
	if reach >= float(_stairs.reach) - 0.22 or h > Tuning.f("telekinesis.reach"):
		return
	var at: Vector3 = _stairs.a + _stairs.d * reach + UP * h
	if sees(ev.tip, at + UP * (w * 0.5 + 0.069)) and not _block(at, w).is_empty():
		note("stair", blocks.size())


func solidify(site: Dictionary) -> void:
	if spec.form == "wall":
		_block(site.at + UP * 1.08, _size)
		return
	# Alternating faces leave actual footholds on the climbable stack.
	var side := flat_aim().cross(UP)
	for i in 4:
		var h := _size * (i + 0.5) + 0.042 + 0.011 * i
		var point: Vector3 = site.at + UP * h + side * (0.185 if i % 2 else -0.185)
		if h > Tuning.f("telekinesis.reach") or _block(point, _size).is_empty():
			break


func stations(at: Vector3) -> void:
	for i in 4:
		var aim := flat_aim().rotated(UP, TAU * i / 4.0)
		var start := at + aim * 1.33
		if sees(at, start):
			_block(start, _size)
	note("box", blocks.size())


func under(f: Fighter, at: Vector3) -> void:
	if Knockback.guarded(f) or (f is Creature and ((f as Creature).reactor().guarded() or float(home.room.yields(f)) <= 0.0)):
		return
	var foot := ground(f.torso.global_position)
	if not foot.is_finite() or not sees(at + UP * 0.13, foot + UP * 0.13):
		return
	var w := _size * 0.76
	var span := float(cfg.ride_s)
	var lift := minf(w, Tuning.f("telekinesis.reach"))
	var volume := BoxShape3D.new()
	volume.size = Vector3(w, lift + 2.07, w)
	var test := PhysicsShapeQueryParameters3D.new()
	test.shape = volume
	test.transform = Transform3D(Basis.looking_at(flat_aim(), UP), foot + UP * (0.064 + 0.5 * volume.size.y))
	test.collision_mask = MASK | VoxelPart.LAYER_BODY
	var exclude: Array[RID] = []
	for p: VoxelPart in f.parts:
		if is_instance_valid(p):
			exclude.append(p.get_rid())
	test.exclude = exclude
	if not get_world_3d().direct_space_state.intersect_shape(test, 1).is_empty() or not RuneTrap.claim_control(f, span):
		return
	var q := _block(foot - UP * w * 0.5, w, true)
	if not q.is_empty():
		q.rider = f
		q.base = foot
		q.lift = lift
		note("lift", f)


func _rise(q: Dictionary, dt: float) -> void:
	var u := clampf((age - float(q.born)) / float(cfg.ride_s), 0.0, 1.0)
	var next: Vector3 = q.base + UP * (float(q.lift) * smoothstep(0.0, 1.0, u) - float(q.w) * 0.5)
	var dy := next.y - float(q.at.y)
	var f: Fighter = q.rider
	q.at = next
	q.body.global_position = next
	if u >= 1.0:
		q.erase("rider")
	if not home.can_hit(f) or DuelDodge.passing(f) or flat_gap(f, next) > float(q.w) * 0.66 or f.torso.linear_velocity.y > 4.0:
		return
	if not f is Creature:
		for paw: Variant in f.feet.values():
			if paw != null and not paw.swing:
				paw.anchor += UP * dy
	var dv := clampf(dy / maxf(0.001, dt) - f.torso.linear_velocity.y, 0.0, 22.0 * dt) * float(home.room.yields(f))
	for p: VoxelPart in f.parts:
		if _live(p) and not p.freeze:
			p.apply_central_impulse(UP * dv * p.mass)


func _drop(q: Dictionary, why: String) -> void:
	if not blocks.has(q):
		return
	blocks.erase(q)
	if is_instance_valid(q.body):
		q.body.collision_layer = 0
		q.body.queue_free()
	if why != "gone":
		_split(q.at, why)


func _split(at: Vector3, why: String) -> void:
	if why == "blocked":
		note("shed", at)
	if why in ["blocked", "swallowed"]:
		splash(at, UP, 14, 2.08, 0.074, Art.BLUE, 0.49)
		cue("brand_clang", at)
	note(why, at)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or p.form != "bolt" or p.ward_hit or hit.get("curtain", false):
		return
	for q: Dictionary in blocks.duplicate():
		if is_instance_valid(q.body) and q.body == hit.get("collider"):
			p.state = SolidPieces.GONE
			_drop(q, "swallowed" if p.school == "space" else "blocked")
			return


func clothe() -> void:
	for i in 2:
		var at := _around(PI * i)
		orbit.append({"phase": PI * i, "at": at, "visible": sees(source.torso.global_position, at)})
	court.solid.blade_walls.append(self)


func _around(phase: float) -> Vector3:
	return source.torso.global_position + flat_aim().rotated(UP, age * float(cfg.orbit_rps) + phase) * float(cfg.orbit_m)


func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if retired or coat <= 0.0 or not is_instance_valid(source) or p.caster == source or p.ward_hit or p.form != "bolt" or p.state != SolidPieces.FLY:
		return {}
	var best := {}
	for q: Dictionary in orbit:
		var radius := _size * 0.354 + p.radius
		var box := AABB(q.at - Vector3.ONE * radius, Vector3.ONE * 2.0 * radius)
		var at: Variant = box.intersects_segment(p.pos, p.pos + motion)
		if at == null or not q.visible or not sees(at, q.at):
			continue
		var k := p.pos.distance_to(at) / maxf(0.0001, motion.length())
		if k < float(best.get("fraction", INF)):
			best = {"curtain": self, "fraction": k, "at": at, "block": q}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if retired or coat <= 0.0 or not orbit.has(cut.block) or p.state != SolidPieces.FLY:
		return false
	orbit.erase(cut.block)
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	_split(cut.at, "swallowed" if p.school == "space" else "blocked")
	if orbit.is_empty():
		coat = 0.0
	return true


func advance(dt: float) -> void:
	if coat <= 0.0:
		orbit.clear()
		court.solid.blade_walls.erase(self)
	for q: Dictionary in orbit:
		q.at = _around(q.phase)
		q.visible = sees(source.torso.global_position, q.at)
	for q: Dictionary in blocks.duplicate():
		if not is_instance_valid(q.body) or age >= float(q.end):
			_drop(q, "faded")
		elif q.has("rider"):
			_rise(q, dt)


func cancel_at(at: Vector3, r: float, school: String) -> void:
	if school == "space":
		for q: Dictionary in blocks.duplicate():
			if at.distance_to(q.at) <= r + float(q.w) * 0.52:
				_drop(q, "swallowed")
	for q: Dictionary in orbit.duplicate():
		if at.distance_to(q.at) <= r + _size * 0.36:
			orbit.erase(q)
			_split(q.at, "swallowed" if school == "space" else "opened")
	if orbit.is_empty():
		coat = 0.0


func active() -> bool:
	return not blocks.is_empty()


func clear_objects() -> void:
	orbit.clear()
	if is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid.blade_walls.erase(self)
	for q: Dictionary in blocks.duplicate():
		_drop(q, "gone")


func picture(out: Array, t: float) -> void:
	for q: Dictionary in blocks:
		if is_instance_valid(q.body):
			Art.block(out, q.at, q.body.global_basis, q.w, t, float(q.end) - age < 0.38)
	for q: Dictionary in orbit:
		if q.visible:
			Art.block(out, q.at, Basis.IDENTITY, _size * 0.708, t, false)
