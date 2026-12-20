// Ordan spell bodies, the energy cubes of a FADING shape, pass 2 of 2 (VoxelShape, bible 1.4 C1 "fade energy, not alpha":
// on additive HDR elements energy x f^2). Additive and unshaded: at fade 1 it adds what the solid pass emitted, and as
// the fade falls it adds less and less, down to nothing: a spent ring, pinpoint, petal or seam is never a dark cube over
// the wizard. The depth pass before it keeps only each pixel's nearest face.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_add, fog_disabled;

instance uniform float fade = 1.0;
instance uniform float energy_mult = 1.0;
varying float emit_k;
varying float face;

void vertex() {
	emit_k = INSTANCE_CUSTOM.x;
	face = mix(0.8, 1.0, clamp(dot(NORMAL, normalize(vec3(0.35, 1.0, 0.55))) * 0.5 + 0.5, 0.0, 1.0));
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 col = to_linear(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)));
	ALBEDO = col * emit_k * energy_mult * fade * fade * face;
}
