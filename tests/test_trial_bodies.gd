extends Node
## Academy trials. Exercise the actual imported models and the indexed physical
## bodies together. No simulated wizard, constructed spell or AI fixture needed.

var t
var _profiles := {}


func _spawn(model_id: String, location: Vector3) -> Creature:
	if _profiles.is_empty():
		var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creatures/encounters.json"))
		for row: Dictionary in table.encounters:
			var stats := {"boss": row.boss}
			for k in row.stats:
				stats[k] = float(row.stats[k].value)
			_profiles[row.id] = stats
	var key := model_id
	if model_id.begins_with("foldling_"):
		key = "foldling_crane"
	if model_id in ["ink_drop", "great_ink_drop"]:
		key = "ink_drops"
	var actor := Creature.new()
	add_child(actor)
	actor.setup(self, key, 1, _profiles[key], location, model_id)
	return actor


func test_all_models_take_local_hits_and_drop_physical_pieces() -> void:
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(Creature.CATALOG))
	t.eq(catalog.size(), 24, "19 creatures and bosses plus five additional forms")
	for entry: Dictionary in catalog:
		var key: String = entry.id
		var actor := _spawn(key, Vector3.UP * 4.0)
		var body := actor.torso
		var whole := int(entry.cell_count)
		t.eq(actor.kind, "creature", key + " uses the creature physics path")
		t.eq(body.alive_count, whole, key + " spawns with every authored cell")
		t.check(body.collision_layer == VoxelPart.LAYER_BODY and not body.boxes.is_empty(), key + " has a solid collider")
		t.check(actor.visual.get_child_count() >= entry.parts.size(), key + " has all of its mesh sections")
		await get_tree().physics_frame
		var contact := body.world_of(0)
		var report := actor.apply_hit(body, {"point": contact, "dir": Vector3.BACK, "impulse": 12.0, "school": "earth"})
		t.check(not body.alive[0] and report.dmg > 0.0, key + " lost the voxel struck by the blow")
		t.eq(body.alive_count, whole - int(report.dmg), key + " exact loss matches hit report")
		t.eq(body.alive_count, actor.visual.cell_count(), key + " drawing and physical body agree")
		t.check(actor.lost_fraction() > 0.0, key + " material loss is visible to the AI")
		var pieces := get_tree().get_nodes_in_group(Creature.CHIP_GROUP)
		t.check(not pieces.is_empty() and pieces.back() is RigidBody3D, key + " released a physical chip")
		await get_tree().physics_frame
		t.check(body.linear_velocity.z > 0.0, key + " impulse follows the strike")
		actor.collapse()
		t.check(not actor.alive and body.collision_layer == 0 and not actor.visual.visible, key + " collapsed")
		t.check(get_tree().get_nodes_in_group(Creature.CHIP_GROUP).size() <= Creature.PIECE_CAP, key + " debris cap")
		actor.queue_free()
		await get_tree().process_frame


func test_chapter_one_mass_and_persistent_tears() -> void:
	var actor := _spawn("ink_drop", Vector3.UP)
	t.check(is_equal_approx(actor.torso.mass, 1.2), "one unit of ink weighs 1.2 kg")
	actor.change_model("great_ink_drop")
	t.check(is_equal_approx(actor.torso.mass, 7.2), "six merged units preserve their combined mass")
	actor.free()
	actor = _spawn("foldling_crane", Vector3.UP)
	t.check(is_equal_approx(actor.torso.mass, 1.8), "the page and knot weigh 1.8 kg")
	var removed := actor.chip(actor.torso.world_of(0), Vector3.UP, 12.0, "fire")
	t.check(removed > 0, "the crane can be burnt")
	var loss := actor.lost_fraction()
	var speed := actor.torso.linear_velocity
	for shape in ["foldling_frog", "foldling_box", "foldling_sheet", "foldling_crane"]:
		actor.change_model(shape)
		t.eq(actor.torso.alive_count, 1200 - removed, shape + " keeps the same torn cells")
		t.eq(actor.torso.alive_count, actor.visual.cell_count(), shape + " shows the tear")
		t.check(is_equal_approx(actor.lost_fraction(), loss), shape + " preserved the original fraction of lost paper")
		t.check(actor.torso.linear_velocity.is_equal_approx(speed), shape + " preserved momentum")


func test_ground_contact_and_air_steering() -> void:
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 2.0, 20.0)
	collider.shape = box
	floor_body.position = Vector3.DOWN
	floor_body.add_child(collider)
	add_child(floor_body)
	var drop := _spawn("ink_drop", Vector3(0.0, 0.7, 0.0))
	var bird := _spawn("foldling_crane", Vector3(0.0, 0.7, 3.0))
	var dt := 1.0 / Engine.physics_ticks_per_second
	for step in Engine.physics_ticks_per_second:
		drop.seek(Vector3(4, 0, 0), 2.0, dt)
		drop.face(Vector3(4, 0, 0), dt)
		bird.seek(Vector3(4, 2, 3), 2.0, dt)
		await get_tree().physics_frame
	t.check(absf(drop.pos().y - drop.extent.y * 0.5) < 0.02, "ink rests on the floor")
	t.check(drop.pos().x > 0.9 and drop.torso.global_basis.z.x > 0.9, "the grounded body steers and turns toward its target")
	t.check(bird.pos().x > 1.0 and bird.pos().y > 1.0, "the flying body steers in three dimensions")
