// Clear matter (glass water, blue ice): what is behind it is seen through it, a little bent and tinted, and the light sits in its edges.
// The depth pass before it (fx_shape_voxel_depth) leaves one front face to each pixel, so a wall of many cubes reads as one body.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
varying vec3 cell;
varying vec3 cell_normal;
varying vec3 look;

void vertex() {
	cell = VERTEX * 2.0;
	cell_normal = NORMAL;
	look = INSTANCE_CUSTOM.xyz;       // x: how deep its colour is (0 clear .. 1 solid), y: the light in its edges, z: how it bends what is behind
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void fragment() {
	vec3 tint = to_linear(clamp(COLOR.rgb, vec3(0.0), vec3(1.0)));
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 a = abs(cell) * (vec3(1.0) - abs(cell_normal));
	float edge = smoothstep(0.80, 0.98, max(a.x, max(a.y, a.z)));
	vec2 bent = SCREEN_UV + NORMAL.xy * vec2(0.022, -0.022) * look.z + (cell.xy + cell.zy) * 0.003 * look.z;
	vec3 behind = textureLod(screen_texture, clamp(bent, vec2(0.002), vec2(0.998)), 0.6).rgb;
	vec3 body = mix(behind * mix(vec3(1.0), tint * 1.6, 0.35 + 0.4 * look.x), tint, look.x);
	float light = look.y * (0.16 + 0.55 * grazing + 0.34 * edge);
	ALBEDO = body + mix(tint, vec3(1.0), 0.45) * light;
	ALPHA = 1.0;
}
