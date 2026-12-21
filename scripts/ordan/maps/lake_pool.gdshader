shader_type spatial;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment(){
	vec2 p = floor(world.xz*72.0)/72.0;
	float wave = sin(p.x*17.+TIME*4.+sin(p.y*11.0+TIME*2.2)) * cos(p.y*32.+TIME);
	float edge = max(abs(UV.x-.5), abs(UV.y-.5))*2.0;
	float foam = smoothstep(0.88,1.0,edge+0.07*wave);
	ALBEDO = vec3(0.006,0.041,0.082) + foam*vec3(.24,.6,.75);
	EMISSION = vec3(.012,.18,.25)*(foam+.15*wave+.2);
	NORMAL = normalize(NORMAL+vec3(wave*.05,.015,wave*.08));
	ROUGHNESS = .18;
	SPECULAR = .55;
}
