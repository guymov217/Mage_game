shader_type spatial;
// The academy ward (CLAUDE.md: the bound is a transparent barrier that shimmers when approached or hit, never an
// invisible wall) and the same lattice light where the academy opens a way: the arrival arch when you come, the duel
// arch when your duel is found (docs/style/hud_hub.md B2, B5). A diamond lattice in brass-parchment light (low chroma,
// never a school's colour), drifting slowly; seen only near `near_pos` (within `near_r` m) and when `strength` > 0.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 tint = vec3(0.95, 0.82, 0.58);
uniform vec3 near_pos = vec3(0.0, -1000.0, 0.0);
uniform float near_r = 3.0;
uniform float strength = 0.0;      // a flat amount over the whole surface (the arches)
uniform float flash = 0.0;         // a hit
uniform vec3 flash_pos = vec3(0.0, -1000.0, 0.0);
uniform float cell = 0.45;
uniform float gain = 0.55;          // the whole lattice's brightness (a light, never a wall of paint)

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = vec2(wpos.x + wpos.z, wpos.y) / cell;
	vec2 d = vec2(uv.x + uv.y, uv.x - uv.y) * 0.7071 + vec2(TIME * 0.05, TIME * 0.03);
	vec2 g = abs(fract(d) - 0.5);
	float line = 1.0 - smoothstep(0.012, 0.04, min(g.x, g.y));
	float node = 1.0 - smoothstep(0.0, 0.07, length(g - 0.5));
	float near = 1.0 - smoothstep(near_r * 0.3, near_r, distance(wpos, near_pos));
	float hit = flash * (1.0 - smoothstep(0.0, 2.5, distance(wpos, flash_pos)));
	float pulse = 0.75 + 0.25 * sin(TIME * 2.1 + wpos.y * 1.3);
	float a = clamp(max(max(near, strength), hit) * pulse, 0.0, 1.0);
	a *= smoothstep(2.0, 4.0, length(VERTEX));   // (a camera that stands behind it does not look through a grille)
	ALBEDO = tint * (line * 0.9 + node * 0.5 + 0.03) * a * gain;
}
