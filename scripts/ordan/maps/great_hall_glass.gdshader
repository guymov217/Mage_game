shader_type spatial;
render_mode unshaded, cull_disabled;

float lead(float d, float w){
	float aa = max(0.0005,fwidth(d)*0.6);
	return 1.0-smoothstep(w-aa,w+aa,abs(d));
}

void fragment(){
	vec2 p = (UV-0.5)*2.0;
	float r = length(p);
	if(r>1.0){discard;}
	float angle = atan(p.y,p.x+0.00001);
	float fan = cos(angle*8.0);
	float petal = length(vec2(0.68-r,0.29*sqrt(max(0.0,1.0-fan))));
	float ring = abs(fract(r*7.5)-0.5);
	float spokes = r*sin(angle*8.0);
	float leaded = max(lead(spokes,0.006),lead(ring,0.026));
	leaded = max(leaded,lead(petal-0.24,0.015));
	float lace = max(lead(r-0.31-0.043*fan,0.018),lead(r-0.925,0.020));
	vec3 sky = mix(vec3(0.095,0.25,0.36),vec3(0.77,0.36,0.18),0.5+0.5*p.y);
	vec3 pane = mix(sky,vec3(0.87,0.56,0.25),0.74*(1.0-smoothstep(0.225,0.251,petal)));
	pane = mix(vec3(1.21,0.89,0.50),pane,smoothstep(0.13,0.42,r));
	pane = mix(pane,vec3(0.069,0.059,0.075),leaded);
	ALBEDO = mix(pane,vec3(0.84,0.62,0.31),lace);
}
