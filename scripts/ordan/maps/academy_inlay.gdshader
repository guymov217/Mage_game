shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// World-space modules in metres. Matching the actual doors keeps the
// original wayfinding useful even after a banner or pillar is broken.
uniform bool hall = false;
varying vec2 plan;
void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	plan = vec2(p.x,-p.z);
}
float salt(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	p3 += dot(p3,p3.yzx + 33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float line(float d,float width,float aa) {
	return 1.0-smoothstep(width-aa,width+aa,abs(d));
}
float route(vec2 p,vec2 b) {
	return length(p-b*clamp(dot(p,b)/dot(b,b),0.0,1.0));
}
void fragment() {
	vec2 p=plan;
	vec2 az=abs(p);
	float aa=clamp(0.46*length(fwidth(p)),0.004,0.14);
	vec2 stone=p*vec2(.78,1.12);
	stone.x+=0.5*mod(floor(stone.y),2.0);
	float grain=salt(floor(p*32.0));
	float variation=salt(floor(stone));
	vec2 uv=fract(stone);
	vec2 pin=min(uv,1.0-uv)*vec2(1.28,0.89);
	float seam=min(pin.x,pin.y);
	float joint=line(seam,.012,aa);
	float bevel=line(seam-.026,.011,aa);
	float edge=abs(az.x-(hall?11.95:9.34));
	float metal=0.0;
	float enamel=0.0;
	float shine=0.0;
	float nap=0.0;
	float ink=0.0;
	vec3 tile=mix(vec3(.084,.112,.167),vec3(.215,.209,.230),variation*.79);
	float ring=0.0;
	if (!hall) {
		// Low border at the colonnade, swept with checker-cut blue granite.
		tile*=mix(1.,.53,smoothstep(8.9,9.52,az.x));
		float edge_y=min(abs(p.y+1.25),abs(p.y-18.0));
		float col=min(edge,edge_y);
		ink=line(col,.195,aa);
		metal=line(col-.165,.018,aa);
		float route_d=min(route(p,vec2(0.,19.)),min(route(vec2(az.x,p.y),vec2(13.,8.)),
				min(route(vec2(az.x,p.y),vec2(10.,-3.)),route(p,vec2(12.6,.4)))));
		ink=max(ink,line(route_d,.128,aa));
		metal=max(metal,max(line(route_d,.029,aa),.57*line(route_d-.12,.012,aa)));
		shine=.68*line(route_d,.029,aa);
		float border=abs(az.x-2.08);
		float repeat_y=abs(mod(p.y+.54,1.08)-.54);
		if(p.y>0.35) {
			ink=max(ink,line(border,.18,aa));
			metal=max(metal,max(line(border-.157,.012,aa),line(border+repeat_y*.62-.095,.018,aa)));
			enamel=line(border+repeat_y*.62,.052,aa);
		}
		ring=length(p);
		if (ring < 1.44) {
			ink=1.;
			metal=max(line(ring-1.32,.038,aa),line(ring-1.15,.015,aa));
			float mark=min(abs(length(p-vec2(0,.2))-.44),route(p,vec2(0,-.76)));
			metal=max(metal,line(mark,.045,aa));
			shine=.78*metal;
			enamel=line(az.x+abs(p.y-.21),.17,aa);
		}
	} else {
		// A woven runner parts around the reflecting basin. Preserve the
		// dashed brass paths to the board, portals and the duelling pedestals.
		float q=length(p-vec2(0.,33.5));
		float carpet=min(az.x-2.23,q-3.32);
		float offset=abs(mod(p.y+.58,1.16)-.58);
		float angle=abs(mod(atan(p.y-33.5,p.x+.0001)*3.14+.58,1.16)-.58);
		offset=mix(offset,angle,step(q-3.32,az.x-2.23));
		if(carpet<0. && p.y<47.5) {
			nap=1.;
			tile=mix(vec3(.125,.012,.038),vec3(.29,.036,.066),.48+.12*sin(p.y*2.1));
			float weave = abs(mod(p.y+.7,1.4)-.7)+abs(mod(p.x+.7,1.4)-.7);
			tile*=1.-.17*line(weave-.7,.06,aa);
			float ribbon=abs(carpet+.314);
			metal=max(line(carpet+.08,.03,aa),line(carpet+.55,.022,aa));
			metal=max(metal,max(line(ribbon-.194,.013,aa),line(ribbon+offset*.64-.184,.033,aa)));
			enamel=line(ribbon+offset*.64,.082,aa);
			if(q>3.45){
				float drop=az.x+abs(mod(p.y-26.8+1.4,2.8)-1.4);
				metal=max(metal,.65*line(drop-.27,.025,aa));
				shine=line(drop,.095,aa);
			}
		}
		if (carpet>.0) {
			float paths=min(route(vec2(az.x,p.y)-vec2(0,30),vec2(4.5,14)),
				min(route(p-vec2(-2.2,26.5),vec2(-11.3,11.5)),route(p-vec2(2.2,26.5),vec2(8.8,7.5))));
			metal=max(line(edge,.027,aa),line(paths,.044,aa)*step(.32,fract(p.y*2.+p.x*.7)));
		}
	}
	// Wind rose made of eight pairs of differently cut stone facets.
	vec2 compass=p-vec2(0,8.5);
	float r=length(compass);
	if (!hall && r<3.16) {
		float theta=atan(compass.y,compass.x+.0001);
		float sector=mod(theta+.3926991,.7853982)-.3926991;
		float spoke=abs(sin(sector))*r;
		float reach=mix(1.62,2.32,step(0.,cos(theta*4.)));
		float blade=spoke+.42*(r/reach-1.);
		ink=1.;
		shine=0.;
		metal=max(line(r-3.03,.036,aa),line(r-2.86,.016,aa));
		metal=max(metal,max(line(r-2.45,.036,aa),line(r-1.58,.018,aa)));
		float tick=abs(fract(theta*15.2788745+.5)-.5);
		metal=max(metal,line(tick,.085,aa*4.)*line(r-2.65,.10+cos(theta*24.)*.05,aa));
		enamel=line(r-2.66,.164,aa)*.45;
		if (blade<0.) {
			metal=sector<0.?.87:.41;
			enamel=sector<0.?0.:.70;
		}
		metal=max(metal,max(line(blade,.022,aa),line(r-.49,.041,aa)));
		if (r<.446) {
			metal=0.;
			enamel=1.;
			metal=line(abs(compass.x)+abs(compass.y)-.29,.038,aa);
		}
		shine=.58*metal+.29*line(r-2.45,.039,aa)+.32*enamel;
	}
	tile*=1.+(.074-.074*2.*grain);
	tile*=1.+(bevel*.28-joint*.72)*(1.-nap);
	tile=mix(tile,vec3(.026,.046,.081)*(.82+.26*variation),ink);
	tile=mix(tile,vec3(.018,.236,.247),enamel);
	vec3 gold=mix(vec3(.57,.255,.086),vec3(.89,.58,.23),variation*.46+grain*.26);
	ALBEDO=mix(tile,gold,metal);
	ROUGHNESS=mix(mix(.47+.17*variation,.92,nap),.32,metal);
	METALLIC=mix(.05,.56,metal);
	float drift=1.-.4*abs(sin(p.y*.88-TIME*1.1));
	EMISSION=gold*(.14*metal+.37*shine*drift)+vec3(.008,.102,.112)*enamel;
}
