extends Node
## Exercise the real art with both seats present. The dummy renderer still
## builds the personalised face and hat. A display adds the fine body,
## smooth hands and the drawn wand, all checked against the same caster.
const Mirage := preload("res://scripts/duel/mirage_art.gd")
var t


func _geometry(n: Node) -> Resource:
	if n is MeshInstance3D:
		return (n as MeshInstance3D).mesh
	if n is MultiMeshInstance3D:
		return (n as MultiMeshInstance3D).multimesh
	return null


func _sources(w: Wizard) -> Array:
	var src := [w.f.head.fine.get("mi"), w.hat.mi]
	if DisplayServer.get_name() != "headless":
		w._update_wand()
		src.append(w.f.torso.fine.get("mi"))
		src.append(w.f.by_name.shinR.fine.get("mi"))
		src.append(w.hands.get("L"))
		src.append(w.hands.get("R"))
		src.append(w._tip_orb)
		t.check(w._wand_draw.get_child_count() > 0, "the held wand is drawn")
		src.append_array(w._wand_draw.get_children())
	return src


func _state(w: Wizard, sources: Array) -> Array:
	var state := [w.look.duplicate(true), w.f.parts.duplicate(), w.held_wand(),
		w.f.alive, w.f.torso.global_transform, w.f.head.draw_with.duplicate()]
	for n in sources:
		if not is_instance_valid(n):
			return []
		var g := n as GeometryInstance3D
		state.append([g.get_parent(), g.global_transform, g.material_override,
			g.layers, g.visible, g.transparency, _geometry(g), g.is_queued_for_deletion()])
		if g is MultiMeshInstance3D:
			var mm := (g as MultiMeshInstance3D).multimesh
			state.append([mm.mesh, mm.instance_count, mm.visible_instance_count])
			if DisplayServer.get_name() != "headless":
				state.append(mm.buffer.duplicate())
	return state


func _check_picture(m: Mirage, src: Array, delta: Vector3, other: Wizard) -> void:
	var children := m.find_children("*", "", true, false)
	var drawings := {}
	for child in children:
		t.check(child.get_class() in ["Node3D", "MeshInstance3D", "MultiMeshInstance3D", "OmniLight3D"]
			and child.get_script() == null, "only drawings, no body, controller or timer")
		var resource := _geometry(child)
		if resource != null and (child as VisualInstance3D).is_visible_in_tree():
			drawings[resource] = child
	t.check(not m.is_physics_processing() and not m.is_processing_input(),
		"the image takes neither a combat step nor player input")
	t.check(not drawings.has(other.hat.mi.multimesh)
		and not drawings.has(other.f.head.fine.mi.multimesh), "no pieces of the observer")
	for original: GeometryInstance3D in src:
		var twin := drawings.get(_geometry(original)) as GeometryInstance3D
		var label := String(original.get_parent().name) + "/" + String(original.name)
		if not t.check(twin != null and twin != original, "same caster mesh on a new node " + label):
			continue
		t.check(twin.layers != 0 and twin.material_override == original.material_override
			and twin.transparency == 0.0, "visible with original surface " + label)
		t.check(twin.global_transform.is_equal_approx(original.global_transform.translated(delta)),
			"identical pose, scale and handedness at the false target " + label)


func _summon(w: Wizard, observer: Wizard) -> void:
	var src := _sources(w)
	for g in src:
		if not t.check(is_instance_valid(g) and _geometry(g) != null, "real caster has the source drawing"):
			return
	var before := _state(w, src)
	var roster := Combat.current.fighters.duplicate()
	var point := w.f.torso.global_position + Vector3(0, 0, 1.35)
	var m := Mirage.new()
	add_child(m)
	m.place(w.f, point, 1.4)
	_check_picture(m, src, point - w.f.torso.global_position, observer)
	if DisplayServer.get_name()!="headless":
		t.check(is_instance_valid(m._light) and not m._light.shadow_enabled and m._light.light_color==w._tip_light.light_color
			and is_equal_approx(m._light.light_energy,w._tip_light.light_energy)
			and (m._light.global_position - point).is_equal_approx(w._tip_light.global_position-w.f.torso.global_position),
			"translated wand glow follows the summoner")
		var shin := w.f.by_name.shinR.fine.mi as MultiMeshInstance3D
		var saved: Variant = shin.get_instance_shader_parameter("foot_at")
		var pivot := Vector4(0.1,0.2,-1.0,0.04)
		shin.set_instance_shader_parameter("foot_at",pivot)
		m._pose()
		var sole := false
		for node in m.get_children():
			if _geometry(node)!=shin.multimesh:
				continue
			var delta := point-w.f.torso.global_position
			var at: Vector4 = node.get_instance_shader_parameter("foot_at")
			sole = at.is_equal_approx(pivot+Vector4(delta.x,delta.y,delta.z,0.0))
			shin.set_instance_shader_parameter("foot_at",Vector4.ZERO)
			m._pose()
			t.eq(node.get_instance_shader_parameter("foot_at"), Vector4.ZERO, "standing straight clears the foot correction")
		shin.set_instance_shader_parameter("foot_at",saved)
		t.check(sole,"ankle pivot follows the projection, not the original world position")
	var count := m.get_child_count()
	t.check(_state(w, src) == before, "placing the illusion leaves its living source intact")
	t.check(Combat.current.fighters == roster, "no extra registered fighter")

	# The torso advances while the player turns their head. Draw synchronously
	# so the test can compare the very same pose without a live physics tick.
	w.f.teleport(w.f.torso.global_position + Vector3(0.48, 0, 0.12))
	var pivot := w.f.head.global_position
	var turn := Basis(Vector3.UP, 0.33)
	w.f.head.draw_turn = Transform3D(turn, pivot - turn * pivot)
	for part: VoxelPart in w.f.parts:
		part.draw_now()
	w.held_wand().draw_now()
	w._update_wand()
	w._update_glow()
	var moving := _state(w, src)
	m.track(0.72)
	if DisplayServer.get_name() != "headless":
		m._pose() # normally frame_pre_draw
	_check_picture(m, src, point - w.f.torso.global_position, observer)
	t.eq(m.get_child_count(), count, "a new pose reuses its drawings")
	w.hat.mi.hide()
	m._pose()
	for n in m.get_children():
		if _geometry(n) == w.hat.mi.multimesh:
			t.check(not n.is_visible_in_tree(), "no stale hat when the caster loses it")
	w.hat.mi.show()
	m._pose()
	_check_picture(m, src, point - w.f.torso.global_position, observer)
	m.track(0.0)
	t.check(not m.is_visible_in_tree(), "the decoy disappears at the deadline")
	m.free()
	t.check(_state(w, src) == moving and Combat.current.fighters == roster,
		"tracking and dispelling preserve appearance, pose, anatomy, wand and combat registration")


func test_illusion_matches_its_own_caster_and_tracks_the_pose_at_a_fixed_anchor() -> void:
	var previous := Physique.forced
	var court := Node3D.new()
	add_child(court)
	Wizard.stage(court, true)
	var custom := LookData.default_look()
	custom.merge({"face":"old_long", "frame":"soft", "hat":"wide_brim",
		"skin":"s8", "robe":"deep_teal", "felt":"wine"}, true)
	var left := Vector3(-3, 0, 0)
	var right := Vector3(3, 0, 0)
	var a := Wizard.spawn(court, left, right, Color.WHITE, 0, "ice", "First", "adept", custom)
	var b := Wizard.spawn(court, right, left, Color("85413b"), 1, "fire", "Second", "adept")
	t.check(WizardLook.head_of(a) != WizardLook.head_of(b) and WizardLook.hat_of(a) != WizardLook.hat_of(b)
		and a.robe != b.robe, "two visibly different casters, including a maker look")
	_summon(a, b)
	_summon(b, a)
	court.queue_free()
	Physique.forced = previous
