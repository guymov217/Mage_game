shader_type spatial;
// A ribbon of the book in the hand: its cells are blocks (x 0 at the tail), bent as the cloth hangs.
render_mode specular_disabled, shadows_disabled, cull_disabled;
#include "res://art/shaders/book/silk_bend.gdshaderinc"
uniform float cell = 18.0;
uniform float metre = 0.00053;   // metres per page unit
uniform float own = 0.7;
varying float light;
varying vec3 nrm;

void vertex() {
	vec2 at = vec2(cloth.x - VERTEX.x * cell, -VERTEX.y * cell);
	float bent;
	vec2 q = silk_place(at, bent);
	light = silk_light(at.x - 0.01, bent, cell, 1.0);
	nrm = NORMAL;
	VERTEX = vec3(-q.x * metre, -q.y * metre, VERTEX.z * cell * metre - 0.012 * smoothstep(free_at - 6.0, free_at + 60.0, at.x - slide));
}

void fragment() {
	float face = abs(nrm.z) > 0.5 ? 1.0 : (nrm.y > 0.5 ? 0.75 : 0.45);
	vec3 c = pow(COLOR.rgb * light, vec3(2.2)) * face;
	ALBEDO = c * (1.0 - own * 0.6);
	EMISSION = c * own * (1.0 + 0.3 * lit);
	ROUGHNESS = 0.95;
}
