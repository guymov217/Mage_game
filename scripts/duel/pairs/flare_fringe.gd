extends "res://scripts/duel/pairs/rolling_veil.gd"
## A low, fixed glow on the outer edges of the affected player's layer.
## The hotter light sits below the casting hand and falls away towards
## the centre. The heat cue is separate from the brief facing flash.
const LIT := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float amount = 0.0;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec2 uv = (floor(SCREEN_UV * vec2(94.0, 54.0)) + 0.5) / vec2(94.0, 54.0);
	float x = abs(uv.x - 0.5) * 2.0;
	float edge = x + 0.24 * uv.y + 0.036 * sin(uv.y * 32.0 + x * 18.0);
	float wick = smoothstep(0.89, 1.24, edge);
	ALBEDO = mix(vec3(0.89, 0.24, 0.037), vec3(1.0, 0.84, 0.45), wick);
	ALPHA = amount * wick;
}
"""


func setup(slot: int, calm: bool) -> void:
	super(slot, calm)
	effect.shader.code = LIT
	strength = 0.11 if calm else 0.22
