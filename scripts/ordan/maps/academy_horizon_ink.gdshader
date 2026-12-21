shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

// Single opaque colour mesh. UV.x encodes masonry (0), flame (1),
// and distance from a pennant's pole (2..3). UV.y is a stable phase.
varying vec3 ink;

void vertex() {
	float flag = max(0.0,UV.x-2.0);
	VERTEX.y += flag * 0.43*sin(1.76*TIME+UV.y-4.0*flag);
	VERTEX.z += flag * 0.55*sin(1.87*TIME+UV.y-5.0*flag);
	float pane = 1.0-step(0.25,abs(UV.x-1.0));
	float pulse = 1.05+0.36*sin(TIME*1.86+UV.y)+0.17*sin(TIME*3.71-UV.y);
	float dist = distance(CAMERA_POSITION_WORLD,(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz);
	float mist = 0.33*smoothstep(55.0,191.0,dist)*(1.0-smoothstep(4.0,42.0,VERTEX.y));
	ink = mix(COLOR.rgb*mix(1.0,pulse,pane),vec3(0.050,0.061,0.125),mist);
}

void fragment() {
	ALBEDO = ink;
}
