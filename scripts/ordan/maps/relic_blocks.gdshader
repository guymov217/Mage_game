shader_type spatial;
// INSTANCE_CUSTOM contains glow, bob amplitude (m) and the phase within a batch.
// Animate the surface and tiny loose motes only. The collider outline stays fixed.
varying float warmth;
varying vec3 cell;

void vertex() {
	float phase = INSTANCE_CUSTOM.z * 6.28318 + TIME * 2.1;
	warmth = INSTANCE_CUSTOM.x * (1.0 + 0.09 * sin(phase));
	cell = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	VERTEX.y += INSTANCE_CUSTOM.y * sin(phase) / length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	vec3 p = fract(floor(cell * 20.0) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	float grain = fract((p.x + p.y) * p.z);
	ALBEDO = COLOR.rgb * (0.92 + 0.16 * grain);
	ROUGHNESS = mix(0.83, 0.31, min(warmth * 2.0, 1.0));
	EMISSION = COLOR.rgb * warmth;
}
