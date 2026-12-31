shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// The drawings' see-through voxels: ice, water, dust, shadow. INSTANCE_CUSTOM: glow, roughness, metal, how much more solid at a grazing look.
varying vec4 look;

void vertex() {
	look = INSTANCE_CUSTOM;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = look.y;
	METALLIC = look.z;
	EMISSION = COLOR.rgb * look.x;
	ALPHA = clamp(COLOR.a + rim * look.w, 0.0, 1.0);
}
