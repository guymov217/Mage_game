extends RigidBody3D
## A severed fastening drops an actual wearable. Store the original surviving
## cells only. A later pickup cannot repair wear or equip a different player.
var wearer: Fighter
var socket: VoxelPart
var gear := {}
var indices := PackedInt32Array()
var age := 0.0
var life := 0.0
var delay := 0.0
var take_m := 0.0
var departed := false
var reclaimed := false


func drop(c: Node3D, f: Fighter, p: VoxelPart, ad: Dictionary, incoming: Vector3) -> bool:
	var centre := Vector3.ZERO
	for i in ad.on.size():
		if ad.on[i] == 1:
			indices.append(i)
			centre += ad.pts[i]
	if indices.is_empty():
		return false
	centre /= float(indices.size())
	gear = ad
	wearer = f
	socket = p
	life = float(c.cfg.fall_s)
	delay = float(c.cfg.pickup_delay_s)
	take_m = float(c.cfg.pickup_m)
	var cell := Fighter.V * f.S
	var cloud := []
	var extent := Vector3.ZERO
	f._tuck_hold += 1
	for i in indices:
		var at: Vector3 = ad.pts[i] - centre
		extent = extent.max(at.abs())
		var col: Color = ad.cols[i] if ad.has("cols") else Color("aec3cb")
		cloud.append(VoxelShape.cube(at, cell, col, 0.07, 0.93, 0.97))
		f._knock_plate(p, ad, i, incoming, 0.0, false)
	f._tuck_end()
	f.armor_changed()
	mass = clampf(indices.size() * 0.022, 0.31, 4.8)
	collision_layer = VoxelPart.LAYER_DEBRIS
	collision_mask = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = extent * 2.0 + Vector3.ONE * cell
	var collider := CollisionShape3D.new()
	collider.shape = box
	add_child(collider)
	c.home.add_child(self)
	add_to_group(&"unlaced_plates")
	global_transform = Transform3D(p.global_basis.orthonormalized(), p.to_global(centre))
	if DisplayServer.get_name() != "headless":
		var draw := VoxelShape.new()
		add_child(draw)
		draw.set_cubes(cloud)
	var side := incoming.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.FORWARD
	if p.part_name.ends_with("R"):
		side = -side
	linear_velocity = (side - incoming * 0.44 + Vector3.UP * 0.46).normalized() * float(c.cfg.plate_mps)
	angular_velocity = side * 4.9 + Vector3.UP * 2.73
	return true


func _installed() -> bool:
	if not is_instance_valid(wearer) or not wearer.alive or not is_instance_valid(socket) or socket.severed or socket.missing:
		return false
	for ad: Dictionary in socket.get_meta(&"armor", []):
		if is_same(gear, ad):
			return true
	return false


func _physics_process(dt: float) -> void:
	age += dt
	if age >= life or not _installed() or not is_instance_valid(wearer.torso):
		queue_free()
		return
	var x := (wearer.torso.global_position - global_position).slide(Vector3.UP).length()
	if x > take_m:
		departed = true
	elif departed and age >= delay:
		take(wearer)


func take(f: Fighter) -> bool:
	if reclaimed or f != wearer or age < delay or age >= life or not departed or not _installed() or f.in_air() or f.state != "stand":
		return false
	var soles := RuneTrap.feet_of(f)
	if soles.is_empty() or not soles.any(func(q: Vector3): return q.distance_to(global_position) <= take_m):
		return false
	var test := PhysicsRayQueryParameters3D.create(f.torso.global_position, global_position, VoxelPart.LAYER_WORLD)
	if not get_world_3d().direct_space_state.intersect_ray(test).is_empty():
		return false
	# One-time transfer back to the same attachment. Replacement gear, a
	# severed limb or externally re-equipped cells invalidate the pickup.
	for i in indices:
		if i >= gear.on.size() or gear.on[i] != 0:
			return false
	for i in indices:
		gear.on[i] = 1
		gear.alive += 1
		var xf := Physique.plate_xf(socket, gear.cells[i], gear.pts[i], String(gear.id))
		if is_instance_valid(gear.get("node")):
			gear.node.multimesh.set_instance_transform(i, xf)
		FineArmor.sync(gear, i, xf)
	gear.erase("xf")
	gear.erase("box_o")
	socket.remove_meta("armor_box")
	socket.remove_meta("armor_outline")
	wearer._armor_dirty = true
	wearer.armor_changed()
	if socket == wearer.head:
		wearer._tuck_hair(socket)
	reclaimed = true
	queue_free()
	return true
