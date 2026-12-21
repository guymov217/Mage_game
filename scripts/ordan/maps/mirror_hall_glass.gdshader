shader_type spatial;
render_mode cull_disabled;
// Analytic room reflections. A single reflected ray intersects the four
// architectural elevations at their actual distances. Both clock hands
// use the same animation as the brass above them. No screen readback,
// reflection camera, per-mirror pass or probe atlas is required.
uniform bool paving = false;
uniform float clock_s = 0.;
uniform vec3 student = vec3(0.0,-50.0,0.0);
uniform vec3 double_at = vec3(0.0,-50.0,0.0);
varying vec3 world_p;

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

float noise_cell(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.103,0.109,0.137));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}
float rule(float d, float w, float blur) {
	return 1.-smoothstep(w,w+blur,abs(d));
}

float hand(vec2 p, float turn, float reach, float blur) {
	vec2 axis = vec2(-sin(turn),cos(turn));
	float r = dot(axis,p);
	return rule(dot(axis.yx*vec2(1.,-1.),p),0.04,blur)*step(-0.21,r)*step(r,reach);
}

vec3 clock_face(vec2 p, float blur) {
	float r = length(p);
	float aa = max(0.037,blur);
	float angle = atan(p.y,p.x+0.00001);
	float dial = rule(r-3.14,0.09,aa) + 0.62*rule(r-2.52,0.031,aa);
	float hour = abs(fract(angle*1.90986+0.5)-0.5);
	dial += 1.23*rule(r-2.81,0.129,aa)*rule(hour,0.038,aa*0.43);
	float teeth = abs(fract((angle-clock_s*0.043)*7.6394+0.5)-0.5);
	dial += 0.46*rule(r-3.70,0.101,aa)*(1.-step(0.29,teeth));
	dial += 0.72*hand(p,-0.107*clock_s-0.76,2.51,aa);
	dial += 0.76*hand(p,-0.00892*clock_s+1.12,1.87,aa);
	return vec3(0.76,0.412,0.139)*dial + vec3(0.058,0.074,0.068)*rule(r-2.87,0.7,aa);
}

vec3 hall(vec3 p, vec3 ray, float blur) {
	vec2 gap = vec2(13.41,11.17)-p.xz*sign(ray.xz);
	vec2 t = gap/max(vec2(0.001),abs(ray.xz));
	float travel = max(0.,min(t.x,t.y));
	vec3 hit = p+ray*travel;
	bool end_wall = t.x<t.y;
	float x = end_wall ? -sign(ray.x)*hit.z : hit.x;
	float y = abs(hit.y);
	float h = clamp(y*0.078,0.,1.);
	vec3 reflection = mix(vec3(0.019,0.053,0.058),vec3(0.076,0.158,0.169),h);
	if (end_wall) {
		reflection += clock_face(vec2(x,y-8.),blur);
		float rods = min(abs(abs(x)-5.85),abs(abs(x)-8.13));
		reflection += vec3(0.247,0.5,0.47)*rule(rods,0.064,blur);
		float pinion = length(vec2(abs(x)-4.95,y-5.06));
		reflection += vec3(0.295,0.134,0.034)*rule(pinion-1.75,0.12,blur);
	} else {
		float local = abs(mod(x,6.)-3.);
		reflection *= 1.-0.69*rule(local-3.,0.31,blur);
		reflection += vec3(0.145,0.091,0.035)*rule(local-1.76,0.039,blur);
		reflection += vec3(0.213,0.406,0.378)*rule(local-2.06,0.064,blur)*(1.-smoothstep(7.6,8.0,y));
		reflection += vec3(0.375,0.164,0.083)*rule(y-11.58,0.73,blur)*rule(fract(local/0.69+0.5)-0.5,0.13,blur*0.26);
	}
	reflection += vec3(0.28,0.143,0.06)*(rule(y-0.52,0.061,blur)+rule(y-12.89,0.066,blur));
	// The prism ceiling takes over when the ray points above the clocks.
	float path = (13.44-p.y)/max(0.001,ray.y);
	vec2 roof = p.xz+ray.xz*path;
	float glass = rule(abs(mod(roof.y,3.82)-1.91)-1.42,0.042,blur);
	float joist = rule(mod(roof.x+3.,6.)-3.,0.2,blur);
	vec3 zenith = vec3(0.036,0.099,0.103)+vec3(0.183,0.351,0.326)*glass;
	zenith = mix(zenith,vec3(0.104,0.06,0.037),joist);
	return mix(reflection,zenith,smoothstep(12.7,13.38,hit.y));
}

// The flat obsidian catches a soft, simplified robe and hat beneath
// the real torso. No phantom figures can appear in the wall mirrors.
float robe(vec3 p, vec3 ray, vec3 torso) {
	if (torso.y < -5.) { return 0.; }
	float depth = dot(torso.xz-p.xz,ray.xz)/max(dot(ray.xz,ray.xz),0.00001);
	vec3 local = p+ray*depth-torso;
	float h = local.y;
	float w = length(local.xz);
	float body = max(w-0.264+0.068*h,abs(h+0.26)-0.776);
	float head = length(vec2(w,h-0.596))-0.147;
	float brim = max(w-0.35,abs(h-0.738)-0.028);
	float hat = max(w-0.206+(h-0.72)*0.356,abs(h-0.958)-0.255);
	float silhouette = min(min(body,head),min(hat,brim));
	return (1.0-smoothstep(-0.013,0.043+0.012*max(0.,depth),silhouette))*step(0.0,depth);
}

void fragment() {
	vec3 p = world_p;
	vec3 ray = normalize(mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL));
	float grain = noise_cell(floor(p.xz*39.));
	float frost = noise_cell(floor(vec2(p.x+p.z,p.y)*71.));
	float spread = paving ? 0.113 : 0.055;
	vec3 plate = hall(p,ray,spread);
	if (paving) {
		vec2 q = abs(p.xz);
		float aa = clamp(length(fwidth(q))*0.44,0.002,0.067);
		vec2 inside = min(fract(p.xz*0.5),1.0-fract(p.xz*0.5))*2.;
		float joint = min(inside.x,inside.y);
		float edge = min(12.-q.x,10.-q.y);
		float tile = 0.72+0.22*noise_cell(floor(p.xz*0.5))+0.092*grain;
		float fresco = 0.24+0.76*pow(1.-abs(ray.y),2.0);
		float stride = abs(fract(p.z*2.+0.5)-0.5);
		float track = max(rule(q.x-0.068,0.025,aa),0.59*rule(q.x-0.159,0.01,aa));
		track = max(track,rule(stride,0.026,aa)*rule(q.x-0.174,0.081,aa));
		float channels = min(edge,(22.0-q.x-q.y-2.31)*0.707);
		float rim = max(rule(channels-0.71,0.016,aa),rule(channels-0.83,0.033,aa));
		rim = max(rim,0.72*rule(channels-1.64,0.018,aa));
		vec3 stone = vec3(0.038,0.071,0.073)*tile;
		stone += vec3(0.016,0.037,0.039)*rule(joint-0.055,0.007,aa);
		// Four sheaves of split light strike the pavement through the
		// upper facets. Keep each band fixed to its side of the axis.
		float strip = abs(mod(q.x+q.y*0.39,6.)-3.);
		float lens = smoothstep(1.88,6.6,q.y)*(1.-smoothstep(8.68,9.98,q.y));
		float hue = strip-1.15;
		vec3 refraction = vec3(rule(hue+0.27,0.084,0.218),rule(hue,0.108,0.29),rule(hue-0.32,0.12,0.27));
		stone += vec3(0.097,0.112,0.18)*refraction*lens;
		float gold = max(track,rim);
		stone = mix(stone,vec3(0.46,0.298,0.138)*(0.9+0.11*grain),gold);
		float student_shape = robe(p,ray,student);
		float other_shape = robe(p,ray,double_at);
		plate = mix(plate,vec3(0.043,0.02,0.042),student_shape*0.92);
		plate = mix(plate,vec3(0.215,0.252,0.29),other_shape*0.65);
		float grout = 0.22+0.78*smoothstep(0.005,0.023+aa,joint);
		ALBEDO = stone*grout;
		EMISSION = (fresco*0.63*plate+track*vec3(0.16,0.084,0.027))*grout;
		METALLIC = 0.23+gold*0.33;
		ROUGHNESS = 0.36+grain*0.094;
		SPECULAR = 0.18;
	} else {
		// Silvered glass has a bevel on each edge and faint dispersion
		// near grazing angles. Suppress shine behind the boss's torso.
		vec2 gap = min(UV,1.-UV);
		float cut = min(gap.x,gap.y);
		float groove = rule(cut-0.019,0.002,0.0025);
		float bevel = 1.-smoothstep(0.005,0.016,cut);
		float dark = smoothstep(1.88,5.58,abs(p.z)) + smoothstep(3.91,8.6,p.y);
		float energy = mix(0.084,0.64,clamp(dark,0.,1.));
		float angle = 1.-abs(dot(VIEW,NORMAL));
		vec3 rim = mix(vec3(0.23,0.13,0.056),vec3(0.26,0.464,0.52),angle);
		vec3 silver = mix(vec3(0.016,0.043,0.042),rim*0.72,bevel);
		silver += groove*vec3(0.27,0.19,0.083);
		ALBEDO = silver*(0.94+0.09*frost);
		EMISSION = (plate+rim*angle*0.22)*energy;
		METALLIC = 0.67;
		ROUGHNESS = 0.223;
		SPECULAR = 0.42;
	}
}
