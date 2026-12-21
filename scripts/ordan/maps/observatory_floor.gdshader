shader_type spatial;
render_mode cull_disabled;
// World-space seams cross the slab mesh and the outer granite apron.
// Density rises towards the drop. The middle stays quiet behind spell tells.
uniform float radius = 13.0;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

float grain(vec2 p) {
	vec3 a = fract(p.xyx*vec3(.1031,.11369,.13787));
	a += dot(a, a.yzx+19.19);
	return fract((a.x+a.z)*a.y);
}

float thread(float d, float width, float aa) {
	return 1.0 - smoothstep(width,width+aa,abs(d));
}

void fragment() {
	vec2 p = place.xz;
	float r = length(p);
	float aa = clamp(length(fwidth(p))*.51,.003,.077);
	float rim = radius-r;
	float angle = atan(p.y,p.x+.00001) / 6.2831853;
	vec2 tile = p*.5;
	float slab = grain(floor(tile));
	vec2 uv = min(fract(tile),1.-fract(tile))*2.;
	float seam = min(uv.x,uv.y);
	vec2 cell = floor(p*17.);
	float stone = .50*grain(cell)+.32*grain(floor(cell*.37))+.18*grain(floor(cell*.13));
	vec3 blue = mix(vec3(.026,.046,.087),vec3(.093,.125,.168),slab*.50+stone*.5);
	if (rim<2.45) {
		blue = mix(blue,vec3(.055,.076,.105),.29);
		seam = min(abs(fract(angle*64.)-.5)*1.15,abs(fract(rim*2.)-.5)*.5);
	}
	blue *= .54+.46*smoothstep(.01,.015+aa,seam);
	blue += .025*thread(seam-.034,.006,aa);
	// Brass compass rays alternate in length and taper to a point.
	float ray = abs(fract(angle*8.+.5)-.5)*.785398*r;
	float spoke = max(ray-(.31-r*.038), abs(r-4.45)-3.45);
	float inlay = thread(spoke,.012,aa)*.56;
	inlay += thread(r-1.17,.015,aa)+thread(r-1.26,.018,aa);
	inlay += thread(r-(7.82-.24*cos(50.26548*angle)),.012,aa);
	inlay += thread(rim-1.16,.035,aa)+thread(rim-1.28,.013,aa);
	float ticks = thread(fract(angle*144.)-.5,.044,aa*1.66);
	inlay += ticks*(1.-smoothstep(.18,.205,abs(rim-.90)));
	inlay = clamp(inlay,0.,1.);
	vec3 brass = mix(vec3(.22,.123,.054),vec3(.52,.352,.132),stone);
	// Paired inward chevrons warn of the lip even without colour.
	float v = abs(fract(36.*angle+.5)-.5);
	float arrow = thread(.85-rim-v*.77,.042,aa)*(1.-smoothstep(.28,.32,v));
	float edge = max(arrow,max(thread(rim-.11,.066,aa), thread(rim-.24,.015,aa)));
	edge *= smoothstep(-.025,0.,place.y);
	vec3 gold = vec3(1.,.47,.09);
	ALBEDO = mix(mix(blue, brass, inlay), gold, edge);
	ROUGHNESS = mix(.82,.53,inlay);
	SPECULAR = .29;
	METALLIC = .33*inlay;
	EMISSION = gold*edge*(.98+.18*cos(TIME*2.2)) + brass*inlay*.075;
}
