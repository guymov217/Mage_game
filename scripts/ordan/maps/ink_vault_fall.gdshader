shader_type spatial;
render_mode cull_disabled, unshaded;
varying float phase;

float noise2d(vec2 q) {
	vec3 h = fract(q.xyx*vec3(0.1031,0.11369,0.13787));
	h += dot(h,h.yzx+19.19);
	return fract((h.x+h.z)*h.y);
}
void vertex() {
	phase = dot(MODEL_MATRIX[3].xz,vec2(1.98,0.79));
	float t = TIME*1.61;
	VERTEX.z += 0.045*sin(19.5*UV.x+8.0*UV.y-t+phase)*UV.y;
	VERTEX.x += (0.033*sin(10.2*UV.y-1.4*t)+0.023*cos(4.0*UV.y-2.7*t))*UV.y;
}
void fragment() {
	vec2 uv = UV;
	float y = uv.y-TIME*0.32;
	float flow = sin(y*7.1+phase+5.0*uv.x);
	float x = uv.x+flow*0.018+0.067*sin(4.*y+7.*uv.x+phase)*uv.y;
	float rim = abs(x-0.5);
	if (rim>0.488+0.012*cos(floor(uv.y*49.0)*flow)) { discard; }
	float streak = pow(max(0.0,cos(x*46.17+sin(y*6.1+phase))),8.0);
	float thread = 1.0-smoothstep(0.014,0.044,abs(fract(3.0*x+0.093*flow)-0.5));
	float dew = noise2d(floor(vec2(x*32.0,y*26.0)));
	vec3 ink = mix(vec3(0.004,0.012,0.025),vec3(0.018,0.094,0.139),streak);
	float glint = smoothstep(0.42,0.5,rim)+smoothstep(0.87,0.98,uv.y)*dew;
	float gold = thread*(0.54+0.42*cos(y*4.0+phase));
	ALBEDO = ink+vec3(0.082,0.319,0.354)*glint+vec3(0.62,0.309,0.07)*gold;
}
