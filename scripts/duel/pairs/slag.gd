extends "res://scripts/duel/pairs/coal_well.gd"
## From above, always after the gravity warning. The glowing block and
## the cold piece of ammunition are the same budgeted rubble body.
const Wet := preload("res://scripts/duel/pairs/arc_path.gd")
const Forms := preload("res://scripts/duel/pairs/pair_forms.gd")
var rocks := []
var scorched := {}
var _dry_at := {}


func bolt() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.51):
		_point(at, float(cfg.bolt_m), 1.0, 0.0)


func _stock(at: Vector3, size: Vector3) -> Breakable.Piece:
	if Debris._lying_n() >= mini(Tuning.i("duel.loose_pieces_cap"), Debris._cap()):
		note("full")
		return null
	var probe := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size
	probe.shape = box
	probe.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	var facing := flat_aim()
	var basis_at := Basis(UP, atan2(facing.x, facing.z))
	var centre := Vector3.INF
	for j in [0, 1, -1, 2, -2, 3, -3]:
		var offset := Vector3.ZERO if j == 0 else facing.rotated(UP, float(j) * PI / 3.5) * 0.73
		var foot := ground(at + offset)
		if not foot.is_finite() or absf(foot.y - at.y) > 0.17 or not sees(at + UP * 0.64, foot + UP * 0.64):
			continue
		var p := foot + UP * (size.y * 0.5 + 0.038)
		probe.transform = Transform3D(basis_at, p)
		if not get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty():
			continue
		var busy_spot := false
		for old: Variant in rocks:
			if is_instance_valid(old) and not old.is_queued_for_deletion() and old.global_position.distance_to(p) < size.x + 0.012:
				busy_spot = true
				break
		if not busy_spot:
			centre = p
			break
	if not centre.is_finite():
		note("occupied")
		return null
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	p.mass = Tuning.f("combo.furnace.slag_mass")
	p.linear_damp = 0.72
	p.angular_damp = 1.59
	p.continuous_cd = true
	p.freeze = true
	p.set_meta(&"hot_slag", cast_id)
	var shape := CollisionShape3D.new()
	shape.shape = box
	p.add_child(shape)
	p.transform = court.global_transform.affine_inverse() * Transform3D(basis_at, centre)
	court.add_child(p)
	p.set_physics_process(false)
	Debris.count(p)
	rocks.append(p)
	note("lump", p)
	return p


func opened(q: Dictionary) -> void:
	var size := Vector3(0.72, 0.69, 0.57) if spec.form == "wall" else Vector3(0.57, 0.46, 0.57)
	if spec.form == "burst":
		size *= 0.78
	q["size"] = size
	var support := PhysicsRayQueryParameters3D.create(q.at + UP * 0.12, q.at - UP * 0.23, MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(support)
	if not hit.is_empty() and spec.form == "raise":
		var b := Growth.fuel_of(hit.collider)
		if is_instance_valid(b):
			q["bridge"] = b
			q["char_at"] = age + float(cfg.char_s)
			if is_instance_valid(Matter.current):
				Matter.current.contact_prop(b, q.at, "fire", null, spec.power)
	var p := _stock(q.at, size)
	if is_instance_valid(p):
		q["rock"] = p
		q.at = p.global_position - UP * (size.y * 0.5 + 0.038)
		q.mid = p.global_position + UP * (size.y * 0.5 + 0.054)
	else:
		# No invisible collider where a boot or a prop already stands.
		# A clot of airborne coals is all the material that fits here.
		q["mist"] = true
	scene(q)


func _release_stone(q: Dictionary) -> void:
	if is_instance_valid(q.get("rock")):
		var p: Breakable.Piece = q.rock
		p.collision_layer = 0
		p.queue_free()
		rocks.erase(p)
		q.erase("rock")


func _onward(q: Dictionary) -> void:
	if q.get("fell", false):
		return
	q["fell"] = true
	var a: Vector3 = q.at
	_release_stone(q)
	_close(q, false)
	var lower := ground(a - UP * 0.51, 6.8)
	if not lower.is_finite() or lower.y > a.y - 0.6:
		return
	_point(lower, float(cfg.bolt_m), 0.72, 0.0, 0.48)
	if not marks.is_empty():
		marks.back()["fell"] = true
		note("through", lower)


func cooling(q: Dictionary, _dt: float) -> void:
	if q.has("rock") and (not is_instance_valid(q.rock) or q.rock.is_queued_for_deletion()):
		_close(q, false)
		return
	q.hot = clampf((float(q.end) - age) / maxf(0.01, float(q.end) - float(q.due)), 0.0, 1.0)
	if q.has("bridge"):
		if not is_instance_valid(q.bridge) or q.bridge.broken or q.bridge.is_queued_for_deletion():
			_onward(q)
		elif age >= float(q.char_at) and not q.get("fell", false) and is_instance_valid(Matter.current):
			var plank: Breakable = q.bridge
			if Matter.current.prop_state(plank).burning:
				# Only a burning support can fail. Its actual HP decides
				# whether the lump now has any lower floor to fall to.
				q.char_at = INF
				plank.struck(q.at, float(cfg.char_J) * clampf(spec.power, 0.55, 1.0), Vector3.DOWN)
				note("charred", q.at)


func _dry(f: Fighter) -> void:
	var id := f.get_instance_id()
	if age < float(_dry_at.get(id, -1.0)) or not Wet.wet(self, f):
		return
	_dry_at[id] = age + 0.34
	if is_instance_valid(Matter.current):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed:
				Matter.current.add_part(p, "wet", -1.0)
	if not f is Creature and ClothLayer.on():
		for cloth: ClothSurface in ClothLayer.surfaces_of(f):
			if cloth.live():
				ClothLayer.current._op(f, cloth, "soak", {"c":Vector3.ZERO, "r":2.0, "k":-1.0})
		ClothLayer.current._soak.erase(id)
	note("dried", f)


func scene(q: Dictionary) -> void:
	var at: Vector3 = q.at
	var mid: Vector3 = q.mid
	var r := Tuning.f("combo.furnace.dry_radius") * sqrt(float(q.hot))
	if r < 0.19:
		return
	for f: Fighter in others():
		if ready_for(f) and flat_gap(f, at) <= r and absf(f.torso.global_position.y - at.y) <= 2.02 and sees(mid, f.torso.global_position):
			_dry(f)
	if home.water_floor.wet_at(at):
		home.water_floor.contact("fire", at, r)
		cue("steam_hiss", at)
		note("steamed", at)
	else:
		home.water_floor.contact("fire", at, r)
	for other: Variant in home.casts:
		if is_instance_valid(other) and other != self and not other.retired and other is Forms and other.ice != null:
			other.melt(at, maxf(0.08, r - 0.3))
	if not is_instance_valid(Matter.current):
		return
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = r
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, mid)
	query.collision_mask = MASK
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 14):
		var wood := Growth.fuel_of(hit.collider)
		if not is_instance_valid(wood) or scorched.has(wood.get_instance_id()):
			continue
		var box := Growth.box_of(wood)
		var point := mid.clamp(box.position, box.end)
		if not sees(mid, point.lerp(mid, 0.11)):
			continue
		scorched[wood.get_instance_id()] = true
		Matter.current.contact_prop(wood, point, "fire", null, spec.power * Tuning.f("combo.payload_share"))
		note("wood", point)


func cooled(q: Dictionary, _natural: bool) -> void:
	if not is_instance_valid(q.get("rock")) or q.rock.is_queued_for_deletion():
		return
	var p: Breakable.Piece = q.rock
	p.remove_meta(&"hot_slag")
	p.add_to_group(&"ammo")
	if DisplayServer.get_name() != "headless":
		var voxels := VoxelShape.new()
		p.add_child(voxels)
		voxels.set_cubes(Hearth.slag(q.size, 0.0))
	note("ammo", p)


func water(at: Vector3, r: float) -> void:
	super(at, r)
	# A direct splash can meet the outside of the solid instead of
	# finding a sight line to the flame on its upper face.
	for q: Dictionary in wells.duplicate():
		if is_instance_valid(q.get("rock")) and q.rock.global_position.distance_to(at) < r + 0.31:
			_close(q, false)
			cue("steam_hiss", at)
			splash(at, UP, 12, 2.13, 0.07, [Hearth.WHITE, Hearth.SMOKE], 0.64)
			note("quenched", at)


func retire() -> void:
	for q: Dictionary in wells:
		_release_stone(q)
	super()


func _exit_tree() -> void:
	for q: Dictionary in wells:
		_release_stone(q)
	super()
