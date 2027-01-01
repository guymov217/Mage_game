shader_type spatial;
render_mode cull_back;
varying vec3 world;
// The hanging block's cracks and holes (things/ice_block_view.gd): one picture of 1/32 m to the texel. r: how far along its crack,
// g: how white, b: the number of the hole it lies in (0: none), a: which crack.
uniform sampler2D tear : filter_nearest, repeat_disable, hint_default_black;
uniform vec3 tear_at = vec3(0.0);     // its corner (x, z) and 1 / its side; 0: there is none
uniform float tear_far = 12.0;        // what r = 1 stands for, m
uniform float tear_s = -1.0;          // since the boom
uniform float tear_mps = 15.0;
uniform float crack_s[8];             // so long after it each crack starts
uniform float hole_s[20];             // and so long after it each hole is there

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
	if (tear_at.z > 0.0 && tear_s >= 0.0) {
		vec2 uv = (world.xz - tear_at.xy) * tear_at.z;
		if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
			vec4 t = textureLod(tear, uv, 0.0);
			int hole = int(t.b * 255.0 + 0.5);
			if (hole > 0 && tear_s >= hole_s[hole - 1]) {
				discard;
			}
			if (t.g > 0.0) {
				float there = tear_s - crack_s[int(t.a * 255.0 + 0.5)] - t.r * tear_far / tear_mps;
				if (there >= 0.0) {
					// White at once; the light that ran out of the lantern goes through it as gold, and a cold one stays under it.
					float run = exp(-there * 7.0);
					float stay = 0.10 + 0.55 * exp(-there * 0.55);
					ALBEDO = mix(ALBEDO, vec3(0.80, 0.93, 1.0), t.g);
					ROUGHNESS = mix(ROUGHNESS, 0.7, t.g);
					EMISSION += t.g * (vec3(2.6, 1.55, 0.72) * run + vec3(0.42, 0.86, 1.05) * stay);
				}
			}
		}
	}
}
