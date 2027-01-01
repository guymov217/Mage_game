shader_type spatial;
// The cloth of the wizards' robes and hats as a mesh of its own (scripts/ordan/book/felt.gd): fine cells drawn onto a soft shape and
// lit by that shape, each cell a tile with a slightly darker rim and a tone of its own: what voxel_body.gdshader makes of kind 8
// (fur, cloth) under the smooth skin, with the same numbers. All its light comes from the scene.
// COLOR.a says whose colour a cell takes: 1 its own, near 0.7 the robe's, near 0.45 the trim's, near 0.2 the lining's (times rgb).
render_mode cull_back;
uniform vec3 robe : source_color = vec3(0.29, 0.31, 0.39);
uniform vec3 trim : source_color = vec3(0.56, 0.54, 0.46);
uniform vec3 lining : source_color = vec3(0.18, 0.19, 0.25);
uniform vec3 own_tint : source_color = vec3(1.0);
uniform float cell = 0.005;
uniform float edge_dark = 0.08;
uniform float edge_width = 0.16;
uniform float grain = 0.12;
// A ribbon hangs from its root (x = 0) to the left and moves a little in the air.
uniform float hang = 0.0;            // how far its end droops, in metres
uniform float sway = 0.0;
uniform float phase = 0.0;
uniform float reach = 0.2;
varying vec3 at;
varying float open;          // how little of the sky is shut off here

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	at = vec3(UV2, CUSTOM0.x);
	open = CUSTOM0.y;
	if (reach > 0.0 && (hang != 0.0 || sway != 0.0)) {
		float u = clamp(-VERTEX.x / reach, 0.0, 1.2);
		float w = sin(TIME * 1.3 + phase - u * 2.4);
		VERTEX.y -= hang * u * u - w * sway * 0.35 * u;
		VERTEX.z += w * sway * u * u - hang * 0.8 * u * u;
	}
}

void fragment() {
	float seed = hash(floor(at + 0.5) + 7.0);
	float seed2 = fract(seed * 7.31 + 0.17);
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	if (COLOR.a < 0.9) {
		c *= COLOR.a > 0.57 ? robe : (COLOR.a > 0.32 ? trim : lining);
	}
	c *= own_tint;
	c *= 1.0 + grain * (seed - 0.5) * 2.0;
	c *= 1.0 + 0.07 * (seed2 - 0.5);
	vec2 q = abs(UV * 2.0 - 1.0);
	float rim = smoothstep(1.0 - edge_width, 1.0, max(q.x, q.y));
	float far = clamp(length(fwidth(UV)) * 1.2, 0.0, 1.0);          // (small on the screen: the rims run together, not into a net)
	c *= 1.0 - edge_dark * mix(rim, 0.3, far);
	c *= open;
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.0;
}
