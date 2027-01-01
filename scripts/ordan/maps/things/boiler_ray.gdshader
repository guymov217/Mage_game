shader_type spatial;
// kind 0: moonlight that falls through the hole (an open cone, soft at its sides). 1: soot on the floor.
// 2: the glint of it, far up. 3: the round of night sky in the hole. 4: its shadow as it comes back.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform int kind = 0;
uniform float power = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (kind == 0) {
		float side = abs(dot(normalize(NORMAL), normalize(VIEW)));
		ALBEDO = vec3(0.74, 0.83, 1.0);
		ALPHA = power * pow(side, 2.2) * mix(0.34, 0.035, min(1.0, UV.y * 2.5));      // (hardly any near the floor: whoever stands in it keeps his colours; the side of a CylinderMesh has the upper half of its UV)
	} else if (kind == 1) {
		ALBEDO = vec3(0.02, 0.015, 0.03);
		ALPHA = power * (1.0 - smoothstep(0.55, 1.0, r));
	} else if (kind == 2) {
		float star = max(0.0, 1.0 - abs(p.x) * abs(p.y) * 90.0 - r * r) + (1.0 - smoothstep(0.0, 0.22, r));
		ALBEDO = vec3(1.0, 0.93, 0.80);
		ALPHA = clamp(star, 0.0, 1.0) * power;
	} else if (kind == 4) {
		ALBEDO = vec3(0.012, 0.010, 0.022);
		ALPHA = power * (1.0 - smoothstep(0.93, 1.0, r));
	} else {
		ALBEDO = mix(vec3(0.50, 0.60, 0.88), vec3(0.24, 0.28, 0.52), smoothstep(0.1, 1.0, r));
		ALPHA = power * (1.0 - step(1.0, r));
	}
}
