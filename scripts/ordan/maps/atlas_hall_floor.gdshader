shader_type spatial;
render_mode cull_disabled;
// Hinged brass map, laid across the actual breakable flags. Muted line
// values at centre leave room for the Tome's real strips of terrain.
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

float salt(vec2 p) {
	vec3 h = fract(p.xyx*vec3(0.1031,0.11369,0.13787));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.z)*h.y);
}

float rule(float d, float w, float aa) {
	return 1.0-smoothstep(w,w+aa,abs(d));
}

float strand(vec2 p, vec2 a, vec2 b) {
	vec2 q = p-a;
	vec2 d = b-a;
	return length(q-d*clamp(dot(q,d)/dot(d,d),0.0,1.0));
}

void fragment() {
	vec2 p = place.xz;
	vec2 q = abs(p);
	float aa = clamp(length(fwidth(p))*0.48,0.003,0.09);
	float grain = 0.58*salt(floor(p*23.0))+0.29*salt(floor(p*7.0))+0.13*salt(floor(p*2.0));
	vec2 g = min(fract(p*0.5),1.-fract(p*0.5))*2.;
	float seam = min(g.x,g.y);
	float tone = 0.43*salt(floor(p*0.5))+grain*0.57;
	vec3 slate = mix(vec3(0.039,0.037,0.059),vec3(0.117,0.126,0.169),tone);
	float edge = min(12.0-q.x,10.0-q.y);
	slate = mix(slate, vec3(0.149,0.043,0.050)*(0.51+tone),smoothstep(3.44,4.17,q.y));
	slate *= 0.48+0.52*smoothstep(0.003,aa+0.022,seam);
	slate += vec3(0.023)*rule(seam-0.034,0.004,aa);

	// Four mirrored constellations. Engraved rays connect the eight stars
	// in each quadrant. The inner field is quiet under aimed puzzle props.
	float line = min(strand(q,vec2(1.5,3.83),vec2(2.82,2.96)),strand(q,vec2(2.82,2.96),vec2(4.25,3.67)));
	line = min(line,strand(q,vec2(4.25,3.67),vec2(6.73,2.58)));
	line = min(line,strand(q,vec2(6.73,2.58),vec2(7.75,1.55)));
	line = min(line,strand(q,vec2(7.75,1.55),vec2(9.25,2.33)));
	line = min(line,strand(q,vec2(6.73,2.58),vec2(7.23,3.58)));
	line = min(line,strand(q,vec2(7.23,3.58),vec2(8.86,3.78)));
	float star = min(length(q-vec2(1.5,3.83)),length(q-vec2(2.82,2.96)));
	star = min(star,min(length(q-vec2(4.25,3.67)),length(q-vec2(6.73,2.58))));
	star = min(star,min(length(q-vec2(7.75,1.55)),length(q-vec2(9.25,2.33))));
	star = min(star,min(length(q-vec2(7.23,3.58)),length(q-vec2(8.86,3.78))));
	float chart = rule(line,0.009,aa)*0.68 + rule(star-0.13,0.012,aa);
	float node = rule(star,0.048,aa);
	float r = length(p);
	float theta = atan(p.y,p.x+0.0001);
	float radius = length(vec2(p.x*0.55,p.y));
	chart += rule(radius-4.07,0.017,aa)+rule(radius-4.16,0.011,aa);
	chart += rule(r-2.72,0.012,aa)*0.48 + rule(r-2.81,0.007,aa)*0.36;
	float band = abs(q.y-4.86);
	chart += rule(band-0.26,0.014,aa)+rule(band-0.33,0.031,aa);
	float knot = abs(fract(p.x*1.85)-0.5)*0.54+band;
	chart += rule(knot-0.214,0.016,aa)+rule(edge-0.29,0.018,aa);
	float seat = length(q-vec2(6.0,0.0));
	chart += rule(seat-0.95,0.022,aa)+rule(seat-1.03,0.009,aa);
	float rays = abs(fract(8.0*theta/6.283185+0.5)-0.5);
	chart += rule((rays*0.78+0.082)*r-0.164,0.008,aa)*0.58;
	chart = clamp(chart,0.0,1.0)*smoothstep(-0.025,0.0,place.y);
	vec3 metal = mix(vec3(0.22,0.107,0.047),vec3(0.58,0.357,0.147),grain);
	ALBEDO = mix(slate,metal,chart);
	ROUGHNESS = mix(0.81,0.59,chart);
	METALLIC = chart*0.42;
	SPECULAR = 0.13;
	EMISSION = metal*chart*0.16 + vec3(1.0,0.62,0.18)*node*(0.55+0.13*cos(TIME*1.6+r));
}
