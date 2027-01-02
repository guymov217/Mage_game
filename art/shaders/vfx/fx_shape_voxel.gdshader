// Ordan spell bodies (VoxelShape, scripts/ordan/vfx/voxel_shape.gd): a MultiMesh of cubes rasterised on the effect-voxel
// grid (bible 1.2: crisp shapes, stair-stepped edges). Per instance: COLOR = albedo, INSTANCE_CUSTOM.x = emission energy
// (0 = shaded matter, > 0 = a faint inner light on shaded matter, or energy drawn opaque while the shape is at full fade),
// INSTANCE_CUSTOM.y = bevel on/off, INSTANCE_CUSTOM.z = sheen (wet or icy matter: glossier),
// INSTANCE_CUSTOM.w = light inside shaded matter (broken ice: lit by the room and a little from within).
// The solid pass: matter cubes, and a shape's energy cubes while it is at full strength. A fading shape's MATTER shrinks
// out about each cube's centre in quarter steps over the last half of its fade (C4, voxel-native: never a dark ghost);
// a fading shape's ENERGY is drawn by fx_shape_voxel_add (C1: additive, energy x f^2, so it fades to nothing, never to
// a black cube). One shared material.
shader_type spatial;
render_mode cull_back;

instance uniform float fade = 1.0;
instance uniform float energy_mult = 1.0;
uniform float bevel = 0.22;
uniform float shrink_from = 0.5;         // matter starts to shrink below this fade
uniform float shrink_steps = 4.0;        // in this many steps (stepped, like the world's voxels)
varying float emit_k;
varying float face;
varying float sheen;
varying float inner;

void vertex() {
	emit_k = INSTANCE_CUSTOM.x;
	float bev = INSTANCE_CUSTOM.y;
	sheen = INSTANCE_CUSTOM.z;
	inner = INSTANCE_CUSTOM.w;
	face = 1.0 + bevel * bev * clamp(dot(NORMAL, normalize(vec3(-0.6, 1.0, 0.2))), -1.0, 1.0);
	if (emit_k > 0.0) {
		face = mix(0.8, 1.0, clamp(dot(NORMAL, normalize(vec3(0.35, 1.0, 0.55))) * 0.5 + 0.5, 0.0, 1.0));
	}
	float s = clamp(fade / shrink_from, 0.0, 1.0);
	s = ceil(s * shrink_steps - 0.0001) / shrink_steps;
	VERTEX *= s;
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
		EMISSION = col * inner * energy_mult * f2;
	}
}
