// Ordan effect voxels, energy (docs/style/spell_vfx_bible.md 1.3): emissive cubes with hard edges and no bevel. The particle
// COLOR carries colour x energy x f^2 (C1); the face a cube turns to the view is lit a little differently from its sides,
// so a cube reads as a cube and never as a round soft blob. HDR values over the glow threshold bloom (1.5).
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float side_shade = 0.78;
varying float face;

void vertex() {
	face = mix(side_shade, 1.0, clamp(dot(NORMAL, normalize(vec3(0.35, 1.0, 0.55))) * 0.5 + 0.5, 0.0, 1.0));
}

void fragment() {
	ALBEDO = COLOR.rgb * face;
}
