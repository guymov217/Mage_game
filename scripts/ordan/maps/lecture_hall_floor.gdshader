shader_type spatial;
render_mode cull_disabled;
varying vec3 pos;

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

float band(float d, float w) {
	float aa = max(0.002, fwidth(d) * 0.55);
	return 1.0 - smoothstep(w-aa,w+aa,abs(d));
}

void fragment() {
	vec2 p = pos.xz;
	vec2 q = vec2(p.x+p.y,p.x-p.y)*0.70710678;
	vec2 cell = floor(q);
	float flip = mod(cell.x + cell.y,2.0);
	float grain = mix(q.x,q.y,flip);
	float laminae = abs(fract(grain*3.0+0.5)-0.5);
	float joint = min(abs(fract(q.x+0.5)-0.5),abs(fract(q.y+0.5)-0.5));
	float vein = sin(grain*33.0+1.4*sin(q.x*4.3+q.y*1.9)+sin(q.x*7.0));
	vec3 stone = mix(vec3(0.132,0.097,0.101),vec3(0.087,0.075,0.092),flip);
	stone *= 1.0 + vein*0.035 - 0.12*band(laminae,0.014) - 0.12*band(joint,0.005);

	// A quiet exam floor, the more elaborate inlay reserved for the perimeter.
	vec2 edge = vec2(12.0,10.0)-abs(p);
	float d = min(edge.x,edge.y);
	float frame = smoothstep(1.12,1.14,d)*(1.0-smoothstep(1.80,1.82,d));
	vec3 trim = vec3(0.33,0.194,0.105);
	float run = edge.x<edge.y ? p.y : p.x;
	float diamond = abs(fract(run)-0.5)+abs(d-1.47);
	stone = mix(stone,vec3(0.055,0.037,0.049),frame);
	stone = mix(stone,trim,frame*band(diamond-0.28,0.021));
	float line = max(band(d-1.17,0.036),band(d-1.77,0.036));
	stone = mix(stone,trim,max(line,band(d-1.9,0.012)));
	float stripe = abs(fract((p.x+p.y*0.35)/2.0)-0.5);
	float sun = smoothstep(4.3,8.5,abs(p.y)) * smoothstep(0.05,0.13,stripe);
	stone *= mix(vec3(1.0),vec3(1.56,1.32,1.08),sun);

	vec2 seam = abs(fract(p*0.5+0.5)-0.5);
	float gap = band(min(seam.x,seam.y),0.003);
	ALBEDO = mix(stone,vec3(0.023,0.017,0.02),0.8*gap);
	ROUGHNESS = 0.62+gap*0.24;
}
