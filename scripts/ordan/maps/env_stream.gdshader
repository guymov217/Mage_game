shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
// The fountain's four thin streams (world-fixed ribbons made by courtyard_dressing.gd): a streak pattern scrolling down them,
// soft edges, grey-white, lit by the lamp (no glow).

uniform vec3 tint : source_color = vec3(0.42, 0.50, 0.54);
uniform float speed = 1.6;
uniform float opacity = 0.55;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	// UV.x across the ribbon (0..1), UV.y along it (0 at the lip, 1 where it lands).
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float lane = floor(UV.x * 6.0);
	float s = fract(UV.y * 3.0 - TIME * speed + hash(vec2(lane, 1.0)));
	float streak = 0.55 + 0.45 * smoothstep(0.0, 0.6, s) * (1.0 - smoothstep(0.6, 1.0, s));
	float a = smoothstep(0.0, 0.5, across) * streak * opacity * (0.75 + 0.25 * UV.y);
	ALBEDO = tint;
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
	ALPHA = a;
}
