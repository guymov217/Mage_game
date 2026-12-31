shader_type spatial;
// The drawings' voxels (tests/map_things.gd). INSTANCE_CUSTOM: glow, roughness, metal, how much the edges catch the light.
varying vec4 look;
varying vec3 cell;
varying vec3 size_;

void vertex() {
	look = INSTANCE_CUSTOM;
	size_ = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	cell = VERTEX * size_;
}

void fragment() {
	vec3 p = fract(floor((cell + 4.0) * 22.0) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	float grain = fract((p.x + p.y) * p.z);
	// The distance to the nearest edge of the face that is drawn.
	vec3 d = size_ * 0.5 - abs(cell);
	float lo = min(d.x, min(d.y, d.z));
	float hi = max(d.x, max(d.y, d.z));
	float mid = d.x + d.y + d.z - lo - hi;
	float edge = 1.0 - smoothstep(0.004, 0.012, mid);
	ALBEDO = COLOR.rgb * (0.93 + 0.12 * grain) * (1.0 + look.w * edge);
	ROUGHNESS = look.y;
	METALLIC = look.z;
	EMISSION = COLOR.rgb * look.x;
}
