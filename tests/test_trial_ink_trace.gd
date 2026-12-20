extends Node

var t


func test_active_ink_is_a_world_deposit_that_washes_off() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true)
	await get_tree().physics_frame
	var view := CreatureDirector.Presentation.new()
	view.d = d
	var input := d.yard.caster
	input.begin(input.wand_hand())
	input.pen_to(input.stroke.crosshair + Vector2(140, 0))
	input.pen_to(input.stroke.crosshair + Vector2(140, 90))
	var trace := input.trace
	var samples := trace.pts.duplicate()
	var core := trace.core.mesh
	var uv: PackedVector2Array = core.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	t.check(is_equal_approx(uv[-1].x, 230.0 * trace.m_per_px), "UVs measure both legs of the path in metres")
	d.disrupt("ink", 5.0, 0.1)
	view._show_ink()
	var deposit: ShaderMaterial = trace._core_mat.next_pass
	if not t.check(deposit != null, "ink paints a dark pass even on bright backgrounds"):
		view.free()
		return
	t.eq(deposit.get_shader_parameter("pigment"), Color("10142c"), "ink uses the design palette")
	for pass_mat: ShaderMaterial in [deposit, trace._core_mat, trace._halo_mat]:
		t.check(Vector3(0.12, 0.04, 0.08).is_equal_approx(pass_mat.get_shader_parameter("ink_blot")), "same spacing and lengths in all passes")
	var drip := d.get_child(-1) as MeshInstance3D
	if t.check(drip != null, "a bead falls from the wand"):
		var top: float = drip.global_position.y + drip.mesh.size.y * 0.5
		t.check(top <= d.hand().y - Tuning.f("wizard.wand_orb_radius_m") + 0.0001, "the full mana orb remains readable")
	var n := d.get_child_count()
	d.clock += 0.39
	view._show_ink()
	t.eq(d.get_child_count(), n, "no early drip")
	d.clock += 0.02
	view._show_ink()
	t.eq(d.get_child_count(), n + 1, "second drip after 0.4 seconds")
	d.clock += 2.09
	view._show_ink()
	t.check(Vector3(0.12, 0.02, 0.04).is_equal_approx(deposit.get_shader_parameter("ink_blot")), "blots shrink without sliding")
	t.check(trace.pts == samples and trace.core.mesh == core, "the stroke and geometry are untouched")
	d.disrupt("ink", 0.0)
	view._show_ink()
	t.check(trace._core_mat.next_pass == null and trace._halo_mat.get_shader_parameter("ink_blot") == Vector3.ZERO, "washing restores all light immediately")
	view.free()
	Physique.forced = ""
