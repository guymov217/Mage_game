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


func _check_cells(actor: Creature, count: int, why: String) -> void:
	var seen := {}
	var total := 0
	for part: Creature.Core in actor.parts:
		total += part.alive_count
		for i in part.alive.size():
			if part.alive[i]:
				var k := part.grid_key(i)
				if actor.visual.cells.has(k):
					seen[k] = true
	t.eq(total, count, why + " physical cell count")
	t.eq(seen.size(), count, why + " each physical cell is drawn exactly once")
	t.eq(actor.visual.cell_count(), count, why + " visible cell count")


func _check_remains(actor: Creature, count: int, key: String) -> void:
	actor.collapse()
	t.check(not actor.alive and actor.visual.is_visible_in_tree(), key + " leaves visible remains")
	t.check(actor.find_children("*", "Joint3D", true, false).is_empty(), key + " releases its joints")
	_check_cells(actor, count, key + " death")
	var largest: Creature.Core
	for part: Creature.Core in actor.parts:
		if part.alive_count == 0:
			continue
		if not largest or part.alive_count > largest.alive_count:
			largest = part
		t.check(not part.freeze and part.gravity_scale > 0.0, key + " remains are mobile")
		t.check(part.collision_layer != 0 and not part.boxes.is_empty(), key + " remains have collision")
	if not t.check(largest != null, key + " has surviving material"):
		return
	# Isolate gravity from any upward death impulse and let the fragments
	# turn for a few ticks. Read transforms after the physics process.
	largest.linear_velocity = Vector3.ZERO
	var height := largest.global_position.y
	for tick in 10:
		await get_tree().physics_frame
	await get_tree().process_frame
	t.check(largest.global_position.y < height, key + " the corpse falls")
	for i in actor.visual._names.size():
		var section: String = actor.visual._names[i]
		if not actor.active_part(section):
			continue
		var body: Creature.Core = actor.body_for(section)
		var mesh: MeshInstance3D = actor.visual._parts[i]
		var offset: Vector3 = actor.visual._rest[i] - actor.centers[body.primary]
		t.check(mesh.is_visible_in_tree() and mesh.global_transform.is_equal_approx(body.global_transform.translated_local(offset)), key + " remains follow " + section)
	var index := largest.alive.find(1)
	var hit := actor.apply_hit(largest, {"point": largest.world_of(index), "dir": Vector3.LEFT, "impulse": 2.0})
	t.check(hit.dmg > 0 and not largest.alive[index], key + " corpse can take another hit")
	_check_cells(actor, count - int(hit.dmg), key + " second strike")


func _exercise_rig(actor: Creature, key: String) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	for tick in 10:
		actor.age += dt
		actor.visual.animate(actor, dt)
		await get_tree().physics_frame
	for part: VoxelPart in actor.parts:
		if part == actor.torso:
			continue
		if t.check(part.joint is HingeJoint3D and part.parent_part != null, key + " has a live hinge for " + part.part_name):
			var gap := part.to_global(part.ca).distance_to(part.parent_part.to_global(part.pa))
			t.check(gap < 0.035, key + " keeps its pivot attached " + part.part_name + " gap " + str(gap))


func test_all_models_take_local_hits_and_drop_physical_pieces() -> void:
	var catalog: Array = JSON.parse_string(FileAccess.get_file_as_string(Creature.CATALOG))
	t.eq(catalog.size(), 24, "19 creatures and bosses plus five additional forms")
	for entry: Dictionary in catalog:
		var key: String = entry.id
		var actor := _spawn(key, Vector3.UP * 4.0)
		var whole := int(entry.cell_count)
		t.eq(actor.kind, "creature", key + " uses the creature physics path")
		_check_cells(actor, whole, key + " spawn")
		for part: VoxelPart in actor.parts:
			t.check(part.collision_layer == VoxelPart.LAYER_BODY and not part.boxes.is_empty(), key + " has solid colliders")
		t.check(actor.visual.get_child_count() >= entry.parts.size(), key + " has all of its mesh sections")
		await _exercise_rig(actor, key)
		var body := actor.torso
		var contact := body.world_of(0)
		var report := actor.apply_hit(body, {"point": contact, "dir": Vector3.BACK, "impulse": 12.0, "school": "earth"})
		t.check(not body.alive[0] and report.dmg > 0.0, key + " lost the voxel struck by the blow")
		var kept := whole - int(report.dmg)
		_check_cells(actor, kept, key + " first strike")
		t.check(actor.lost_fraction() > 0.0, key + " material loss is visible to the AI")
		var pieces := get_tree().get_nodes_in_group(Creature.CHIP_GROUP)
		t.check(not pieces.is_empty() and pieces.back() is Chunk and pieces.back().boxes > 0, key + " released a physical chunk")
		await get_tree().physics_frame
		t.check(body.linear_velocity.z > 0.0, key + " impulse follows the strike")
		await _check_remains(actor, kept, key)
		pieces = get_tree().get_nodes_in_group(Creature.CHIP_GROUP)
		t.check(pieces.size() <= Creature.PIECE_CAP, key + " debris cap")
		for piece in pieces:
			piece.queue_free()
		actor.queue_free()
		await get_tree().process_frame


func test_creature_chip_keeps_its_tint_without_a_second_body_mesh() -> void:
	var actor := _spawn("mana_leech", Vector3.UP)
	var body := actor.torso
	var count := int(actor.visual.cell_count())
	t.check(not body._boxes(), "the creature uses its model, with no box instances to recolour")
	HitChips._colour(body, [0], {"tint": "char", "tint_k": 1.0})
	var chips := body.remove_voxels([0], false)
	if t.eq(chips.size(), 1, "one cell came off the leech"):
		t.check((chips[0].color as Color).is_equal_approx(Fire.CHAR), "the piece kept its charred colour")
	_check_cells(actor, count - 1, "a charred chip")


func test_chapter_one_mass_and_persistent_tears() -> void:
	var actor := _spawn("ink_drop", Vector3.UP)
	t.check(is_equal_approx(actor.total_mass(), 1.2), "one unit of ink weighs 1.2 kg")
	actor.change_model("great_ink_drop")
	t.check(is_equal_approx(actor.total_mass(), 7.2), "six merged units preserve their combined mass")
	actor.free()
	actor = _spawn("foldling_crane", Vector3.UP)
	t.check(is_equal_approx(actor.total_mass(), 1.8), "the page and knot weigh 1.8 kg")
	var removed := actor.chip(actor.torso.world_of(0), Vector3.UP, 12.0, "fire")
	t.check(removed > 0, "the crane can be burnt")
	var loss := actor.lost_fraction()
	var speed := actor.torso.linear_velocity
	for shape in ["foldling_frog", "foldling_box", "foldling_sheet", "foldling_crane"]:
		actor.change_model(shape)
		_check_cells(actor, 1200 - removed, shape + " keeps torn cells")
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
	# Reuse the same torso on the ground. No previous hinge may constrain
	# the next fold, even while its legs make contact with the floor.
	bird.set_pose(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.24, 3.0)))
	bird.torso.angular_velocity = Vector3.ZERO
	bird.torso.linear_velocity = Vector3.ZERO
	for shape in ["foldling_frog", "foldling_box", "foldling_crane"]:
		bird.change_model(shape)
		for step in 24:
			bird.seek(Vector3.ZERO, 0.0, dt)
			bird.age += dt
			bird.visual.animate(bird, dt)
			await get_tree().physics_frame
		t.eq(bird.find_children("*", "HingeJoint3D", true, false).size(), bird.parts.size() - 1, shape + " has no stale hinges")
		t.check(bird.pos().is_finite() and bird.pos().y > 0.0, shape + " stays above the floor")
		await _exercise_rig(bird, shape)
