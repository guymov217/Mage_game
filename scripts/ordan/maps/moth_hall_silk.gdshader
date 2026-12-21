shader_type spatial;
render_mode cull_disabled;
// Deep merlot silk and a brocade hem. Most of the movement is in the
// free corners, outside the ward. The top stays fixed to its beam.
varying float fold;

void vertex() {
	float t = UV.y;
	float k = UV.x*2.0-1.0;
	float wind = TIME*0.85+dot(MODEL_MATRIX[3].xz,vec2(0.79,0.43));
	float phase = UV.x*31.41593 + t*0.55*sin(wind+t*3.0);
	fold = cos(phase);
	VERTEX.z += (0.077+0.052*t)*fold + t*t*0.078*sin(wind+2.5*t);
	VERTEX.x += t*t*0.072*sin(wind*0.61+3.1*t);
	VERTEX.y += t*t*(0.66*abs(k)+fold*0.038);
}
void fragment() {
	float x = abs(UV.x-0.5)*2.;
	float weft = step(0.54,fract(UV.x*129.))*step(0.5,fract(UV.y*411.));
	float band = max(step(0.962,x),step(0.977,UV.y));
	float trim = max(1.-smoothstep(0.004,0.011,abs(x-0.902)),1.-smoothstep(0.002,0.005,abs(UV.y-0.966)));
	vec2 offset = vec2(x, (UV.y-0.812)*8.4);
	float leaf = abs(offset.x+abs(offset.y)-0.58);
	float foil = max(max(trim,band*0.82),1.-smoothstep(0.012,0.036,leaf));
	vec3 satin = mix(vec3(0.088,0.023,0.059),vec3(0.206,0.071,0.128),UV.y);
	ALBEDO = mix(satin,vec3(0.422,0.266,0.132),foil)*(0.76+0.27*fold+0.042*weft);
	METALLIC = foil*0.48;
	ROUGHNESS = 0.65-0.13*fold;
	EMISSION = ALBEDO*0.15;
}
