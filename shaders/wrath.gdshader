shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// The Wrath of Mars (scripts/game/wrath.gd): the gold inlay of the temple's floor taking fire. UV.x runs along a line (0 at its start, 1 at its end),
// UV.y across it from -1 to 1. `heat` 0..1 is how far the gold has glowed (the warning) and then burned; `burning` is 1 while the fire is
// up: tongues of flame run along the line, brighter in the middle, and thin to the edges.

uniform float heat = 0.0;
uniform float burning = 0.0;
uniform float length_m = 12.0;
uniform vec3 gold : source_color = vec3(1.0, 0.72, 0.28);
uniform vec3 fire : source_color = vec3(1.0, 0.38, 0.08);
uniform vec3 white : source_color = vec3(1.0, 0.92, 0.7);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float across = 1.0 - abs(UV.y);
	float edge = smoothstep(0.0, 0.55, across);
	float along = UV.x * length_m;
	// The warning: the gold glows, a pulse running out along it.
	float pulse = 0.5 + 0.5 * sin(along * 1.6 - TIME * 9.0);
	float warn = heat * (1.0 - burning) * (0.55 + 0.45 * pulse);
	// The fire: flames licking up and running along, flickering.
	float n = vnoise(vec2(along * 2.2 - TIME * 5.0, UV.y * 2.5)) * 0.65 + vnoise(vec2(along * 5.5 - TIME * 9.0, UV.y * 5.0 + 3.0)) * 0.35;
	float flame = burning * smoothstep(0.15, 0.85, n + across * 0.55);
	vec3 col = gold * warn * 1.2 + mix(fire, white, smoothstep(0.55, 1.0, n * across + 0.2)) * flame * 2.4;
	float a = (warn + flame) * edge;
	ALBEDO = col * edge;
	ALPHA = clamp(a, 0.0, 1.0);
}
