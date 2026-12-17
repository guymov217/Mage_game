// Ordan spell bodies (VoxelShape, scripts/ordan/vfx/voxel_shape.gd): a MultiMesh of cubes rasterised on the effect-voxel
// grid (bible 1.2: crisp shapes, stair-stepped edges). Per instance: COLOR = albedo, INSTANCE_CUSTOM.x = emission energy
// (0 = shaded matter, > 0 = emissive energy, the core up to white), INSTANCE_CUSTOM.y = bevel on/off.
// The whole shape's energy fades by the per-node `fade` (C1: energy x f^2); one shared material for every shape.
shader_type spatial;
render_mode cull_back;

instance uniform float fade = 1.0;
instance uniform float energy_mult = 1.0;
uniform float bevel = 0.22;
varying float emit_k;
varying float face;

void vertex() {
	emit_k = INSTANCE_CUSTOM.x;
	float bev = INSTANCE_CUSTOM.y;
	face = 1.0 + bevel * bev * clamp(dot(NORMAL, normalize(vec3(-0.6, 1.0, 0.2))), -1.0, 1.0);
	if (emit_k > 0.0) {
		face = mix(0.8, 1.0, clamp(dot(NORMAL, normalize(vec3(0.35, 1.0, 0.55))) * 0.5 + 0.5, 0.0, 1.0));
	}
}

void fragment() {
	float f2 = fade * fade;
	if (emit_k > 0.0) {
		ALBEDO = vec3(0.0);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		EMISSION = COLOR.rgb * emit_k * energy_mult * f2 * face;
	} else {
		ALBEDO = COLOR.rgb * face;
		ROUGHNESS = 0.85;
		SPECULAR = 0.3;
	}
}
