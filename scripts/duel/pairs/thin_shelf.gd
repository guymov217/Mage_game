extends RefCounted
## A real support in the courtyard. Its downward face blocks incoming
## shots as well as its top. Owner and opponent use the same contact.
const UP := Vector3.UP
const SLIP := &"pair_ice"
var cast: Node
var body: AnimatableBody3D
var frame := Basis.IDENTITY
var top := Vector3.ZERO
var size := Vector3.ONE
var grip := 1.0
var slide_min := 0.0
var riders := {}
var vertical := false
var falling := false
var velocity := 0.0
var born := 0.0
var expires := 0.0
var anchor := Vector3.INF
var role := ""
var closed := false


func build(c: Node, at: Vector3, basis: Basis, dims: Vector3, mode: String, slick := 1.0, slide := 0.0) -> bool:
	if c.court.solid.live().size() + c.get_tree().get_nodes_in_group(&"floating_stones").size() >= Tuning.i("duel.loose_pieces_cap"):
		return false
	cast = c
	top = at
	size = dims
	frame = basis
	grip = slick
	slide_min = slide
	role = mode
	vertical = mode == "fence"
	born = c.age
	expires = born + Tuning.f("levitation.hang_s")
	body = AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	body.set_meta(&"floating_ice", true)
	body.set_meta(&"kind", "ice")
	var material := PhysicsMaterial.new()
	material.friction = slick
	body.physics_material_override = material
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	c.add_child(body)
	body.add_to_group(&"floating_stones")
	body.global_transform = Transform3D(frame, centre())
	return true


func centre() -> Vector3:
	return top - UP * size.y * 0.5


func closest(point: Vector3) -> Vector3:
	var local := frame.inverse() * (point - centre())
	return centre() + frame * local.clamp(-size * 0.5, size * 0.5)


func across(point: Vector3, margin := 0.0) -> bool:
	var local := frame.inverse() * (point - top)
	return absf(local.x) <= size.x * 0.5 + margin and absf(local.z) <= size.z * 0.5 + margin


## Only the static world and rubble bound the movement. Starting a
## physics cast inside one's own shape must not stop the slab.
func clear_fraction(dir: Vector3) -> float:
	if dir.length_squared() < 0.000001:
		return 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = (body.get_child(0) as CollisionShape3D).shape
	q.collision_mask = cast.MASK
	q.transform = body.global_transform
	q.motion = dir
	q.exclude = [body.get_rid()]
	var fractions := body.get_world_3d().direct_space_state.cast_motion(q)
	return float(fractions[0]) if not fractions.is_empty() else 1.0


func _off(id: int) -> void:
	var f: Fighter = riders[id] if is_instance_valid(riders[id]) else null
	riders.erase(id)
	if grip < 1.0 and is_instance_valid(f) and f.get_meta(SLIP, 0) == get_instance_id():
		f.remove_meta(SLIP)
		f.mods.accel = float(f.mods.get("accel", grip)) / grip


func _ride(f: Fighter, motion: Vector3, dt: float) -> void:
	var id := f.get_instance_id()
	if not f.alive or not is_instance_valid(f.torso) or not across(f.torso.global_position) or DuelDodge.passing(f) or (grip < 1.0 and f.has_meta(&"even_sole")):
		_off_if(id)
		return
	var low: VoxelPart = cast.leg(f)
	if (grip < 1.0 and preload("res://scripts/duel/pairs/salt_ground.gd").boots(cast, f)) or not is_instance_valid(low) or absf(low.low_y() - top.y) > 0.34 or f.torso.linear_velocity.y > 4.3:
		_off_if(id)
		return
	if not riders.has(id):
		if grip < 1.0:
			if f.has_meta(SLIP):
				return
			f.set_meta(SLIP, get_instance_id())
			f.mods.accel = float(f.mods.get("accel", 1.0)) * grip
		riders[id] = f
		cast.note("rider", f)
	# A stationary rider is never launched sideways. A moving one keeps
	# momentum even after releasing the direction buttons.
	var glide := f.torso.linear_velocity.slide(UP)
	var lateral := Vector3.ZERO
	if grip < 1.0 and glide.length() > slide_min:
		if not cast.told.has("slide"):
			cast.note("slide", f)
			cast.cue("snow_glint", top)
		lateral += glide.limit_length(3.4) * (dt * 0.4)
	if role == "glide" and f == cast.source and motion.slide(UP).length_squared() > 0.000001:
		lateral += (motion.slide(UP) / dt - glide).limit_length(9.0 * dt)
	if not f is Creature:
		for foot: Variant in f.feet.values():
			if foot != null and not foot.swing:
				foot.anchor += motion
	var rise := clampf(motion.y / dt - f.torso.linear_velocity.y, 0.0, 21.0 * dt) if motion.y > 0.0 else 0.0
	var adjust := (UP * rise + lateral) * float(cast.home.room.yields(f))
	if not adjust.is_zero_approx():
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(p.mass * adjust)


func _off_if(id: int) -> void:
	if riders.has(id):
		_off(id)


func move(motion: Vector3, dt: float) -> bool:
	var part := clear_fraction(motion)
	var actual := motion * part
	if not falling and not vertical:
		for f: Fighter in cast.others() + [cast.source]:
			if is_instance_valid(f):
				_ride(f, actual, dt)
	top += actual
	body.global_position = centre()
	return part >= 0.999


func drop() -> void:
	if falling:
		return
	falling = true
	anchor = Vector3.INF
	for id: int in riders.keys():
		_off(id)
	cast.note("dropped", top)


func descend(dt: float) -> bool:
	velocity += dt * 9.81
	if not move(-UP * velocity * dt, dt) or top.y < -2.0 or velocity > 16.0:
		cast.note("shattered", top)
		cast.cue("ice_crack", top)
		close()
		return true
	return false


func close() -> void:
	if closed:
		return
	closed = true
	for id: int in riders.keys():
		_off(id)
	if is_instance_valid(body):
		body.collision_layer = 0
		body.queue_free()
