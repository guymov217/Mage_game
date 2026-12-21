shader_type spatial;
render_mode cull_disabled;
varying float pleat;

void vertex() {
	float u = UV.x*6.2831853;
	float v = UV.y;
	float sway = 0.29*v*sin(u*2.0+0.55*TIME);
	float phase = 23.0*u + 0.51*sin(7.0*u) + sway + 0.36*v*sin(u*3.0);
	pleat = 0.74*sin(phase) + 0.21*sin(phase*2.0-0.75) + 0.14*sin(4.0*u);
	VERTEX.z += 0.24*pleat;
}

void fragment() {
	float lit = smoothstep(-0.65,0.92,pleat);
	float hem = 1.0 - smoothstep(0.002,0.004,abs(UV.y-0.936));
	float edge = smoothstep(0.18,0.35,abs(UV.x-0.5));
	float nap = 0.97 + 0.03*cos(UV.x*1400.0);
	vec3 dye = mix(vec3(0.037,0.013,0.023),vec3(0.16,0.034,0.04),lit);
	ALBEDO = mix(dye*nap,vec3(0.41,0.19,0.04),hem)*(0.62+edge*0.38);
	ROUGHNESS = 0.96;
}
