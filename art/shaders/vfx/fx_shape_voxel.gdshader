// Ordan spell bodies (VoxelShape, scripts/ordan/vfx/voxel_shape.gd): a MultiMesh of cubes rasterised on the effect-voxel
// grid (bible 1.2: crisp shapes, stair-stepped edges). Per instance: COLOR = albedo, INSTANCE_CUSTOM.x = emission energy
// (0 = shaded matter, > 0 = emissive energy, the core up to white), INSTANCE_CUSTOM.y = bevel on/off, INSTANCE_CUSTOM.z =
// sheen (wet or icy matter: glossier).
// The whole shape's energy fades by the per-node `fade` (C1: energy x f^2); one shared material for every shape.
shader_type spatial;
render_mode cull_back;

instance uniform float fade = 1.0;
instance uniform float energy_mult = 1.0;
uniform float bevel = 0.22;
varying float emit_k;
varying float face;
varying float sheen;

void vertex() {
	emit_k = INSTANCE_CUSTOM.x;
	float bev = INSTANCE_CUSTOM.y;
	sheen = INSTANCE_CUSTOM.z;
	face = 1.0 + bevel * bev * clamp(dot(NORMAL, normalize(vec3(-0.6, 1.0, 0.2))), -1.0, 1.0);
	if (emit_k > 0.0) {
		face = mix(0.8, 1.0, clamp(dot(NORMAL, normalize(vec3(0.35, 1.0, 0.55))) * 0.5 + 0.5, 0.0, 1.0));
	}
}

// Instance colours arrive as authored (sRGB, like the palette in data/vfx.json); light works in linear.
vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	float f2 = fade * fade;
	vec3 col = to_linear(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)));
	if (emit_k > 0.0) {
		ALBEDO = vec3(0.0);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		EMISSION = col * emit_k * energy_mult * f2 * face;
	} else {
		ALBEDO = col * face;
		ROUGHNESS = mix(0.85, 0.18, sheen);
		SPECULAR = mix(0.3, 0.8, sheen);
	}
}
