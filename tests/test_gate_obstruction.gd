extends "res://tests/duel_a_kit.gd"
## Keep the paid gesture, aim, cost, warning and contacts of the actual
## local game. Only the obstacle geometry is supplied by this fixture.
const Kit := preload("res://tests/duel_c_kit.gd")
const Probe := preload("res://tests/test_gate_beast.gd")
const Trial := preload("res://scripts/duel/school_bolt.gd")
const Scar := preload("res://scripts/duel/gate_scar.gd")


func _panel(m: DuelMatch, at: Vector3, layer := VoxelPart.LAYER_WORLD) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(3.0, 2.8, 0.18)
	collider.shape = slab
	body.add_child(collider)
	body.collision_layer = layer
	m.court.add_child(body)
	body.global_position = at


func test_rear_wall_breaks_the_gate_before_release_or_during_warning() -> void:
	var scene := Probe.new()
	scene.t = t
	add_child(scene)
	for early in [true, false]:
		var m := await scene._room()
		var lab: Trial = m.court.get_node("PartyMagic").lab
		var hits := scene._hits(m)
		var cs: Caster = m.casters[0]
		if await scene._draw(m, ["two_bars", "claws"]):
			var aim := m.wizard(1).f.torso.global_position
			var wall := aim + Vector3.FORWARD * 1.22
			if early:
				_panel(m, wall)
				await Kit.steps(self, 2)
			t.check(cs.fire({"point":aim}), "real hunter release")
			var b := lab.beast
			if t.check(is_instance_valid(b), "paid beast handler"):
				var serial: int = b.fired.cast
				if not early:
					t.check(b.stage == "warn" and not b.last.has("scar"), "clear exit warns as usual")
					_panel(m, wall)
					await Kit.steps(self, 12)
					t.check(b.stage == "warn" and not b.last.has("scar"), "no early cancellation")
					await Kit.steps(self, 110)
				t.check(b.stage.is_empty() and b.last.result == "wall", "immediate end on the existing wall check")
				var stamp: Dictionary = b.last.get("scar", {})
				if t.check(not stamp.is_empty(), "blocked exit leaves a visible wall stamp"):
					var at: Vector3 = stamp.at
					t.check(absf(at.z - wall.z - 0.09) < 0.012 and stamp.normal.dot(Vector3.BACK) > 0.99,
						"caster-facing wall plane, never the planned exit behind it")
					t.check(Geometry3D.get_closest_point_to_segment(at, b.mark, b.gate).distance_to(at) < 0.012,
						"contact at the exact crossing")
				lab.launch(cs.last_event)
				await Kit.steps(self, 125)
				t.check(b.fired.cast == serial and b.last.get("scar", {}) == stamp, "replay cannot replace the paid cue")
				t.check(b.attempts == 0 and b.bite == null and not b.solid.blade_walls.has(b)
					and lab.last_body == null and hits.is_empty(), "no body, hit, interceptor or extra bite")
		await Kit.close(self, m)
	scene.queue_free()


func test_no_wall_stamp_for_hidden_target_or_nonwall_blocker() -> void:
	var scene := Probe.new()
	scene.t = t
	add_child(scene)
	for hidden in [true, false]:
		var m := await scene._room()
		var b := await scene._summon(m, false)
		if b != null:
			if hidden:
				_panel(m, b.mark + Vector3.FORWARD * 1.22)
				_panel(m, b.mark + Vector3.BACK * 1.7)
			else:
				_panel(m, b.gate, VoxelPart.LAYER_BODY)
			await Kit.steps(self, 132)
			t.check(b.stage.is_empty() and b.last.result == "wall" and b.attempts == 0, "closed gate")
			t.check(not b.last.has("scar"), "neither cover nor a body can disclose a target")
		await Kit.close(self, m)
	scene.queue_free()


func test_one_fading_world_mesh_has_no_collision_or_through_wall_pass() -> void:
	var fx := Scar.new()
	add_child(fx)
	var at := Vector3(6, 1.2, -2.6)
	var face := Vector3.BACK.rotated(Vector3.UP, 0.45)
	fx.begin(at, face)
	fx._process(0.17)
	t.check(fx.pen.get_surface_count() == 1 and fx.get_child_count() == 0, "single mesh, no child collider")
	var mat := fx.material_override as StandardMaterial3D
	t.check(mat != null and not mat.no_depth_test and mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA,
		"regular depth testing and vertex fade")
	t.check(fx.front.dot(face) > 0.99 and fx.root.distance_to(at) < 0.03 and fx.alpha > 0.9, "wall orientation and reveal")
	fx._process(0.50)
	t.check(fx.alpha < 0.6 and fx.alpha > 0.0 and fx.pen.get_surface_count() == 1, "chips fade in one surface")
	fx._process(0.3)
	t.check(fx.is_queued_for_deletion(), "short lifetime independent of the ended spell")
