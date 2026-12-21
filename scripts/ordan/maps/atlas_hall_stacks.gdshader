shader_type spatial;
render_mode cull_disabled;

// Nine courses of embossed spines between the actual wooden shelves.
// A few missing volumes and small slants break up the title bands.
varying float shelf_id;
float hash2(vec2 p) {
	vec3 h = fract(p.xyx*vec3(0.1031,0.11369,0.13787));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.z)*h.y);
}
void vertex() {
	vec3 p = MODEL_MATRIX[3].xyz;
	shelf_id = dot(p,vec3(3.4,2.7,13.42));
}
void fragment() {
	float row = floor((1.-UV.y)*9.0);
	float y = fract((1.-UV.y)*9.0);
	float line = row+shelf_id;
	float x = UV.x*(26.0+floor(hash2(vec2(line))*9.0));
	x += y*0.13*cos(1.26*line)+hash2(vec2(line));
	vec2 id = vec2(floor(x),line);
	float variant = hash2(id);
	float height = 0.98-0.31*hash2(id+2.6);
	float side = abs(fract(x)-0.5);
	float k = y/height;
	float volume = (1.-smoothstep(0.41,0.49,side))*(1.-smoothstep(0.96,1.,k))*step(0.037,variant);
	vec3 cover = vec3(0.226,0.061,0.052);
	if (variant>0.27) { cover = vec3(0.059,0.153,0.164); }
	if (variant>0.46) { cover = vec3(0.224,0.104,0.049); }
	if (variant>0.64) { cover = vec3(0.117,0.095,0.174); }
	if (variant>0.83) { cover = vec3(0.30,0.196,0.117); }
	cover *= (0.60 + 0.54*hash2(id+6.1))*(1.-1.97*side*side);
	float trim = 1.-smoothstep(0.013,0.035,abs(abs(k-0.49)-0.33));
	float plate = step(side,0.263)*step(abs(0.63-k),0.097)*step(0.54,hash2(id+9.9));
	cover = mix(cover,vec3(0.5,0.295,0.109),max(trim,plate));
	float sunlight = 0.51+0.49*smoothstep(0.,0.3,sin(UV.x*3.14159));
	vec3 tint = mix(vec3(0.014,0.008,0.012),cover,volume)*sunlight;
	ALBEDO = tint;
	ROUGHNESS = 0.81;
	EMISSION = tint*0.29;
}
