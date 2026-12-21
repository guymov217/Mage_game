shader_type sky;
render_mode use_debanding;

void sky(){
	vec3 d = EYEDIR;
	float h = max(0.,d.y);
	float a = atan(d.z,d.x);
	vec3 sky_color = mix(vec3(.125,.268,.415),vec3(.008,.024,.091),smoothstep(0.01,0.55,h));
	float ridge = h - 0.255 - 0.053*sin(a*5.+TIME*.18) - 0.02*sin(a*11.-TIME*.22);
	float taper = smoothstep(-.045,.045,ridge) * (1.-smoothstep(.04,.35,ridge));
	float folds = .54+.24*sin(a*36.+h*12.+TIME*.37)+.15*sin(89.*a+sin(7.*a)+h*23.);
	vec3 curtain = mix(vec3(.024,.86,.61),vec3(.26,.085,.48),smoothstep(0.,.23,ridge));
	sky_color += taper * (.2+.8*folds) * (.5+.4*cos(a*3.)) * curtain;
	vec3 lunar = normalize(vec3(.96,.27,-.25));
	float moon = length(d-lunar);
	sky_color += vec3(.52,.78,1.0) * (1.9*(1.-smoothstep(.035,.036,moon))+.4*exp(-13.*moon));
	if(!AT_CUBEMAP_PASS){
		vec3 q = floor(d*410.);
		float stars = fract(sin(dot(q,vec3(32.6,46.12,143.81)))*7142.);
		sky_color += smoothstep(.995,1.,stars)*smoothstep(.045,.4,h)*.55;
	}
	COLOR = mix(vec3(.02,.047,.095),sky_color,smoothstep(-.10,.015,d.y));
}
