// Ordan spell bodies, the energy cubes of a FADING shape, pass 1 of 2 (VoxelShape, bible 1.4 C1): writes the cubes' depth
// and no colour, so the additive pass after it (fx_shape_voxel_add, next_pass) lights only the nearest face of each pixel,
// exactly as the solid pass did: a fading shell never doubles up through its own back faces. Below a trace of fade it
// writes nothing at all (a spent shape hides nothing behind it).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_always, blend_mix, fog_disabled;

instance uniform float fade = 1.0;
instance uniform float energy_mult = 1.0;

void fragment() {
	if (fade * energy_mult <= 0.004) {
		discard;
	}
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
