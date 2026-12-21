shader_type spatial;
render_mode cull_disabled;
varying vec3 hall_pos;

void vertex() {
	hall_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

float band(float d, float w) {
	float aa = max(0.001, fwidth(d)*0.58);
	return 1.0 - smoothstep(w-aa,w+aa,abs(d));
}

void fragment() {
	vec2 p = hall_pos.xz;
	vec2 slab = floor(p*0.5);
	float grain = 0.058*sin(3.5*p.x+13.0*p.y+2.0*sin(1.1*p.x-4.1*p.y));
	float tint = 0.5+0.5*sin(dot(slab,vec2(87.2,63.7)));
	vec3 marble = mix(vec3(0.087,0.091,0.136),vec3(0.13,0.141,0.174),tint)*(1.0+grain);
	float z = abs(p.y);
	float x = abs(p.x);
	float edge = min(2.89-z,9.53-x);
	vec3 lane = mix(vec3(0.084,0.127,0.149),marble,0.38);
	marble = mix(marble,lane,smoothstep(-0.01,0.01,edge));
	float inlay = max(band(edge,0.032),band(edge-0.21,0.012));
	float dist = abs(fract(p.x*0.5+0.5)-0.5)*2.0;
	float rhomb = abs(z-3.78)+dist;
	inlay = max(inlay,band(rhomb-0.64,0.021)*step(x,9.0));
	float wing = abs(z-0.85)+abs(x-6.0)*0.5;
	inlay = max(inlay,band(wing-0.34,0.019));
	marble = mix(marble,vec3(0.37,0.229,0.094),inlay);
	vec2 seams = abs(fract(p*0.5+0.5)-0.5);
	float joint = band(min(seams.x,seams.y),0.004);
	float pane = smoothstep(0.09,0.17,abs(fract((p.x+p.y*0.29)/2.0)-0.5));
	float window = pane*smoothstep(2.0,5.55,z)*(1.0-smoothstep(6.1,7.2,z));
	marble *= mix(vec3(1.0),vec3(1.48,1.29,1.09),window);
	ALBEDO = mix(marble,vec3(0.03,0.03,0.04),joint*0.8);
	METALLIC = 0.28*inlay;
	ROUGHNESS = 0.48+0.25*joint;
}
