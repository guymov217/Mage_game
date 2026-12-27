extends MeshInstance3D
## A few broad drips from the hat brim. The crosshair and the drawing
## on the HUD remain readable. Reduced motion holds the rim still.
const FILM := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float reach = 0.0;
uniform float density = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 cell = floor(SCREEN_UV * vec2(128.0, 72.0));
	vec2 uv = (cell + 0.5) / vec2(128.0, 72.0);
	float rim = smoothstep(0.08, 0.57, length((uv - 0.5) * vec2(1.4,1.0)));
	float runs = pow(abs(sin(uv.x * 33.0 + 1.3)), 7.0) * 0.26;
	float rim_y = 0.11 + 0.06 * sin(19.0 * uv.x) + runs * reach;
	float wet = 1.0 - smoothstep(rim_y, rim_y + 0.016, uv.y);
	float lip = 1.0 - smoothstep(0.0, 0.016, abs(uv.y - rim_y));
	ALBEDO = mix(vec3(0.005, 0.003, 0.017), vec3(0.11, 0.24, 0.32), lip);
	ALPHA = density * max(rim,wet);
}
"""
var t := 0.0
var duration := 1.0
var limit := 0.5
var still := false


static func attach(c: Node, span: float) -> MeshInstance3D:
	var film: MeshInstance3D = load("res://scripts/duel/pairs/ink_visor.gd").new()
	film.duration = span
	film.still = is_instance_valid(c.court.hud) and c.court.hud.reduce_motion
	film.limit = float(c.cfg.veil_calm_top if film.still else c.cfg.veil_top)
	c.add_child(film)
	return film


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mesh = q
	custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = FILM
	m.render_priority = -20
	material_override = m


func _physics_process(dt: float) -> void:
	t += dt
	var u := clampf(t / duration, 0.0, 1.0)
	var m := material_override as ShaderMaterial
	m.set_shader_parameter("reach", 0.55 if still else smoothstep(0.0, 0.7, u))
	m.set_shader_parameter("density", limit * smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.7, 1.0, u)))
	if u >= 1.0:
		queue_free()
