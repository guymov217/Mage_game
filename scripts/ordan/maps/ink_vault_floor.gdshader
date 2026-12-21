shader_type spatial;
render_mode cull_disabled;
uniform bool open_water = false;
varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

float seed_value(vec2 q) {
	vec3 h = fract(q.xyx * vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
float wave(vec2 q) {
	vec2 i = floor(q);
	vec2 w = fract(q);
	w *= w*(3.0-2.0*w);
	return mix(mix(seed_value(i),seed_value(i+vec2(1,0)),w.x),
		mix(seed_value(i+vec2(0,1)),seed_value(i+vec2(1,1)),w.x),w.y);
}
float line(float d,float w,float aa) {
	return 1.0 - smoothstep(w,w+aa,abs(d));
}

// Project a reflected camera ray onto the two colonnades. The lamps
// streak into little broken brushstrokes as they cross the moving film.
vec3 reflection(vec3 point,vec3 eye,vec2 swell) {
	vec3 dir = normalize(point-eye);
	dir.y = abs(dir.y);
	dir.y += swell.y*0.075;
	dir.xz += swell*0.061;
	vec2 gap = vec2(12.58,8.5)-point.xz*sign(dir.xz);
	vec2 travel = gap/max(abs(dir.xz),vec2(0.001));
	vec3 hit = point+dir*max(0.0,min(travel.x,travel.y));
	float x = travel.x<travel.y ? abs(hit.z) : abs(hit.x);
	float lamp_x = travel.x<travel.y ? abs(x-5.88) : min(abs(x-3.61),abs(x-8.7));
	float y = hit.y-3.67;
	float streak = exp(-lamp_x*2.15-abs(y)*0.64);
	float glint = exp(-lamp_x*8.4-abs(y)*1.84);
	float arch = (1.0-smoothstep(0.8,2.0,abs(x-3.2)))*exp(-abs(hit.y-5.)*0.43);
	float edge = smoothstep(0.1,0.84,1.0-dir.y);
	return (vec3(0.013,0.041,0.069)*(0.7+arch)+vec3(1.,0.53,0.142)*(0.59*streak+glint))*edge;
}

void fragment() {
	vec2 point = p.xz;
	vec2 q = abs(point);
	float aa = clamp(length(fwidth(point))*0.51,0.002,0.045);
	float t = TIME*0.189;
	float slow = wave(point*0.82+vec2(0.0,t));
	vec2 tile = fract(point*0.5);
	vec2 joints = min(tile,1.-tile)*2.;
	float joint = min(joints.x,joints.y);
	float rim = min(12.-q.x,8.-q.y);
	// The broad centre is all stone; the outer gullies wind under steps
	// of stone at the two approaches. No false coloured gates.
	float shore = min(min(5.1-q.y,8.41-q.x),10.27-0.86*q.x-q.y);
	float step_x = abs(fract((point.x+0.26)*0.5)-0.5);
	float ford = min(0.342-step_x,0.63-abs(q.y-6.17));
	float land = max(max(shore,ford),0.76-rim);
	float water = open_water ? 1.0 : 1.0-smoothstep(-0.06,0.02,land);
	float fleck = seed_value(floor(point*21.0));
	float shade = 0.36*seed_value(floor(point*0.5))+0.32*slow+0.17*fleck+0.15*seed_value(floor(point*5.0));
	vec3 stone = mix(vec3(0.037,0.048,0.071),vec3(0.123,0.164,0.207),shade);
	float dark = 1.-smoothstep(0.009,0.028+aa,joint);
	stone *= 1.0-dark*0.86;
	stone += vec3(0.022)*line(joint-0.036,0.006,aa);
	float ring = length(vec2(q.x*0.57,q.y))-4.70;
	float rail = max(line(ring,0.016,aa),line(ring+0.083,0.005,aa));
	rail = max(rail,max(line(land-0.086,0.02,aa),line(rim-0.21,0.019,aa)));
	float collar = length(q-vec2(6.,0.));
	rail = max(rail,line(collar-0.996,0.021,aa));
	rail = max(rail,line(collar-1.071,0.008,aa));
	vec3 gilt = vec3(0.463,0.269,0.097)*(0.74+fleck*0.37);
	stone = mix(stone,gilt,rail);
	vec3 emission = vec3(0.023,0.077,0.112)*dark*(0.74+0.26*sin(t*4.+point.x*1.74+point.y));
	emission += gilt*rail*0.12;
	vec3 color = stone;
	if (water>0.0) {
		vec2 swirl = vec2(wave(point*1.18+t*0.72),slow)-0.5;
		vec2 curl = point+swirl*1.56;
		float body = wave(curl*1.91-vec2(t*0.63,0.0));
		float vein = abs(body-0.51);
		float sheen = (1.0-smoothstep(0.007,0.036+aa,vein))*smoothstep(0.41,0.72,slow);
		float ribbon = line(vein-0.079,0.007,0.015+aa)*smoothstep(0.57,0.81,slow);
		vec2 ripple = vec2(wave(curl*5.2+vec2(t*2.67,0.0)),wave(curl*8.1-vec2(0.,t*2.41)))-0.5;
		vec3 mirror = reflection(p,CAMERA_POSITION_WORLD,ripple+swirl*0.68);
		vec3 ink = mix(vec3(0.004,0.008,0.021),vec3(0.016,0.039,0.084),body);
		vec3 strand = vec3(0.89,0.43,0.094)*(sheen*0.55+ribbon*0.24);
		color = mix(stone,ink,water);
		emission = mix(emission,mirror+ink*0.56+strand,water);
	}
	ALBEDO = color;
	METALLIC = mix(rail*0.51,0.47,water);
	SPECULAR = mix(0.14,0.45,water);
	ROUGHNESS = mix(0.78-0.14*rail,0.196,water);
	EMISSION = emission;
}
