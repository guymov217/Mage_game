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
	trace._process(0.0)   # Render the two pen motions together.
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


func test_ink_survives_a_faded_line_and_transfers_to_the_next_stroke() -> void:
	var d := CreatureDirector.open(self, CreatureDirector.index_of("ink_drops"), true)
	await get_tree().physics_frame
	var view := CreatureDirector.Presentation.new()
	view.d = d
	var input := d.yard.caster
	input.begin(input.wand_hand())
	input.pen_to(input.stroke.crosshair + Vector2(106, 0))
	var trail := input.trace
	input.cancel()
	d.disrupt("ink", 5.0, 0.1)
	trail.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	t.check(not is_instance_valid(trail) and input.last_trace == null, "a freed trace is no longer exposed")
	view._show_ink()
	t.check(view._ink_left > 0.0 and view._next_drip > d.clock, "the wand continues to drip between strokes")
	input.begin(input.wand_hand())
	input.pen_to(input.stroke.crosshair + Vector2(120, 34))
	input.trace._process(0.0)
	view._show_ink()
	t.check(input.last_trace == input.trace and input.trace._core_mat.next_pass != null, "the new stroke catches the remaining ink")
	input.cancel()
	view.free()
	Physique.forced = ""


func test_fast_pen_batches_keep_every_vertex_and_final_colour() -> void:
	var tr := WandTrace.new()
	add_child(tr)
	tr.part_colors = [Color.WHITE]
	tr.part_ends = [Color.TRANSPARENT]
	tr._build_nodes()
	tr.add_point(tr.crosshair)
	tr.add_point(tr.crosshair + Vector2(2, 0))
	tr._process(0.0)
	var old := tr.core.mesh
	for i in range(2, 256):
		tr.add_point(tr.crosshair + Vector2(i * 2, i % 2))
	tr.set_part_color(0, Color.RED)
	tr.release()
	t.check(old == tr.core.mesh, "the mouse batch and release have not uploaded intermediate meshes")
	t.eq(tr.pts.size(), 256, "all samples immediately available")
	tr._process(0.0)
	for mesh in [tr.core.mesh, tr.halo.mesh]:
		var a: Array = mesh.surface_get_arrays(0)
		t.eq(a[Mesh.ARRAY_VERTEX].size(), 512, "two ribbon vertices per point")
		t.eq(a[Mesh.ARRAY_COLOR][-1], Color.RED, "final colour survives release before render")
	t.check(tr.sparks.position.is_equal_approx(tr.local_of(tr.pts[-1])), "sparks followed the last point")
	var final := tr.core.mesh
	tr._process(0.01)
	t.check(final == tr.core.mesh, "fading the line does not rebuild geometry")
	tr.queue_free()
