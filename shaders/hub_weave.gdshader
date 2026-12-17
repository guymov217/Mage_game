shader_type spatial;
// The academy's repair lattice (docs/style/hud_hub.md B5): a piece that is gone is woven back from brass-parchment
// lines (the academy ward's language, chroma kept low, never a school's colour) that fill in with the material.
// `fill` 0..1: 0 a faint lattice, 1 nearly solid parchment-stone.
render_mode unshaded, blend_mix, cull_back, depth_draw_always;

instance uniform float fill = 0.0;
uniform vec3 brass = vec3(0.86, 0.72, 0.46);
uniform vec3 stone = vec3(0.52, 0.5, 0.48);
uniform float cells = 8.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 g = abs(fract(wpos * cells) - 0.5);
	float line = 1.0 - smoothstep(0.03, 0.07, min(min(g.x, g.y), g.z));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 c = mix(brass * (1.2 + rim), stone, smoothstep(0.55, 1.0, fill));
	ALBEDO = c;
	ALPHA = clamp(line * (0.35 + 0.65 * fill) + smoothstep(0.4, 1.0, fill) * 0.9 + rim * 0.25 * fill, 0.0, 1.0);
}
