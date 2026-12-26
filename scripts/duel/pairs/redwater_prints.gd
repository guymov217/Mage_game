extends MultiMeshInstance3D
## A shallow tread with an arch on the inside of each foot. Transparent
## smoke may write depth, so draw the lit print last, but only after a ray
## against real stone, rubble and cover. The trail reveals no body pose.
const UP := Vector3.UP
const LOOK := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.33;
	ALPHA = COLOR.a;
}
"""
const SHOE := [Vector2(0, 0.131), Vector2(-0.058, 0.088), Vector2(0, 0.083), Vector2(0.058, 0.071),
	Vector2(0.027, 0.021), Vector2(0.042, -0.042), Vector2(-0.032, -0.098), Vector2(0.03, -0.098)]
const PAD := [Vector2(-0.09, 0.105), Vector2(0, 0.14), Vector2(0.09, 0.105),
	Vector2(-0.046, 0.005), Vector2(0.046, 0.005), Vector2(0, -0.071)]
var cast: Node3D


func _ready() -> void:
	cast = get_parent()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = LOOK
	m.render_priority = 84
	material_override = m
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.use_colors = true
	pieces.mesh = BoxMesh.new()
	pieces.instance_count = int(cast.cfg.prints_max) * SHOE.size()
	pieces.visible_instance_count = 0
	multimesh = pieces


static func clear(c: Node3D, eye: Vector3, at: Vector3) -> bool:
	return c.sees(eye, at + UP * 0.045)


func _physics_process(_dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if not is_instance_valid(eye):
		multimesh.visible_instance_count = 0
		return
	var n := 0
	for s: Dictionary in cast.pool.prints:
		if not eye.is_position_in_frustum(s.at) or not clear(cast, eye.global_position, s.at):
			continue
		var remaining := 1.0 - (float(cast.age) - float(s.born)) / float(cast.cfg.print_s)
		var dir: Vector3 = s.way
		var across := dir.cross(UP).normalized()
		var mirror := 1.0 if s.side % 2 else -1.0
		var size := 0.082 if s.beast else 0.065
		var basis_ := Basis(across * size, UP * 0.012, -dir * size)
		var ink := Color(1.0, 0.068, 0.113, clampf(remaining * 3.4, 0.0, 0.91))
		for pt: Vector2 in (PAD if s.beast else SHOE):
			var p: Vector3 = s.at + UP * 0.027 + dir * pt.y + across * (pt.x * mirror)
			multimesh.set_instance_transform(n, Transform3D(basis_, p))
			multimesh.set_instance_color(n, ink)
			n += 1
	multimesh.visible_instance_count = n
