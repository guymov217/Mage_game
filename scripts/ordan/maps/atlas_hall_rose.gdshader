shader_type spatial;
render_mode cull_disabled,unshaded;

// The circular window is made of amber, lapis and wine-red glass.
// Only the inner star-wheel moves. The radial leadwork is fixed.
float channel(float d,float w) {
	return 1.-smoothstep(w,w+0.005,abs(d));
}
void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	if (r>1.) { discard; }
	float a = atan(p.y,p.x+0.00001);
	float t = a*1.909859;
	float f = abs(fract(t+0.5)-0.5);
	float pane = abs(length(vec2(f*0.65,(r-0.674)*1.19))-0.155);
	float petal = abs(r-(0.585+0.184*cos(12.*a)));
	float segment = f*r;
	vec3 glass = mix(vec3(0.064,0.116,0.204),vec3(0.043,0.242,0.311),step(0.0,cos(a*6.)));
	if (r<0.82 && f<0.23) { glass=vec3(0.39,0.128,0.054); }
	if (r>0.818) { glass=mix(vec3(0.25,0.044,0.035),vec3(0.69,0.27,0.08),step(0.,sin(a*24.))); }
	float lead = max(channel(segment,0.012),channel(petal,0.008));
	lead = max(lead,channel(pane,0.007));
	float metal = max(channel(r-0.827,0.010),channel(r-0.943,0.008));
	metal = max(metal,channel(pane-0.031,0.007));
	if (r<0.427) {
		float ray = abs(fract((a+TIME*0.041)*1.27324+0.5)-0.5);
		float sun = r*(1.+4.*ray);
		glass = mix(vec3(1.31,0.72,0.17),vec3(0.021,0.069,0.186),step(0.386,sun));
		lead = channel(sun-0.386,0.022);
		metal = max(channel(r-0.395,0.011),channel(r-0.106,0.008));
		if (r<0.085) { glass = vec3(1.95,1.54,0.74); }
	}
	vec2 chip = floor(p*99.);
	float grit = fract(sin(dot(chip,vec2(11.63,49.56)))*42432.31);
	glass *= 0.83+0.21*grit;
	vec3 lit = mix(glass,vec3(0.026,0.013,0.029),lead);
	ALBEDO = mix(lit,vec3(1.07,0.61,0.182),metal);
}
