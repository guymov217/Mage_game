shader_type spatial;
render_mode cull_disabled;
uniform float salute : hint_range(0.0,1.0) = 0.0;
varying float fold;

void vertex() {
	float fall = UV.y;
	float phase = MODEL_MATRIX[3].x*1.81 + MODEL_MATRIX[3].z*0.51;
	float a = 15.4*UV.x + 1.05*fall*sin(TIME*0.91+phase);
	fold = sin(a)+0.14*cos(2.0*a);
	float lift = fall*fall*salute;
	VERTEX.z += (0.059+0.034*fall)*fold+fall*0.06*sin(phase+TIME)+lift*0.12;
	VERTEX.x += fall*fall*0.14*sin(phase+fall*4.0+TIME*1.3);
	VERTEX.y += fall*0.52*abs(2.0*UV.x-1.0)+lift*1.2;
}

float rule(float d, float w) {
	float a = fwidth(d)+0.001;
	return 1.0-smoothstep(w-a,w+a,abs(d));
}

void fragment() {
	vec2 p = (UV-vec2(0.5,0.46))*vec2(1.0,3.2);
	p.x = abs(p.x);
	float gilt = max(rule(p.x-0.452,0.013),rule(p.x-0.415,0.005));
	gilt = max(gilt,rule(UV.y-0.965,0.008));
	// A woven feathered knot, distinct from any playable trace.
	float spine = rule(p.x+0.094*abs(p.y)-0.051,0.014);
	gilt = max(gilt,spine);
	for(int i=0; i<5; i++){
		float j = float(i);
		float u = 0.17-0.119*j+0.88*p.x-p.y;
		gilt = max(gilt,rule(u,0.021)*step(0.085,p.x)*step(p.x,0.354-0.041*j));
	}
	vec3 thread = mix(vec3(0.024,0.084,0.11),vec3(0.67,0.41,0.16),gilt);
	ALBEDO = thread*(0.86+0.18*fold);
	EMISSION = thread*(0.11+0.32*salute);
	ROUGHNESS = 0.84;
}
