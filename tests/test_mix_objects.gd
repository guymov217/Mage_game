extends Node3D
## Real swept bodies, including a chip of the game's masonry and a wall between grip and ammunition.
const Objects := preload("res://scripts/spells/mix_objects.gd")

var t

class Cast extends Node:
	var source: Fighter
	var kind: String
	var key: String
	var cast_id := -1
	var touched := {}
	var surfaces := []

	func surface(at: Vector3, _n: Vector3, collider: Object, J: float) -> void:
		surfaces.append({"at": at, "object": collider, "J": J})


func _bolt(kind: String) -> SpellFx:
	var d := VfxDirector.attach(self)
	d.manual = true
	d.feel.drive_time_scale = false
	var mix := Cast.new()
	mix.kind = kind
	mix.key = {"quarry": "telekinesis+earth", "through": "telekinesis+air", "torch": "telekinesis+fire",
		"ricochet": "earth+telekinesis"}[kind]
	add_child(mix)
	var fx := d.play({"school": mix.key.get_slice("+", 0), "form": "bolt", "from": Vector3(0, 1, 0),
		"to": Vector3(0, 1, -8), "draw_only": true, "hold_frames": 0})
	for i in fx.fire_f:
		d.step(1.0 / 60.0)
	fx.set_meta("mixed_cast", mix)
	return fx


func _shape(b: PhysicsBody3D, at: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.position = at
	add_child(b)


func _ammo(at: Vector3, kind: String) -> RigidBody3D:
	var p := Breakable.Piece.new()
	p.mass = 3.0
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.freeze = true
	p.set_meta("kind", kind)
	_shape(p, at, Vector3.ONE * 0.2)
	Debris.count(p)
	return p


func _wall(z: float) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	_shape(wall, Vector3(0, 1, z), Vector3(4, 2, 0.06))
	return wall


func test_torch_uses_one_real_dry_piece() -> void:
	var fx := _bolt("torch")
	var screen := Breakable.template("ac_wood_screen")
	var loose := RigidBody3D.new()
	loose.add_child(Breakable.piece_mesh(screen, 0))
	t.check(Objects._fuel(loose), "a real untagged screen chip is recognised as wood")
	loose.free()
	t.check(not Objects.launch(fx), "no free fuel, the ordinary Bolt path remains available")
	_ammo(Vector3(0.3, 1, -0.5), "stone")
	var wood := _ammo(Vector3(-0.4, 1, -0.6), "wood")
	wood.set_meta("wet", 1.0)
	await get_tree().physics_frame
	t.check(not Objects.launch(fx), "wet wood and stone cannot be ignited")
	wood.set_meta("wet", 0.0)
	t.check(Objects.launch(fx), "dry fuel is usable")
	t.check(wood.has_meta("mix_burning") and not wood.freeze, "the physical piece is ignited and launched")
	t.eq(Breakable.pieces.size(), 2, "no duplicate mesh or body")
	await get_tree().physics_frame
	wood.set_meta("wet", 1.0)
	await get_tree().physics_frame
	t.check(not wood.has_meta("mix_burning"), "water quenches the fire")


func test_air_grip_respects_cover_and_stops_at_the_first_wall() -> void:
	var fx := _bolt("through")
	var mix := fx.get_meta("mixed_cast") as Cast
	var p := _ammo(Vector3(0, 1, -1.4), "stone")
	var cover := _wall(-1.0)
	var target := _wall(-3.0)
	_wall(-5.0)
	await get_tree().physics_frame
	t.check(not Objects.launch(fx), "a solid wall blocks the grip")
	cover.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(Objects.launch(fx), "exposed rubble flies")
	for i in 50:
		await get_tree().physics_frame
	t.eq(mix.surfaces.size(), 1, "one contact, one forward burst")
	if not mix.surfaces.is_empty():
		t.check(mix.surfaces[0].object == target, "the physical cover in front took the blow")
	t.check(fx.struck_at.is_finite() and fx.struck_at.z > -3.1, "the picture ends on the struck wall")
	t.check(p.global_position.z > -3.1 and not p.has_meta("mixed_throw"), "the same body drops on the near side")


func test_quarry_removes_the_exact_live_chunk() -> void:
	var fx := _bolt("quarry")
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 2.4, 0.45)
	var stone := Breakable.make(self, "sp_wall_stone", "stone", Vector3(1, 0, -0.4), 0.0,
		box, Vector3.UP * 1.2, [], {}, false)
	stone.solid_rubble = true
	await get_tree().physics_frame
	t.check(Objects.launch(fx), "the spell extracts a nearby stone")
	var pulled := 0
	var stone_piece: RigidBody3D
	var initial := Vector3.ZERO
	for c: Dictionary in stone._chunks:
		if not bool(c.alive) and is_instance_valid(c.node):
			var parent: Node = c.node.get_parent()
			if parent.has_meta("mixed_throw"):
				pulled += 1
				stone_piece = parent as RigidBody3D
				initial = stone_piece.global_position
				t.check(Breakable.pieces.has(parent), "the original mesh is now a registered piece")
				t.check(c.shape.is_queued_for_deletion(), "its original collider is being removed")
	t.eq(pulled, 1, "only one chunk is propelled")
	if stone_piece != null:
		for i in 30:
			await get_tree().physics_frame
		t.check(stone_piece.global_position.z < initial.z - 0.25,
			"the extracted block moves out of the hole (%s -> %s)" % [initial, stone_piece.global_position])
		t.check(not stone_piece.get_collision_exceptions().has(stone), "the rest of the wall is still cover")


func test_ricochet_uses_only_loose_rubble_once() -> void:
	var fx := _bolt("ricochet")
	var p := _ammo(Vector3(0.8, 1.0, -8), "stone")
	await get_tree().physics_frame
	var info := {"at": fx.to, "normal": Vector3.BACK}
	t.check(Objects.rethrow(fx, info), "a loose piece is lifted near first contact")
	t.check(not Objects.rethrow(fx, info), "no recursive second throw")
	info.at = Vector3(8, 1, -8)
	for i in 42:
		await get_tree().physics_frame
	t.check(p.linear_velocity.x < 0.0, "the aim was sampled on contact")
