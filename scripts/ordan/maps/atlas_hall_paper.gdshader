shader_type spatial;
render_mode cull_disabled;
void vertex() {
	VERTEX.z += abs(UV.x-0.5)*0.046 + sin(TIME*2.5+UV.y*4.8)*0.037;
}
void fragment() {
	vec2 p = UV;
	float col = abs(p.x-0.5);
	float line = step(abs(fract(p.y*7.)-0.5),0.113)*step(abs(p.y-0.49),0.25)*step(col,0.32);
	float seal = step(length(p-vec2(0.73,0.846)),0.071);
	ALBEDO = mix(vec3(0.69,0.49,0.27),vec3(0.172,0.059,0.031),max(line,seal));
	EMISSION = ALBEDO*0.55;
	ROUGHNESS = 0.98;
}
