shader_type spatial;
render_mode specular_schlick_ggx;
varying vec2 surface;
void vertex() {
	surface = VERTEX.xz;
}
void fragment() {
	vec2 uv = surface;
	float t = TIME;
	vec2 p = floor(uv*42.)/42.;
	float rad = length(p);
	float phi = atan(p.y,p.x+.001);
	float pulse = sin(rad*16.0-t*2.7+0.28*sin(phi*6.+t));
	float tide = .58*sin(p.x*9.+t*1.4)+.42*sin(p.y*18.+sin(p.x*14.+t*1.6));
	float stars = fract(sin(dot(floor(p*14.),vec2(61.51,88.03)))*13667.);
	float twinkle = step(.985,stars)*pow(.5+.5*sin(t*3.+phi*6.),3.);
	float crest = smoothstep(.60,1.,pulse)*(.50+.5*tide);
	float rim = smoothstep(1.82,2.06,rad);
	float moon = 1.-smoothstep(.08,.97,rad+.08*tide);
	vec3 light = vec3(.16,.78,.93);
	ALBEDO = vec3(.012,.077,.126)+light*.09*(pulse*.45+tide);
	EMISSION = vec3(.004,.046,.11)+light*(.54*crest+.63*rim+.31*moon+1.85*twinkle);
	ROUGHNESS = .23;
	METALLIC = .32;
	NORMAL_MAP = vec3(.50+.07*tide,.50+.07*pulse,1.);
}
