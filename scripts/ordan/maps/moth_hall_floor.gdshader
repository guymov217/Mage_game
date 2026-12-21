shader_type spatial;
render_mode cull_disabled;
// Dry encaustic stone and pewter inlay. The centre remains matte so
// the moths' shadows and the lantern's falling embers keep their shape.
varying vec3 place;

float hash2(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.103,0.109,0.137));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.y)*h.z);
}
float line(float d, float w, float aa) {
	return 1.0 - smoothstep(w,w + aa,abs(d));
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec2 p = place.xz;
	vec2 q = abs(p);
	float aa = clamp(0.48*length(fwidth(p)),0.002,0.075);
	vec2 tile = fract(p*0.5);
	vec2 seams = min(tile,1.0-tile)*2.0;
	float joint = min(seams.x,seams.y);
	float fine = hash2(floor(p*23.0));
	float tone = 0.38*hash2(floor(p*0.5))+0.29*hash2(floor(p*5.))+0.33*fine;
	float distance_x = 12.-q.x;
	float distance_z = 10.-q.y;
	float edge = min(distance_x,distance_z);
	// A clipped border around the promenade, with foliate inlays like
	// the turned edges of a page. There is no ring beneath the boss.
	float inset = min(edge,(distance_x+distance_z-2.62)*0.7071);
	float ribbon = 1.-smoothstep(0.42-aa,0.42+aa,abs(inset-1.76));
	float leaf_line = min(abs(distance_x-1.76),abs(distance_z-1.76));
	float along = distance_x < distance_z ? p.y : p.x;
	float u = abs(fract(along*0.5)-0.5)*2.;
	float diagonal = abs(inset-1.76);
	float leaf = length(vec2(u*0.45,diagonal*1.4));
	float rail = max(line(diagonal-0.418,0.018,aa),line(diagonal-0.356,0.006,aa));
	rail = max(rail,line(edge-0.185,0.019,aa));
	rail = max(rail,ribbon*line(u+1.75*leaf_line-0.63,0.009,aa)*0.62);
	float accent = line(leaf-0.19,0.012,aa)*ribbon;
	// Parallel fine metal rules on the aisle. The steps of the cut
	// are square on the tile grid and split when the flag is destroyed.
	float way = min(3.91-q.y,min(8.12-q.x,(10.13-q.x-q.y)*0.7071));
	rail = max(rail,line(way-0.065,0.014,aa)*0.66);
	rail = max(rail,line(way+0.056,0.006,aa)*0.46);
	vec3 center = mix(vec3(0.052,0.047,0.083),vec3(0.142,0.135,0.19),tone);
	vec3 wine = mix(vec3(0.062,0.029,0.056),vec3(0.184,0.084,0.117),tone);
	vec3 slate = mix(center*0.81,center,smoothstep(-0.05,0.07,way));
	slate = mix(slate,wine,ribbon);
	float inner = line(joint-0.064,0.006,aa);
	slate += vec3(0.015,0.014,0.021)*inner;
	vec3 bronze = mix(vec3(0.276,0.16,0.094),vec3(0.51,0.342,0.174),fine);
	slate = mix(slate,bronze,rail);
	slate = mix(slate,vec3(0.276,0.296,0.349),accent);
	slate *= 0.26+0.74*smoothstep(0.008,0.032+aa,joint);
	// Broken bands of moonlight through the side windows. The mullions
	// remain stationary while the light changes very slightly behind them.
	float bx = abs(fract((p.x+q.y*0.36)/4.8+0.5)-0.5)*4.8;
	float bay = (1.0-smoothstep(1.77,1.96,bx))*smoothstep(1.2,6.2,q.y);
	bay *= 1.0-smoothstep(7.45,9.83,q.y);
	bay *= 0.24+0.76*smoothstep(0.025,0.14,abs(bx-0.705));
	float highlights = bay*(0.46+tone*0.4)*(0.94+0.06*sin(TIME*0.15+p.x));
	vec3 moon = mix(vec3(0.124,0.131,0.314),vec3(0.19,0.062,0.156),smoothstep(0.1,1.1,bx));
	ALBEDO = slate + moon*highlights*0.32;
	EMISSION = moon*highlights*0.14 + rail*bronze*0.076;
	METALLIC = 0.48*rail;
	ROUGHNESS = 0.81-rail*0.24-highlights*0.11;
	SPECULAR = 0.18;
}
