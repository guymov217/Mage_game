extends RefCounted
## Keep the same ammo node from the first gust through the last clank.
## A removed plate, dead target or newer owner can never leave it stuck.
const Loose := preload("res://scripts/duel/pairs/cold_shards.gd")
const UP := Vector3.UP
const KEY := &"scrapwind_owner"


static func live(c: Node, mark: Dictionary) -> bool:
	if not is_instance_valid(mark.f) or not c.home.can_hit(mark.f) or not is_instance_valid(mark.tile.p):
		return false
	var tile: Dictionary = mark.tile
	var p: VoxelPart = tile.p
	if p.severed or p.missing or not p.has_meta(&"armor") or tile.i >= tile.ad.on.size() or not tile.ad.on[tile.i]:
		return false
	for ad: Dictionary in p.get_meta(&"armor"):
		if is_same(ad, tile.ad):
			return true
	return false


static func tile_at(mark: Dictionary) -> Vector3:
	var tile: Dictionary = mark.tile
	return tile.p.to_global(tile.ad.pts[tile.i])


static func _clear(c: Node3D, b: RigidBody3D, from: Vector3, to: Vector3) -> bool:
	if from.distance_squared_to(to) < 0.0001:
		return true
	var ray := PhysicsRayQueryParameters3D.create(from, to, c.MASK, [b.get_rid()])
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func _caught(c: Node, mark: Dictionary, at: Vector3) -> bool:
	var delta := (at - (mark.from as Vector3)).slide(UP)
	var away := (tile_at(mark) - (mark.from as Vector3)).slide(UP)
	match c.spec.form:
		"bolt", "burst":
			var angle := float(c.cfg.bolt_deg) if c.spec.form == "bolt" else float(c.cfg.fan_deg)
			return delta.length() < away.length() + 0.44 and delta.angle_to(c.flat_aim()) <= deg_to_rad(angle)
		"nova":
			return delta.length() < float(c.cfg.nova_m) and delta.dot(away) >= 0.0
		"wall":
			return delta.length() <= float(c.cfg.wall_m) * 1.61
		"raise":
			return delta.length() <= float(c.cfg.raise_m)
		"rune", "imbue":
			return delta.length() <= float(c.cfg.coat_m)
	return true


static func collect(c: Node3D, mark: Dictionary) -> void:
	if not live(c, mark):
		return
	var goal := tile_at(mark)
	var range_m := float(c.cfg.beam_m) if c.spec.form == "beam" else float(c.cfg.grab_m)
	var scrap := []
	for obj: Node in c.get_tree().get_nodes_in_group(&"ammo"):
		if not Loose.loose(c, obj) or obj.has_meta(KEY) or obj.has_meta(&"cold_sliver"):
			continue
		var b := obj as Breakable.Piece
		var dist := b.global_position.distance_to(goal)
		if dist > range_m or not _caught(c, mark, b.global_position):
			continue
		if not _clear(c, b, b.global_position, goal) or not _clear(c, b, mark.from, b.global_position):
			continue
		scrap.append({"b": b, "d": dist})
	scrap.sort_custom(func(a, b): return a.d < b.d)
	for entry: Dictionary in scrap:
		if c.count >= Tuning.i("combo.air_metal.max_pieces"):
			break
		var b: Breakable.Piece = entry.b
		var saved := {"b": b, "grav": b.gravity_scale, "mask": b.collision_mask, "layer": b.collision_layer,
			"ccd": b.continuous_cd, "at": b.global_position, "snap": false, "n": c.count, "born": c.age}
		b.set_meta(KEY, c.get_instance_id())
		b.remove_from_group(&"ammo")
		b.set_physics_process(false)
		b.freeze = false
		b.sleeping = false
		b.collision_layer = 0
		b.collision_mask = c.MASK
		b.continuous_cd = true
		b.gravity_scale = 0.0
		b.angular_velocity = Vector3(3.8, 4.9, 0.7)
		b.linear_velocity = b.global_position.direction_to(goal) * float(c.cfg.piece_mps)
		mark.items.append(saved)
		c.count += 1
		c.note("lifted", c.count)


static func release(c: Node, mark: Dictionary, e: Dictionary) -> void:
	mark.items.erase(e)
	if not is_instance_valid(e.b) or e.b.is_queued_for_deletion() or e.b.get_meta(KEY, 0) != c.get_instance_id():
		return
	var b: Breakable.Piece = e.b
	b.remove_meta(KEY)
	if b.has_meta(&"mixed_throw"):
		return
	b.gravity_scale = e.grav
	b.collision_layer = e.layer
	b.collision_mask = e.mask
	b.continuous_cd = e.ccd
	b.freeze = false
	b.sleeping = false
	b.age = 0.0
	b.still = 0.0
	b.set_physics_process(true)
	if not b.is_in_group(&"ammo"):
		b.add_to_group(&"ammo")
	var outward := (mark.dir as Vector3).slide(UP).normalized()
	b.linear_velocity = outward * 1.03 + UP * 0.63
	b.angular_velocity = Vector3(0, 2.6, 1.7)


static func _land(c: Node, mark: Dictionary, e: Dictionary, at: Vector3, dir: Vector3) -> bool:
	var f: Fighter = mark.f
	if DuelDodge.passing(f) or c.warded(f, dir, at, "metal"):
		return false
	var k := clampf(float(e.b.mass) / 0.93, 0.26, 1.0)
	var j := float(c.budget) * Tuning.f("combo.payload_share") * float(c.cfg.piece_k) * k
	var h: HitEvent = c.blow(f, mark.tile.p, at, dir, j, "metal")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	c.eats(h, float(c.cfg.opening_m) * 0.36 * k)
	e.b.linear_velocity = Vector3.ZERO
	e.b.angular_velocity = Vector3.ZERO
	e.b.freeze = true
	e.b.collision_mask = 0
	e.snap = true
	c.cue("rock_knock", at)
	c.note("clank", e.b)
	if not mark.asked:
		mark.asked = true
		var seconds := maxf(0.0, float(mark.end) - float(c.age))
		mark.claimed = not Knockback.guarded(f) and RuneTrap.claim_control(f, seconds)
	return true


static func follow(c: Node3D, mark: Dictionary, dt: float) -> void:
	var plate := tile_at(mark)
	var part: VoxelPart = mark.tile.p
	var n := (plate - part.global_position).normalized()
	var side := n.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var mass := 0.0
	for e: Dictionary in mark.items.duplicate():
		if not is_instance_valid(e.b) or e.b.is_queued_for_deletion() or e.b.get_meta(KEY, 0) != c.get_instance_id():
			release(c, mark, e)
			continue
		var b: Breakable.Piece = e.b
		var goal := plate + n * 0.087 + side * (int(e.n) % 2 - 0.5) * 0.15 + UP * (floorf(float(e.n) / 2.0) - 0.5) * 0.14
		if not e.snap:
			var dir := b.global_position.direction_to(goal)
			if not _clear(c, b, b.global_position, goal) or not _clear(c, b, e.at, b.global_position):
				release(c, mark, e)
				continue
			var contact := Geometry3D.get_closest_point_to_segment(goal, e.at, b.global_position)
			e.at = b.global_position
			if goal.distance_to(contact) > float(c.cfg.catch_m):
				b.linear_velocity = b.linear_velocity.lerp(dir * float(c.cfg.piece_mps), minf(1.0, dt * 28.0))
				continue
			if not _land(c, mark, e, plate, dir if not dir.is_zero_approx() else -n):
				release(c, mark, e)
				continue
		b.global_position = goal
		mass += b.mass
	mark.weight = minf(mass, float(c.cfg.weight_kg))
	if mark.claimed and mass > 0.0:
		var f: Fighter = mark.f
		var factor := maxf(Tuning.f("combo.min_move_mult"), 1.0 - float(mark.weight) * float(c.cfg.drag_per_kg))
		if f.slow_timer <= 0.0 or f.slow_factor >= factor:
			f.slow(minf(3.0 * dt, maxf(0.0, float(mark.end) - float(c.age))), factor)
