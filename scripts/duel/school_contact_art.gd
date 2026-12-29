extends MultiMeshInstance3D
## One draw batch. Raised ribs and flying chips follow the exact clipped
## segments of an academy field. The answer flies from the actual contact.
const Palette := preload("res://scripts/ordan/vfx/school_palette.gd").PALETTE
const U := Vector3.UP
const CAP := 104
var primary := Color.WHITE
var reply := Color.WHITE
var pale := Color.WHITE
var reduced := false
var parts := []
var width := 0.0
var used := 0
var duration := 0.0
var age := 0.0
var heading := Vector3.FORWARD
var previous := -100


func _setup(court: Courtyard, a: String, b: String) -> void:
	primary = Color(Palette[a][0])
	reply = Color(Palette[b][0])
	pale = Color(Palette[b][1])
	reduced = is_instance_valid(court.hud) and court.hud.reduce_motion
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = CAP
	mm.visible_instance_count = 0
	multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	material_override = mat


func _stone(p: Vector3, frame: Basis, ext: Vector3, tint: Color) -> void:
	if used >= CAP:
		return
	multimesh.set_instance_transform(used, Transform3D(frame * Basis.from_scale(ext), p))
	multimesh.set_instance_color(used, tint)
	used += 1


func mark(court: Courtyard, a: String, b: String, segments: Array, w: float) -> void:
	set_process(false)
	_setup(court, a, b)
	parts = segments
	width = w


func field_frame(progress: float, decay: float) -> void:
	if decay >= 1.0:
		visible = false
		return
	var t := clampf(progress, 0.0, 1.0)
	var end := maxf(decay, 0.0)
	var index := roundi((t + end) * 14.0)
	if previous == index:
		return
	previous = index
	used = 0
	for piece: Array in parts:
		var start: Vector3 = piece[0]
		var finish: Vector3 = piece[1]
		var d := start.direction_to(finish)
		var side := d.cross(U)
		var frame := Basis(side, U, -d)
		var len_m := start.distance_to(finish)
		var sections := clampi(ceili(len_m / 0.19), 2, 7)
		var span := len_m / sections
		var mid := (start + finish) * 0.5
		var core := primary.darkened(0.47)
		var k := 1.0 - end
		for edge: float in [-1.0, 1.0]:
			var border := mid + side * width * edge + U * 0.035
			_stone(border, frame, Vector3(0.064, 0.043, len_m), core)
			_stone(border + U * 0.026, frame, Vector3(0.026, 0.015, len_m), primary.lerp(pale, t * 0.45))
		for i in sections:
			var u := (float(i) + 0.5) / sections
			var p := start.lerp(finish, u)
			var alternating := 1.0 if i % 2 == 0 else -1.0
			var surge := 0.0 if reduced else sin(PI * end) * (0.44 + 0.2 * alternating)
			var height := (0.055 + 0.10 * t + surge) * k
			_stone(p + U * (0.04 + height * 0.5), frame, Vector3(0.17, height, span * 0.73), primary)
			var glint := pale if u < t else reply
			var gem := p + U * (0.066 + height) + side * (alternating * width * 0.32)
			_stone(gem, frame * Basis(Vector3.FORWARD, PI * 0.25), Vector3.ONE * 0.085 * k, glint)
		# End caps show the reach of each branch.
		for p: Vector3 in [start, finish]:
			_stone(p + U * 0.03, frame, Vector3(width * 1.46, 0.036, width * 1.46), core)
			_stone(p + U * 0.055, frame * Basis(U, PI * 0.25), Vector3(width, 0.036, width), reply)
	multimesh.visible_instance_count = used


static func answer(court: Courtyard, at: Vector3, id: String, vector: Vector3, delay: float):
	if DisplayServer.get_name() == "headless" or vector.is_zero_approx():
		return null
	var notice := new()
	court.add_child(notice)
	notice.global_position = at
	notice._setup(court, id, id)
	notice.heading = vector.normalized()
	notice.duration = delay
	notice._render()
	return notice


func _process(dt: float) -> void:
	age += dt
	if age >= duration:
		queue_free()
	else:
		_render()


func _render() -> void:
	var t := clampf(age / duration, 0.0, 1.0)
	var tick := int(t * 7.0)
	if previous == tick:
		return
	previous = tick
	used = 0
	var frame := Basis.looking_at(heading, U if absf(heading.y) < 0.94 else Vector3.RIGHT)
	var run := 0.0 if reduced else 0.26 * t
	for j in 3:
		var tip := heading * (0.39 + run + 0.11 * j)
		for side: float in [-1.0, 1.0]:
			var wing := frame * Basis(U, side * PI * 0.26)
			_stone(tip + wing.z * 0.073, wing, Vector3(0.042, 0.04, 0.17), pale if j == 2 else reply)
	multimesh.visible_instance_count = used
