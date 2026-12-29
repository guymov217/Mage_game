extends "res://scripts/duel/pairs/veil.gd"
## Use Rime's calm single envelope, local camera and retirement contract.
## Keep the centre reticle clear, below all cast marks and UI.
const LID := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float level = 0.0;
uniform float side = 1.0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 b = (floor(SCREEN_UV * vec2(144.0,81.0)) + 0.5) / vec2(144.0,81.0);
	float x = (b.x - 0.5) * side;
	float d = x - 0.012 - 0.018 * abs(sin(13.0*b.y)) - 0.013 * abs(sin(52.0*b.y));
	ALBEDO = mix(vec3(0.33,0.014,0.037), vec3(0.004,0.001,0.012), smoothstep(0.0,0.048,d));
	ALPHA = level * smoothstep(0.0,0.018,d);
}
"""
var sign_x := 1.0


func reveal(c: Node,f: Fighter,x: float,seconds: float,calm: bool) -> void:
	victim = f
	room = c.home.room
	cfg = Tuning.value("light.glare").duplicate()
	cfg.veil_rise_s = minf(float(cfg.veil_rise_s),seconds*0.21)
	sign_x = x
	span = seconds
	top = 0.68 if calm else 0.93
	layers = MagisterCam.caster_layer(f.slot)
	c.home.add_child(self)


func _ready() -> void:
	super()
	var material := material_override as ShaderMaterial
	material.shader.code = LID
	material.set_shader_parameter("side",sign_x)
