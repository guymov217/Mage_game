shader_type spatial;
// A ribbon of the book in the hand. Same cloth; the night is dark, so it carries a little light of its own.
render_mode cull_disabled, specular_disabled, shadows_disabled;
#include "res://art/shaders/book/silk.gdshaderinc"
uniform float unit = 0.00109;    // metres per page unit
uniform float glow = 0.5;
varying vec2 at;
varying float lean;

void vertex() {
	at = (UV * (cloth + 2.0 * pad) - vec2(pad, pad + cloth.y * 0.5));
	float bent;
	vec2 q = silk_place(at, bent);
	lean = bent;
	VERTEX = vec3(-q.x * unit, -q.y * unit, VERTEX.z - 0.012 * smoothstep(free_at - 6.0, free_at + 30.0, at.x - slide));
}

void fragment() {
	vec4 c = silk_here(at, lean, max(length(fwidth(at)) * 0.55, 0.02), 0.0);
	if (c.a < 0.5) { discard; }
	c.rgb = pow(max(c.rgb, vec3(0.0)), vec3(2.2));          // (the sums are sRGB, as on the page)
	ALBEDO = c.rgb * (1.0 - glow * 0.6);
	EMISSION = c.rgb * glow;
}
