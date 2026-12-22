extends MeshInstance3D
## An air drawing at the place of release, never a tracker. The flat
## ribbon faces its reader and uses screen-right, so there is no mirroring.
const LIFE := 1.0
var left := LIFE


static func show_stroke(court: Courtyard, teacher: Wizard, line: PackedVector2Array, school: String) -> void:
	if not is_instance_valid(teacher.f) or not is_instance_valid(teacher.f.torso):
		return
	var tag := "RivalLine%d" % teacher.slot
	var prev := court.get_node_or_null(tag)
	if prev != null:
		prev.hide()
		prev.name = "SpentLine%d" % prev.get_instance_id()
		prev.queue_free()
	var sign := new()
	sign.name = tag
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.mesh = ribbon(line, Caster.school_color(school))
	court.add_child(sign)
	sign.global_position = teacher.f.torso.global_position + Vector3.UP * 1.7


static func ribbon(line: PackedVector2Array, color: Color) -> ImmediateMesh:
	var mesh_line := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	var ink := color.lerp(Color.WHITE, 0.38)
	mesh_line.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
	var start := Vector2(line[0].x - 0.5, 0.5 - line[0].y)
	for width in [0.031, 0.015]:
		var a := start
		for i in range(1, line.size()):
			var b := Vector2(line[i].x - 0.5, 0.5 - line[i].y)
			if a.distance_squared_to(b) < 0.000001:
				continue
			var edge: Vector2 = a.direction_to(b).orthogonal() * width
			var extend: Vector2 = a.direction_to(b) * width * 0.5
			var tail := a - extend
			var tip := b + extend
			mesh_line.surface_set_color(Color(0.04,0.07,0.13,0.88) if width > 0.02 else ink)
			for p: Vector2 in [tail-edge, tail+edge, tip+edge, tail-edge, tip+edge, tip-edge]:
				mesh_line.surface_add_vertex(Vector3(p.x, p.y, 0.0))
			a = b
	mesh_line.surface_set_color(Color("ffce67"))
	for i in 4:
		for p: Vector2 in [start, start + Vector2.RIGHT.rotated(i*PI/2)*0.064,
				start + Vector2.RIGHT.rotated((i+1)*PI/2)*0.064]:
			mesh_line.surface_add_vertex(Vector3(p.x, p.y, 0.0))
	mesh_line.surface_end()
	return mesh_line


static func reward(court: Courtyard, school: String) -> void:
	if not is_instance_valid(court.hud):
		return
	var old := court.hud.get_node_or_null("CopiedGlyph") as Label
	if old != null:
		old.hide()
		old.name = "SpentGlyph%d" % old.get_instance_id()
		old.queue_free()
	var note := Label.new()
	note.name = "CopiedGlyph"
	note.text = Loc.t("Copied from a rival") + "    ·    " + Loc.t(school.capitalize())
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_override("font", HubFonts.face(true))
	note.add_theme_color_override("font_color", Caster.school_color(school).lerp(Color.WHITE,0.55))
	note.add_theme_color_override("font_outline_color", Color("111725"))
	note.add_theme_constant_override("outline_size", 5)
	court.hud.add_child(note)
	note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	note.position.y = court.get_viewport().get_visible_rect().size.y * 0.19
	var fade := note.create_tween()
	fade.tween_interval(1.65)
	fade.tween_property(note, "modulate:a", 0.0, 0.30)
	fade.tween_callback(note.queue_free)


func _process(dt: float) -> void:
	left -= dt
	transparency = 1.0 - clampf(left * 4.0, 0.0, 1.0)
	if left <= 0.0:
		queue_free()
