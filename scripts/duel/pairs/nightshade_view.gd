extends MeshInstance3D
## One shrinking aperture. Radius is measured in screen half-heights
## for both the soft edge worn by the player and the rival's vision.
const KEY := &"ord_nightshade"
const MATERIAL := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float radius = 2.7;
uniform float strength = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 p = (SCREEN_UV-vec2(0.5))*vec2(VIEWPORT_SIZE.x/VIEWPORT_SIZE.y,1.0)*2.0;
	float d = length(p);
	ALBEDO = mix(vec3(0.034,0.011,0.051),vec3(0.006,0.004,0.013),smoothstep(radius,radius+0.49,d));
	ALPHA = strength * smoothstep(radius-0.045,radius+0.23,d);
}
"""


static func in_frame(cam: MagisterCam,p: Vector3) -> bool:
	if not is_instance_valid(cam.wizard) or not is_instance_valid(cam.wizard.f) or not cam.wizard.f.has_meta(KEY):
		return true
	var q: Dictionary = cam.wizard.f.get_meta(KEY)
	return contains(q,cam.get_viewport().get_visible_rect().size,cam.unproject_position(p))


static func contains(q: Dictionary,screen: Vector2,point: Vector2) -> bool:
	if screen.y<1.0:
		return true
	return point.distance_to(screen*0.5)<=screen.y*0.5*float(q.radius)


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	custom_aabb = AABB(Vector3.ONE * -1000.0,Vector3.ONE * 2000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader_mat := ShaderMaterial.new()
	shader_mat.shader = Shader.new()
	shader_mat.shader.code = MATERIAL
	shader_mat.render_priority = -20
	material_override = shader_mat


func close_ring(radius: float,strength: float) -> void:
	(material_override as ShaderMaterial).set_shader_parameter("radius",radius)
	(material_override as ShaderMaterial).set_shader_parameter("strength",strength)
