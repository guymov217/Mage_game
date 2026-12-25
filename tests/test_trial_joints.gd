extends Node
## Exercise Jolt constraints in free flight, then check a frozen landing.
const Chapter := preload("res://scripts/creatures/chapter_ai.gd")
var t


func _spawn(model: String) -> Creature:
	var actor := Creature.new()
	add_child(actor)
	var key := "foldling_crane" if model.begins_with("foldling_") else model
	if model in ["ink_drop", "great_ink_drop"]:
		key = "ink_drops"
	var cfg := {"interval": 1.0, "mass": 3.0, "lift": 2.0, "windup": 0.4, "boss": false}
	actor.setup(self, key, 7, cfg, Vector3.UP * 2.0, model)
	return actor


func _step(actor: Creature) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	actor.age += dt
	actor.visual.animate(actor, dt)
	await get_tree().physics_frame


func _gap(part: VoxelPart) -> float:
	return part.to_global(part.ca).distance_to(part.parent_part.to_global(part.pa))


func test_foldling_hinges_drive_real_wings_and_change_on_refold() -> void:
	var actor := _spawn("foldling_crane")
	var wing: VoxelPart = actor.body_for("wing_r")
	var link := wing.joint
	t.check(link is HingeJoint3D and wing != actor.torso, "the paper wing has its own rigid body and hinge")
	var peak := 0.0
	var trough := 0.0
	var drift := 0.0
	for tick in Engine.physics_ticks_per_second:
		await _step(actor)
		var local := actor.torso.global_basis.inverse() * wing.global_basis
		var angle := local.get_euler().z
		peak = maxf(peak, angle)
		trough = minf(trough, angle)
		drift = maxf(drift, _gap(wing))
	t.check(peak - trough > 0.65, "wing beats in both directions under motor drive")
	t.check(drift < 0.03, "the wing's two physical pivot points stay together")
	var id: int = actor.visual._names.find("wing_r")
	var mesh: MeshInstance3D = actor.visual._parts[id]
	actor.visual.animate(actor, 1.0 / Engine.physics_ticks_per_second)
	t.check(mesh.global_basis.is_equal_approx(wing.global_basis), "the drawing follows the simulated wing")
	actor.change_model("foldling_frog")
	t.check(not is_instance_valid(link) and not is_instance_valid(wing), "refolding removes the previous joint and body")
	for leg in ["hind_l", "hind_r", "fore_l", "fore_r"]:
		t.check(actor.body_for(leg).joint is HingeJoint3D, "frog leg hinge " + leg)
	actor.change_model("foldling_sheet")
	t.eq(actor.parts.size(), 4, "four paper panels")
	await _step(actor)
	actor.change_model("foldling_box")
	t.eq(actor.parts.size(), 1, "the box is a solid rigid block")
	t.check(actor.find_children("*", "HingeJoint3D", true, false).is_empty(), "no old paper hinges remain")


func test_chain_is_jointed_on_both_sides_of_its_core() -> void:
	var actor := _spawn("rune_snake")
	t.eq(actor.parts.size(), 13, "ten stones, head, jaw, rattle")
	for tick in 48:
		await _step(actor)
	for part: VoxelPart in actor.parts:
		if part != actor.torso:
			t.check(part.joint is HingeJoint3D and _gap(part) < 0.03, "live stone joint " + part.part_name)
	actor.keep_only(["stone_water", "stone_fire", "head", "jaw"])
	t.eq(actor.parts.size(), 4, "split chain uses the surviving sections")
	for tick in 12:
		await _step(actor)
	for part: VoxelPart in actor.parts:
		if part != actor.torso:
			t.check(part.joint is HingeJoint3D and _gap(part) < 0.03, "retained section has a parent " + part.part_name)


func test_cloud_volume_scales_live_hinges_and_collision_boxes() -> void:
	var storm := _spawn("devouring_cloud")
	var vortex := storm.body_for("vortex") as Creature.Core
	var id: int = storm.visual._names.find("vortex")
	var mesh: MeshInstance3D = storm.visual._parts[id]
	var initial := {}
	for body: VoxelPart in storm.parts:
		var shape: CollisionShape3D = body.boxes[0]
		initial[body] = [body.half_ext, body.box_rest[0].get_center(), shape.shape.size]   # (where the bend starts from)
	for factor: float in [1.28, 0.88, 1.0, 0.88]:
		storm.memory.hungry = factor < 1.0
		storm.memory.charges = 4 if factor > 1.0 else 0
		for tick in 16:
			await _step(storm)
		storm.visual.animate(storm, 1.0 / Engine.physics_ticks_per_second)
		t.check(mesh.global_basis.get_scale().is_equal_approx(Vector3.ONE * factor), "the vortex follows storm size")
		var cell := Vector3(vortex.grid_key(0)) * float(storm.visual.voxel_m)
		var rendered: Vector3 = storm._frames()[id] * cell
		t.check(rendered.is_equal_approx(vortex.world_of(0)), "the same storm cell is rendered and struck")
		for body: VoxelPart in storm.parts:
			var shape: CollisionShape3D = body.boxes[0]
			var rest: Array = initial[body]
			t.check(body.half_ext.is_equal_approx(rest[0] * factor), "voxel bounds resize " + body.part_name)
			t.check(body.box_rest[0].get_center().is_equal_approx(rest[1] * factor), "box centers resize " + body.part_name)
			t.check(shape.shape.size.is_equal_approx(rest[2] * factor), "box sizes resize " + body.part_name)
			if body != storm.torso:
				t.check(_gap(body) < 0.01, "new pivot stays attached " + body.part_name)
		t.check(vortex.angular_velocity.length() > 0.1, "the vortex keeps spinning through a size change")
	storm.collapse()
	t.check(mesh.global_basis.get_scale().is_equal_approx(Vector3.ONE * 0.88), "starved remains retain their size")


func test_ink_volume_and_squash_survive_the_pose_pass() -> void:
	var ink := _spawn("great_ink_drop")
	Chapter.enter(ink)
	var full := ink.torso.half_ext
	var dt := 1.0 / Engine.physics_ticks_per_second
	ink.memory.state = "frozen"
	Chapter._ink_size(ink, 3)
	ink.visual.animate(ink, dt)
	var expected := pow(0.5, 1.0 / 3.0)
	t.check(ink.visual.scale.is_equal_approx(Vector3.ONE * expected), "three drops have half the six-drop volume")
	t.check(ink.torso.half_ext.is_equal_approx(full * expected), "the frozen ink collider follows its volume")
	Chapter._ink_size(ink, 6)
	ink.memory.state = "coil"
	ink.visual.animate(ink, dt)
	t.check(ink.torso.half_ext.is_equal_approx(full), "the merged ink restores its full size")
	t.check(ink.visual.scale.y < 1.0 and ink.visual.scale.x > 1.0, "the next hop compresses the ink")


func test_locked_foldlings_stop_beating_and_resume_when_free() -> void:
	var bird := _spawn("foldling_crane")
	var wing := bird.body_for("wing_r")
	for status in ["locked", "pinned", "crumpled", "fallen"]:
		for tick in 8:
			await _step(bird)
		if status == "fallen":
			bird.memory.fallen = true
		else:
			bird.memory[status] = bird.age + 1.0
		for tick in 4:
			await _step(bird)
		var pose := bird.torso.global_basis.inverse() * wing.global_basis
		for tick in 12:
			await _step(bird)
		var stopped := bird.torso.global_basis.inverse() * wing.global_basis
		t.check((pose.inverse() * stopped).get_rotation_quaternion().get_angle() < 0.02, status + " brakes the wing in place")
		bird.memory.erase(status)
		var swing := 0.0
		for tick in 25:
			await _step(bird)
			var live := bird.torso.global_basis.inverse() * wing.global_basis
			swing = maxf(swing, (stopped.inverse() * live).get_rotation_quaternion().get_angle())
		t.check(swing > 0.20, "wing beats again after " + status)


func test_frozen_crane_lands_without_launching_on_its_wings() -> void:
	var ground := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(8.0, 2.0, 8.0)
	collider.position = Vector3.DOWN
	collider.shape = floor_box
	ground.add_child(collider)
	add_child(ground)
	var bird := _spawn("foldling_crane")
	for tick in 16:
		await _step(bird)
	bird.memory.locked = bird.age + 3.0
	bird.torso.gravity_scale = 1.0
	var rebound := 0.0
	for tick in 2 * Engine.physics_ticks_per_second:
		await _step(bird)
		if tick >= Engine.physics_ticks_per_second:
			rebound = maxf(rebound, bird.pos().y)
	t.check(bird.pos().y > 0.0 and rebound < 0.75, "the frozen page stays near the ground after landing")


func test_first_cut_keeps_the_attached_end_even_when_it_is_smaller() -> void:
	var bird := _spawn("foldling_crane")
	var wing := bird.body_for("wing_l") as Creature.Core
	var original := wing.alive_count
	# One blade plane immediately outboard of the two shoulder layers.
	var shoulder_cells := 0
	for x in wing.fx:
		if x >= wing.grid.x - 2:
			shoulder_cells += 1
	var point := wing.to_global(Vector3(wing.half_ext.x - 2.5 * wing.vf, 0.5 * wing.vf, 4.0 * wing.vf))
	var hit := bird.apply_hit(wing, {"point": point, "type": "edge", "axis": Vector3.UP,
		"dir": Vector3.FORWARD, "impulse": 90.0})
	t.eq(wing.strikes, 1, "a single blade stroke")
	t.eq(wing.alive_count, shoulder_cells, "the joint keeps only the proximal stump")
	t.check(wing.joint is HingeJoint3D and not wing.severed, "the stump is still attached")
	t.eq(int(hit.dmg), original - shoulder_cells, "the outer wing separates with the cut")
	t.check(hit.removed.size() > 1, "disconnected material has its own physical piece")


func test_first_hit_through_the_whole_shoulder_releases_the_hinge() -> void:
	var bird := _spawn("foldling_crane")
	var wing := bird.body_for("wing_l") as Creature.Core
	var other := bird.body_for("wing_r")
	var hinge := wing.joint
	var point := wing.to_global(Vector3(wing.half_ext.x - 1.5 * wing.vf, 0.5 * wing.vf, 4.0 * wing.vf))
	var hit := bird.apply_hit(wing, {"point": point, "school": "fire", "dir": Vector3.FORWARD, "impulse": 90.0})
	t.eq(wing.strikes, 1, "the shoulder breaks on the very first hit")
	t.check(hit.severed.has(wing) and wing.severed and not is_instance_valid(hinge), "the unsupported wing comes off")
	t.check(not wing.def.has("ca") and wing.parent_part == null, "a released part has no stale joint anchor")
	t.check(wing.alive_count == 0 and wing.collision_layer == 0, "the missing wing cannot block a later strike")
	t.check(is_instance_valid(other.joint) and other.def.ca == other.ca, "the other wing keeps its own attachment")
