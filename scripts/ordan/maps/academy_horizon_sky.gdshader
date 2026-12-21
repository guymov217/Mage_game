shader_type sky;
render_mode use_debanding;

// Painted moonlight. Projected noise is continuous over north and both poles.
uniform vec3 moon_direction = vec3(0.673, 0.510, -1.0);
uniform float moon_radius = 0.043;

float salt(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(salt(i), salt(i+vec2(1,0)), f.x),
	           mix(salt(i+vec2(0,1)), salt(i+vec2(1,1)), f.x), f.y);
}

float stars(vec2 p, float size) {
	vec2 id = floor(p);
	float r = salt(id);
	vec2 uv = abs(fract(p) - vec2(0.28 + 0.43*salt(id+43.5), 0.29 + 0.39*salt(id-1.36)));
	float k = 0.68 + 0.26*sin(TIME*(0.6+r)+r*392.0);
	float point = 1.0 - smoothstep(0.0, size*(0.52+r),length(uv));
	float rays = max(0.0, 1.0 - (max(uv.x,uv.y)+6.5*min(uv.x,uv.y))/(size*3.7));
	return k*(point + step(0.97,r)*rays*rays) * smoothstep(0.80,1.0,r);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 light_dir = normalize(moon_direction);
	float gap = length(light_dir-d);
	float h = max(0.0,d.y);
	float berry = 0.5+0.5*sin(d.x*3.2+d.z*2.5);
	vec3 dusk = mix(vec3(0.049,0.126,0.235),vec3(0.192,0.09,0.217), berry);
	vec3 col = mix(dusk, vec3(0.018,0.029,0.103), smoothstep(0.05,0.5,h));
	col = mix(col,vec3(0.0028,0.006,0.029),smoothstep(0.32,0.94,h));
	col += vec3(0.085,0.105,0.174)*exp(-gap*4.7);
	col = mix(vec3(0.009,0.014,0.036),col,smoothstep(-0.21,0.06,d.y));
	if (!AT_CUBEMAP_PASS && d.y > 0.0) {
		// A loose curved ribbon. Its vertical threads are keyed to azimuth.
		vec2 a = d.xz / max(0.02,length(d.xz));
		float tide = TIME * 0.038;
		float sweep = sin(a.x*4.1+a.y*2.6+tide);
		float fold = sin(a.y*7.3-a.x*5.5+tide*0.7);
		float y = h - (0.394 + 0.108*sweep + 0.042*fold);
		float veil = smoothstep(-0.033,0.011,y)*exp(-max(y,0.0)*12.0);
		float strands = grain(a*51.0+tide*2.1+y*2.8);
		float width = 0.24+0.76*grain(a*3.2-tide);
		col += mix(vec3(0.005,0.098,0.078),vec3(0.052,0.023,0.137),smoothstep(0.018,0.19,y))
		      * veil * width * (0.56+0.68*strands);
		vec2 dome = d.xz/(1.0+h);
		float spark = stars(dome*79.0,0.083)*0.59 + stars(dome*33.0+41.0,0.057)*1.7;
		col += vec3(0.83,0.91,1.0)*spark*smoothstep(0.10,0.39,h);

		// Warm limb and a few overlapping pools of ochre on the face.
		float r = gap/moon_radius;
		col += vec3(0.52,0.36,0.17)*exp(-max(0.0, r-1.0)*2.45);
		if (r<1.03) {
			vec2 p = vec2(dot(d,normalize(cross(light_dir,vec3(0,1,0)))),d.y-light_dir.y)/moon_radius;
			float pools = 0.68*grain(p*3.1)+0.32*grain(p*7.7);
			vec3 pearl = vec3(1.88,1.59,1.02)*(1.0-0.25*smoothstep(0.52,0.64,pools)-0.15*r*r);
			col = mix(col,pearl,1.0-smoothstep(0.979,1.008,r));
		}
		// Wind-streaked high cloud. Highlights only on the rim facing the moon.
		vec2 field = d.xz / (h+0.16) * 3.0 + vec2(TIME*0.012,0.0);
		vec2 q = vec2(field.x,field.y*2.65);
		float haze = grain(q)*0.61 + grain(q*2.18+11.7)*0.25 + grain(q*4.37)*0.14;
		float wisp = smoothstep(0.545,0.745,haze)*(1.0-smoothstep(0.30,0.61,h));
		vec3 silver = vec3(0.061,0.079,0.151)+vec3(0.27,0.21,0.25)*(1.0-wisp)*exp(-3.6*gap);
		col = mix(col,silver,wisp*0.6);
	}
	COLOR = col;
}
