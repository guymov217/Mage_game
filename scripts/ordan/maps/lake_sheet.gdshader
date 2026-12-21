shader_type spatial;
render_mode cull_back;
varying vec3 world;

void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 point(vec2 p){
	return fract(sin(vec2(dot(p, vec2(125.31,42.17)), dot(p, vec2(-217.7,97.1)))) * 4387.121);
}

// Distance to the divide between the two nearest ice crystals.
vec2 fracture(vec2 p){
	vec2 f = fract(p);
	vec2 c = floor(p);
	vec2 best = vec2(9.0);
	for(int x=-1;x<=1;x++){
		for(int y=-1;y<=1;y++){
			vec2 q = vec2(float(x),float(y));
			vec2 d = q + point(c+q)*0.78 + 0.11 - f;
			float a = dot(d,d);
			best.y = min(best.y, max(best.x, a));
			best.x = min(best.x, a);
		}
	}
	return vec2(sqrt(best.y) - sqrt(best.x), best.x);
}

void fragment(){
	vec2 p = floor(world.xz * 88.0) / 88.0;
	vec2 crystal = fracture(p * vec2(0.57, 0.75));
	float cloud = 0.5 + 0.25 * sin(p.x*1.7+p.y*1.8 + sin(p.y)) + 0.25 * cos(p.y*2.1-0.8*p.x);
	float scratch = 1.0 - smoothstep(0.0,0.027,crystal.x);
	float hair = 1.0 - smoothstep(0.0,0.13,crystal.x);
	float edge = smoothstep(0.73,1.03,length(world.xz / vec2(11.,10.)));
	float sparkle = step(0.978,point(floor(p*27.)).x);
	float veins = (scratch*0.50+hair*0.30)*(0.3+cloud*0.7);
	vec3 blue = mix(vec3(0.045,0.13,0.225),vec3(0.17,0.385,0.47),cloud*0.72+crystal.y*0.28);
	vec3 frost = vec3(0.69,0.89,0.97);
	ALBEDO = mix(blue, frost, clamp(veins+edge*0.87+0.12*sparkle,0.,1.));
	ROUGHNESS = 0.26 + 0.13*hair + edge*0.44;
	SPECULAR = 0.6;
	EMISSION = vec3(0.035,0.14,0.16)*(veins + 0.14*cloud);
}
