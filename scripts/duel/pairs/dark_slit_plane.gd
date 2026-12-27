extends RefCounted
## The opaque mesh and the sight test use the very same three axes.
## No collision object. A dart, a beam or a runner passes straight through.
var a := Vector3.ZERO
var b := Vector3.ZERO
var across := Vector3.UP
var width := 0.0
var skin := 0.0
var origin := Vector3.ZERO
var axes := Basis.IDENTITY
var extent := Vector3.ZERO
var body: MeshInstance3D
static var cloth: ShaderMaterial
const BLACK := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying vec3 panel;
void vertex() { panel = VERTEX; }
void fragment() {
	vec2 cell = floor(panel.xy * vec2(80.0, 24.0));
	float wave = 0.04 * sin(cell.x * 0.67 + cell.y * 0.3);
	float channel = abs(panel.y + wave + 0.05 * sin(10.0 * panel.x));
	float tooth = mod(cell.x + 3.0 * cell.y, 5.0);
	float fibre = step(0.375, channel) * step(2.0, tooth);
	float rim = step(0.462, abs(panel.y)) + 0.54 * step(0.472, abs(panel.x));
	vec3 ink = mix(vec3(0.002, 0.001, 0.005), vec3(0.021, 0.009, 0.034), channel * 1.7);
	ALBEDO = ink + vec3(0.065, 0.027, 0.109) * fibre + vec3(0.12, 0.072, 0.19) * rim;
}
"""


func set_line(c: Node, start: Vector3, end: Vector3, axis: Vector3, half_width: float) -> void:
	a = start
	b = end
	var line := a.direction_to(b)
	across = axis.slide(line).normalized()
	if across.is_zero_approx():
		across = line.cross(Vector3.RIGHT if absf(line.x) < 0.8 else Vector3.UP).normalized()
	axes = Basis(line, across, line.cross(across))
	origin = a.lerp(b, 0.5)
	width = half_width
	skin = float(c.cfg.skin_m)
	extent = Vector3(a.distance_to(b) * 0.5, width, skin)
	if DisplayServer.get_name() != "headless" and not is_instance_valid(body):
		if cloth == null:
			cloth = ShaderMaterial.new()
			cloth.shader = Shader.new()
			cloth.shader.code = BLACK
		body = MeshInstance3D.new()
		body.mesh = BoxMesh.new()
		body.material_override = cloth
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		c.add_child(body)
	fray(1.0)


func fray(k: float) -> void:
	extent.y = width * k
	extent.x = a.distance_to(b) * (0.33 + 0.17 * k)
	if is_instance_valid(body):
		body.visible = k > 0.01
		if body.visible:
			body.global_transform = Transform3D(axes * Basis.from_scale(extent * 2.0), origin)


func clear() -> void:
	if is_instance_valid(body):
		body.visible = false
		body.queue_free()


## Clip the segment against the local box, including a view straight
## down the cut. The extra margin is only for a light contact.
func crosses(eye: Vector3, mark: Vector3, pad := 0.0) -> bool:
	var inverse := axes.transposed()
	var start := inverse * (eye - origin)
	var delta := inverse * (mark - eye)
	var lo := 0.0
	var hi := 1.0
	for i in 3:
		var half: float = extent[i] + pad
		if absf(delta[i]) < 0.00001:
			if absf(start[i]) > half:
				return false
		else:
			var u := (-half - start[i]) / delta[i]
			var v := (half - start[i]) / delta[i]
			lo = maxf(lo, minf(u, v))
			hi = minf(hi, maxf(u, v))
			if lo > hi:
				return false
	return true
