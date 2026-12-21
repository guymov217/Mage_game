shader_type spatial;
render_mode cull_disabled, unshaded;

// Hand-set leaded glass. The flame's silhouette is read on the deep
// blue lower centre. The pale eye inlays sit high and well off axis.
uniform bool great_window = false;

float seed(vec2 p) {
	vec3 h = fract(p.xyx * vec3(0.103,0.109,0.137));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.z)*h.y);
}
float line(float d, float w, float aa) {
	return 1.0 - smoothstep(w,w + aa,abs(d));
}
float pane(float d, float aa) {
	return 1.0 - smoothstep(-aa,aa,d);
}

vec3 long_glass(vec2 p, float aa) {
	float x = p.x;
	float y = p.y;
	// A small three-lancet window behind each of the reading desks.
	float lane = x*1.5+0.5;
	float u = abs(fract(lane)-0.5);
	float height = 0.97-step(1.0,lane)*0.115;
	float frame = max(max(u-0.431,y-height+0.315*u),0.034-y);
	vec3 cold = vec3(0.068,0.118,0.263);
	vec3 rose = vec3(0.193,0.077,0.176);
	float area = smoothstep(0.04,0.64,y);
	float diamond = abs(fract((1. + u*2.0) + y * 8.) - 0.5);
	float diamond2 = abs(fract((1. - u*2.0) + y * 8.) - 0.5);
	float tracery = max(line(diamond,0.025,aa*7.),line(diamond2,0.025,aa*7.));
	float spine = abs(u-0.322-0.047*sin(y*19.));
	vec3 glass = mix(cold,rose,smoothstep(0.52,0.94,y+u*0.21));
	glass += vec3(0.093,0.180,0.209)*exp(-4.0*u);
	glass = mix(glass,vec3(0.35,0.258,0.206),line(spine,0.014,aa));
	glass *= (1.0-0.65*tracery)*(0.22+0.63*area);
	vec3 backing = vec3(0.014,0.011,0.031);
	vec3 result = mix(backing,glass,pane(frame,aa));
	return mix(result,vec3(0.186,0.136,0.108),line(frame+0.017,0.005,aa));
}

vec3 wings(vec2 p, float aa) {
	float x = p.x;
	float y = p.y;
	vec2 wing = vec2(x,1.40*(y-0.481));
	float d = length(wing);
	float phi = atan(wing.y,max(x,0.0001));
	float top = 0.512+0.422*sqrt(x)+0.036*sin(x*3.53);
	float underside = 0.438+0.086*pow(x,3.0)+0.012*cos(31.*x);
	float tip = 0.93-1.68*pow(abs(y-0.88),2.4);
	float fore = max(max(x-tip,0.043-x),max(y-top,underside-y));
	float base = 0.445-0.413*sqrt(x)+0.061*sin(8.95*x);
	float hind = max(max(0.039-x,x-0.69),max(y-underside+0.027,base-y));
	float rim = min(fore,hind);
	// Fan-shaped lights, separated by real dark cames. Each panel
	// receives its own slight change of colour and density.
	float ribs = phi*4.1+0.27*cos(d*5.0);
	float arc = d*5.2+0.48*cos(phi*6.1);
	float foil = 0.79+0.45*seed(floor(vec2(ribs,arc)));
	float divider = min(abs(fract(ribs)-0.5),abs(fract(arc)-0.5));
	float lead = line(divider,0.017,aa*4.0);
	vec3 violet = vec3(0.119,0.079,0.292);
	vec3 azure = vec3(0.061,0.215,0.348);
	vec3 dawn = vec3(0.357,0.174,0.236);
	vec3 pigment = mix(violet,azure,smoothstep(0.12,0.85,d));
	pigment = mix(pigment,dawn,smoothstep(0.60,0.96,y));
	pigment *= (0.47+0.48*smoothstep(0.23,0.58,x))*foil;
	pigment *= 1.0-0.87*lead;
	vec3 silver = vec3(0.377,0.342,0.438);
	vec3 amber = vec3(0.40,0.238,0.125);
	pigment = mix(pigment,silver,line(rim+0.042,0.007,aa)*0.65);
	pigment = mix(pigment,amber,line(rim+0.017,0.005,aa));
	// Opal roundels and teardrop surrounds are part of the window,
	// deliberately kept clear of the live colony's lamp and threads.
	vec2 opal = (p-vec2(0.651,0.679))*vec2(1.,1.46);
	float oval = length(opal);
	float iris = length(opal - vec2(0.021,0.019));
	pigment = mix(pigment,vec3(0.039,0.025,0.106),pane(oval-0.106,aa));
	pigment = mix(pigment,amber,line(oval-0.113,0.007,aa));
	pigment = mix(pigment,silver,line(oval-0.089,0.004,aa));
	pigment = mix(pigment,vec3(0.24,0.435,0.548),pane(iris-0.051,aa));
	pigment = mix(pigment,vec3(0.074,0.099,0.194),pane(iris-0.029,aa));
	// Deep cobalt tesserae between the wings.
	vec2 leaded = vec2(x+y*1.42,x-y*1.42)*6.71;
	vec2 grid = abs(fract(leaded)-0.5);
	float pane_k = 0.55+0.65*seed(floor(leaded));
	vec3 night = mix(vec3(0.009,0.011,0.032),vec3(0.064,0.061,0.14),smoothstep(0.1,1.,y))*pane_k;
	night *= (1.-0.69*line(min(grid.x,grid.y),0.023,aa*6.));
	vec3 color = mix(night,pigment,pane(rim,aa));
	color = mix(color,vec3(0.012,0.013,0.029),line(rim,0.009,aa));
	color = mix(color,amber,line(rim-0.013,0.003,aa)*0.69);
	// The high moon is a pale crescent, inlaid into a single pane.
	vec2 q = vec2(x,(y-0.835)*1.405);
	float r = length(q);
	float disc = pane(r-0.117,aa);
	color = mix(color,vec3(0.062,0.071,0.168),disc);
	float crescent = pane(r-0.078,aa)*(1.0-pane(length(q-vec2(0.0,0.042))-0.082,aa));
	color = mix(color,vec3(0.612,0.62,0.712),crescent);
	color = mix(color,silver,line(r-0.111,0.004,aa));
	color = mix(color,amber,line(r-0.126,0.003,aa));
	float frame = max(line(x-0.956,0.008,aa),line(y-0.966,0.008,aa));
	return mix(color,vec3(0.098,0.072,0.071),frame);
}

void fragment() {
	vec2 p = vec2(abs(2.0*UV.x-1.0),1.0-UV.y);
	float aa = clamp(0.48*length(fwidth(p)),0.0005,0.016);
	vec3 glass = great_window ? wings(p,aa) : long_glass(p,aa);
	float grit = seed(floor(UV*vec2(196.,148.)));
	float slow = 0.961+0.039*cos(7.0*p.x+4.0*p.y+TIME*0.19);
	ALBEDO = glass*(0.91+grit*0.18)*slow;
}
