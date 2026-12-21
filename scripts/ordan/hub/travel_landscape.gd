extends RefCounted
## A cut-paper night panorama. Coordinates are in the title painter's 1600 x 900 space.
## Only light, mist, flags and sparks move. The skyline never swims with the clock.

const INK := Color("0b1126")
const SLATE := Color("192846")
const EDGE := Color("49607a")
const GOLD := Color("ffcb76")
const SNOW := Color("fff1ca")
const BLUE := Color("8cdeec")
const LEAF := Color("79e0ae")
const PROFILES := {
	"lecture": Color("8a455d"), "mirror": Color("367577"), "moth": Color("775478"), "ink": Color("388898"), "atlas": Color("b87568"), "academy": Color("647298"), "library": Color("a57178"),
	"greenhouse": Color("45958d"), "observatory": Color("7769a3"),
	"duel": Color("926078"), "practice": Color("59869b"),
	"maker": Color("b57162"), "league": Color("88638b"),
}


static func paint(c: Control, place: String, t: float) -> void:
	var dusk: Color = PROFILES.get(place, PROFILES.academy)
	_wash(c, 0, 558, Color("090f26"), Color("161a40"), Color("354467"), dusk)
	_wash(c, 558, 900, Color("354467"), dusk, INK, SLATE)
	_sky(c, dusk, t, place=="moth")
	_range(c, 536, 185, 0.0, dusk.lerp(SLATE,0.44))
	_mist(c, 498, t, Color(SNOW,0.12))
	_range(c, 600, 153, 1.6, dusk.lerp(SLATE,0.74))
	_mist(c, 574, t, Color(BLUE,0.11))
	# The long viaduct continues off both sides of the rock.
	for j in range(4,14):
		_arch(c, Vector2(j*126,536),126,118,Color("202c48"))
	for j in [0,1,2,3,4]:
		var x: int = [708,783,1379,1445,1517][j]
		_tower(c,Vector2(x,548),[0.42,0.28,0.51,0.68,0.34][j],t)
	_destination(c, place, t)
	_bank(c, t)
	# Darken the type side gently across the open valley, keeping the paper edge full bleed.
	_wash(c,0,900,Color(INK,0.93),Color(INK,0.0),Color(INK,0.99),Color(INK,0.0),0,975)
	_wash(c,652,900,Color(INK,0.0),Color(INK,0.0),Color("060b19"),Color("070d1e"))
	_sparks(c,t)


static func _wash(c: Control, a: float, b: float, tl: Color, tr: Color, bl: Color, br: Color,
		x0 := 0.0, x1 := 1600.0) -> void:
	c.draw_polygon(PackedVector2Array([Vector2(x0,a),Vector2(x1,a),Vector2(x1,b),Vector2(x0,b)]),
			PackedColorArray([tl,tr,br,bl]))


static func _cut(c: Control, xy: Array, ink: Color, at := Vector2.ZERO, s := 1.0) -> void:
	var points := PackedVector2Array()
	for i in range(0,xy.size(),2):
		points.append(at + Vector2(xy[i],xy[i+1])*s)
	c.draw_colored_polygon(points,ink)


static func _aura(c: Control, p: Vector2, r: float, tint: Color) -> void:
	for i in 6:
		c.draw_circle(p,r*(1.0-i*0.152),Color(tint,tint.a*(0.035+i*i*0.006)))


static func _star(c: Control, p: Vector2, r: float, tint: Color) -> void:
	# At the end of its life a spark is smaller than a pixel. Drawing
	# eight nearly coincident polygon vertices can defeat triangulation.
	if r < 1.8:
		c.draw_circle(p,0.62*r,Color(tint,tint.a*r/1.8),true,-1.0,true)
		return
	_cut(c,[-0.72,0,-0.12,-0.13,0,-1,0.12,-0.13,0.72,0,0.12,0.13,0,1,-0.12,0.13],tint,p,r)


static func _sky(c: Control, dusk: Color, t: float, moth := false) -> void:
	var moon := Vector2(1102,247) if moth else Vector2(1254,222)
	_aura(c,moon,495,Color(dusk.lightened(0.15),0.55))
	_aura(c,moon,237,Color(SNOW,0.52))
	for i in 139:
		var p := Vector2(350+fposmod(421.93*i,1240.0),17+fposmod(i*159.18,382.0))
		var k := 0.68+0.24*sin(t*1.4+i*6.78)
		if i % 13 == 0:
			_star(c,p,7.0*k,SNOW)
		else:
			c.draw_circle(p,1.1 if i%3 else 1.75,Color(BLUE,k),true,-1.0,true)
	var radius := 112 if moth else 89
	for i in 4:
		c.draw_arc(moon,radius+20+i*9,-2.98+i*1.32,-2.10+i*1.32,40,Color(SNOW,0.26),1.1,true)
	c.draw_circle(moon,radius,SNOW,true,-1.0,true)
	c.draw_circle(moon,radius-7,Color("ffdfaa"),false,1.6,true)
	_cut(c,[-86,-18,-54,-36,-62,-17,-33,0,-68,-7,-58,16,-86,5],Color(GOLD,0.32),moon)
	_cut(c,[18,36,52,13,43,36,69,27,42,62,-4,74,31,57],Color(GOLD,0.29),moon)
	for i in 3:
		var w := Vector2(1150+i*97+12*sin(i+t*0.15),260+i*25)
		_cut(c,[-322,13,-78,0,-101,-6,17,-4,78,-24,132,-14,207,-12,269,0,457,5,210,8,12,5],
				Color(SNOW,0.095),w)
	if moth:
		return
	# Swallows, visible as a few pen strokes over the moon.
	for i in 5:
		var p := Vector2(1194+i*27+6*sin(t*0.5+i*0.5),217+19*cos(i*2.5))
		var wing := 6*sin(t*3.4+i*1.7)
		_cut(c,[-14,wing,-5,-2,0,0,6,-5,14,wing-5,5,-2,0,4,-6,0],SLATE,p,0.52+i*0.085)


static func _range(c: Control, base: float, amplitude: float, phase: float, tint: Color) -> void:
	for i in range(-1,10):
		var x := 195.0*i+phase*70.0
		var h := amplitude*(1.04+0.43*cos(i*1.62+phase)+0.15*sin(i*4.64))
		var p := Vector2(x,base)
		_cut(c,[-223,0,-111,-0.53*h,-88,-0.53*h,-38,-0.83*h,-28,-0.81*h,4,-h,
				56,-0.63*h,73,-0.64*h,146,-0.28*h,229,0],tint,p)
		_cut(c,[4,-h,56,-0.63*h,73,-0.64*h,142,-0.30*h,62,-0.52*h,65,-0.47*h,
				21,-0.65*h,32,-0.54*h,-8,-0.72*h],tint.lightened(0.082),p)
		_cut(c,[-47,-0.78*h,-38,-0.83*h,-28,-0.81*h,4,-h,43,-0.73*h,5,-0.86*h,
				-4,-0.76*h,-8,-0.82*h,-29,-0.75*h],Color(SNOW,0.22),p)


static func _mist(c: Control, y: float, t: float, tint: Color) -> void:
	for i in 5:
		var p := Vector2(365*i+25*sin(i+t*0.14),y+29*sin(i*2.86))
		_cut(c,[-338,22,-71,-3,71,-6,14,-10,173,-15,410,-5,185,1,236,6,-27,7],tint,p)


static func _arch(c: Control, p: Vector2, w: float, h: float, color: Color) -> void:
	_cut(c,[0,0,w,0,w,h,0.91*w,h,0.86*w,0.55*h,0.73*w,0.34*h,0.5*w,0.19*h,
			0.27*w,0.34*h,0.14*w,0.55*h,0.09*w,h,0,h],color,p)
	c.draw_line(p,p+Vector2(w,0),EDGE,3.0)
	c.draw_line(p+Vector2(0,6),p+Vector2(w,6),Color(GOLD,0.45),1.3)


static func _light(c: Control, p: Vector2, s: float, hue: Color) -> void:
	_cut(c,[-5,12,-5,-5,0,-14,5,-5,5,12],hue,p,s)
	if s > 0.7:
		c.draw_line(p+Vector2(0,-6)*s,p+Vector2(0,12)*s,SLATE,1.7)
		c.draw_line(p+Vector2(-5,1)*s,p+Vector2(5,1)*s,SLATE,1.4)


static func _pennant(c: Control, p: Vector2, s: float, t: float, hue: Color) -> void:
	c.draw_line(p,p+Vector2(0,58*s),GOLD,1.6,true)
	var bend := 7.5*sin(t*2.7+p.x)
	_cut(c,[0,0,24,-5,49,-2,76,bend,49,5,67,9+bend,35,12,19,10,0,16],hue,p,s)
	c.draw_circle(p,3.4*s,GOLD)


static func _tower(c: Control, p: Vector2, s: float, t: float) -> void:
	_cut(c,[-41,0,-35,-131,-43,-147,-42,-188,43,-188,43,-146,36,-131,41,0],INK,p,s)
	_cut(c,[10,-181,41,-187,41,-146,34,-130,38,0,15,0],SLATE,p,s)
	_cut(c,[-54,-180,-33,-205,-18,-238,0,-304,18,-239,33,-205,54,-180,0,-191],INK,p,s)
	_cut(c,[1,-303,18,-239,33,-205,54,-180,22,-191,12,-218],EDGE,p,s)
	_cut(c,[0,-304,9,-251,-2,-244,-13,-207,-18,-203],SLATE,p,s)
	_cut(c,[-46,-150,0,-144,46,-150,43,-143,1,-138,-41,-144],EDGE,p,s)
	_pennant(c,p+Vector2(0,-353*s),s,t,Color("e79e59"))
	_aura(c,p+Vector2(0,-166*s),45*s,Color(GOLD,0.48))
	for i in [-1,0,1]:
		_light(c,p+Vector2(22*i,-166)*s,0.82*s,GOLD if i else SNOW)
	for i in 3:
		_light(c,p+Vector2(-4,-111+i*35)*s,0.58*s,GOLD if i!=1 else EDGE)


static func _dial(c: Control, p: Vector2, r: float, tint: Color, t: float) -> void:
	_aura(c,p,r*1.82,Color(tint,0.4))
	c.draw_circle(p,r,INK,true,-1.0,true)
	c.draw_circle(p,r,tint,false,2.5,true)
	c.draw_circle(p,r*0.86,EDGE,false,1.5,true)
	for i in 12:
		var direction := Vector2.from_angle(i*TAU/12)
		c.draw_line(p+direction*r*0.63,p+direction*r*0.84,tint,2.2,true)
		c.draw_line(p,p+direction*r*0.62,EDGE,1.1,true)
	_star(c,p,r*0.59,tint)
	c.draw_line(p,p+Vector2.from_angle(-1.3+t*0.24)*r*0.74,SNOW,2.5,true)
	c.draw_line(p,p+Vector2.from_angle(2.72)*r*0.48,SNOW,2.5,true)


static func _hall(c: Control, p: Vector2, s: float, tint: Color, t: float) -> void:
	_cut(c,[-106,0,-102,-137,0,-230,104,-137,108,0],INK,p,s)
	_cut(c,[-94,-136,0,-219,94,-136,88,-121,0,-199,-88,-121],SLATE,p,s)
	_cut(c,[-120,-130,-36,-220,0,-264,32,-221,120,-130,79,-150,0,-230,-79,-150],INK,p,s)
	_cut(c,[0,-264,32,-221,120,-130,80,-152,7,-236],EDGE,p,s)
	for side in [-1,1]:
		_cut(c,[-7,0,-4,-110,0,-156,5,-110,9,0],SLATE,p+Vector2(side*82*s,0),s)
		for i in 2:
			_light(c,p+Vector2(side*(43+i*19),-55)*s,1.36*s,tint)
	_cut(c,[-23,0,-21,-49,-15,-63,0,-75,15,-63,21,-49,23,0],tint,p,s)
	_cut(c,[-16,0,-15,-45,0,-62,15,-45,16,0],SLATE,p,s)
	_dial(c,p+Vector2(0,-138)*s,46*s,tint,t)


static func _glass(c: Control, p: Vector2, r: float, t: float) -> void:
	_aura(c,p,r*1.16,LEAF)
	c.draw_arc(p,r,PI,TAU,50,Color("16445a"),r*0.08,true)
	var vault := PackedVector2Array()
	for i in 25:
		vault.append(p+Vector2.from_angle(PI+PI*i/24.0)*r)
	c.draw_colored_polygon(vault,Color("25766e"))
	# Fan leaves and spear tips lean towards the skylight.
	for i in range(-3,4):
		var x := i*0.21
		var top := p+Vector2(x,-0.59-0.23*cos(i*2.6)+0.28*absf(x))*r
		c.draw_line(p+Vector2(x*0.57,0)*r,top,INK,r*0.028,true)
		for j in 4:
			var a := top.lerp(p+Vector2(x*0.57,0)*r,0.17+j*0.205)
			var sign_x := -1.0 if j%2 else 1.0
			var lift := 0.17+0.025*sin(i+j+t)
			_cut(c,[0,0,0.03*sign_x,-0.12,0.18*sign_x,-lift,0.11*sign_x,-0.04],INK,a,r)
	for k in range(-3,4):
		var rib := PackedVector2Array()
		for j in 19:
			var a := PI*0.5*j/18
			rib.append(p+Vector2(sin(a)*k/3.0,-cos(a))*r)
		c.draw_polyline(rib,INK,4.0,true)
		c.draw_polyline(rib,Color(LEAF,0.52),1.25,true)
	for j in [0.28,0.57,0.82]:
		var dx := r*sqrt(1-j*j)
		c.draw_line(p+Vector2(-dx,-j*r),p+Vector2(dx,-j*r),SLATE,4)
		c.draw_line(p+Vector2(-dx,2-j*r),p+Vector2(dx,2-j*r),LEAF,1)
	var crown := p-Vector2(0,r)
	_cut(c,[-23,0,-16,-20,0,-34,16,-20,23,0],INK,crown)
	_star(c,crown-Vector2(0,33),12,GOLD)


static func _orrery(c: Control, p: Vector2, t: float) -> void:
	_aura(c,p,151,Color(BLUE,0.7))
	for k in 3:
		var ring := PackedVector2Array()
		for i in 65:
			var angle := i*TAU/64
			ring.append(p+Vector2(93*cos(angle),37*sin(angle)).rotated(0.43+k*PI/3+t*0.09))
		c.draw_polyline(ring,INK,6,true)
		c.draw_polyline(ring,GOLD if k!=1 else BLUE,2.2,true)
		var light := ring[(k*11+6)%64]
		c.draw_circle(light,6.4,GOLD)
		_star(c,light,13,SNOW)
	c.draw_circle(p,27,SLATE)
	c.draw_arc(p,28,-1.8,2.5,38,BLUE,5,true)
	c.draw_arc(p,101,-2.76,0.41,42,Color(GOLD,0.66),1.5,true)


static func _brazier(c: Control, p: Vector2, tint: Color, t: float) -> void:
	_cut(c,[-30,157,-18,108,-16,13,-39,-17,39,-17,16,13,18,108,30,157],INK,p)
	_cut(c,[-41,-18,41,-18,37,-12,-37,-12],GOLD,p)
	_light(c,p+Vector2(0,50),1.12,tint)
	_aura(c,p+Vector2(0,-48),113,tint)
	var wind := 8.0*sin(3*t+p.x)
	_cut(c,[-27,-18,-32,-48,-17,-76,-16,-47,4,-119+wind,14,-79,10,-58,32,-86,23,-18],tint,p)
	_cut(c,[-17,-18,3,-74+wind,7,-39,17,-54,9,-18],SNOW,p)


## The whale's constellations map the same first letter as the living book.
static func _whale(c: Control, origin: Vector2, t: float) -> void:
	var p := origin+Vector2(4*cos(t*0.59),11*sin(t*0.82))
	_aura(c,p,265,Color(BLUE,0.68))
	var fin := p+Vector2(-156,-27)
	var blue := Color("244167")
	_cut(c,[8,10,-22,-8,-58,-19,-92,-57,-54,-64,-22,-46,-19,-80,0,-119,5,-77,-5,-32,23,-6],INK,fin)
	_cut(c,[-119,-25,-68,-74,-47,-86,-36,-56,5,-29],INK,p)
	_cut(c,[-182,-55,-137,-28,-63,-56,2,-78,94,-93,135,-75,169,-28,171,3,154,36,111,63,50,66,-9,52,-84,13,-119,-6,-166,-18],INK,p)
	_cut(c,[-156,-23,-64,-46,8,-66,89,-83,131,-64,156,-28,101,-32,67,-14,4,-10,-43,-25,-93,-20],blue,p)
	_cut(c,[-80,9,-7,44,48,54,112,48,164,13,154,35,109,63,45,66,-12,49],Color("386582"),p)
	_cut(c,[-3,14,-38,55,-85,83,-52,83,-14,71,24,42,41,19],INK,p)
	c.draw_polyline([p+Vector2(101,23),p+Vector2(131,14),p+Vector2(167,-8)],BLUE,2.4,true)
	c.draw_circle(p+Vector2(87,3),5.0,GOLD,true,-1,true)
	var last := p+Vector2(-127,-24)
	for i in 8:
		var at := p+Vector2(i*28-93,-23+sin(i*2.15)*13)
		c.draw_line(last,at,Color(GOLD,0.67),1.4,true)
		_star(c,at,5.8+2*sin(i+t),GOLD)
		last = at
	for i in 21:
		var f := fposmod(i*0.76+t*0.32,1.0)
		var spray := p+Vector2(63+f*f*98*sin(i*1.9),-78-112*sin(f*2.42))
		_star(c,spray,(1-f)*6.0,BLUE if i%3 else SNOW)
	for i in range(-3,4):
		var arch := origin+Vector2(55*i-26,194)
		_arch(c,arch,55,65,INK)
		_light(c,arch+Vector2(27,-26),0.56,GOLD)


static func _wing(c: Control, at: Vector2, axis: Vector2, xy: Array, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in range(0,xy.size(),2):
		points.append(at+axis*Vector2(xy[i],xy[i+1]))
	c.draw_colored_polygon(points,tint)


## A gilt eyespot, folded silk tails and a stolen letter on a thread.
## The two wing silhouettes share a hinge in front of the harvest moon.
static func _moth(c: Control, t: float) -> void:
	var at := Vector2(1102,252+sin(t*2.4)*3.0)
	var feather := Color("ca96a4")
	var plum := Color("633952")
	var honey := Color("e1efaa")
	var span := 0.946+0.054*cos(t*4.6)
	var sway := sin(t*1.7)*7.0
	var letter := at+Vector2(9+sway,104)
	c.draw_polyline([at,at+Vector2(8,65),letter],Color(SNOW,0.72),1.3,true)
	_cut(c,[-20,-12,16,-16,21,9,-15,14],INK,letter)
	_cut(c,[-18,-10,15,-14,19,7,-14,12],GOLD,letter)
	_cut(c,[-18,-10,15,-14,-2,4],SNOW,letter)
	c.draw_circle(letter+Vector2(-2,2),3.8,plum)
	for sign_x: float in [-1.0,1.0]:
		var axis := Vector2(sign_x*span,1)
		_wing(c,at,axis,[6,-1,97,-27,110,15,96,32,88,55,72,66,61,65,58,81,66,118,48,100,34,72,22,66,15,43,4,27],INK)
		_wing(c,at,axis,[12,16,89,-19,97,17,82,48,62,53,46,62,51,91,32,63],feather)
		_wing(c,at,axis,[15,22,83,2,75,34,57,43,40,60,31,42],plum)
		_wing(c,at,axis,[5,-7,30,-43,77,-72,133,-83,161,-70,142,-56,131,-28,104,-1,85,16,58,13,35,27,11,17],INK)
		_wing(c,at,axis,[13,-4,34,-39,78,-66,129,-77,149,-70,132,-59,121,-34,82,8,56,6,36,20,14,11],GOLD)
		_wing(c,at,axis,[16,0,44,-37,90,-62,134,-69,114,-33,82,1,53,-2,34,14],plum)
		_wing(c,at,axis,[20,6,75,-48,118,-61,100,-30,77,-6,52,-9],feather)
		for i in 4:
			var fleck := Vector2(90+12*i,-4-13*i)
			c.draw_circle(at+axis*fleck,3.5 if i%2 else 2.3,SNOW)
		for p: Vector2 in [Vector2(56,-45),Vector2(112,-50),Vector2(79,-5),Vector2(48,9)]:
			c.draw_line(at+axis*Vector2(12,8),at+axis*p,INK,1.6,true)
		for p: Vector2 in [Vector2(76,-31),Vector2(51,26)]:
			var r := 17.5 if p.y<0 else 9.5
			c.draw_circle(at+axis*p,r,INK,true,-1,true)
			c.draw_circle(at+axis*p,r*0.80,honey,true,-1,true)
			c.draw_circle(at+axis*(p+Vector2(-2,1)),r*0.57,SLATE,true,-1,true)
			_star(c,at+axis*(p+Vector2(3,-3)),r*0.47,SNOW)
		# Feathery feelers, fixed to the head during the wingbeat.
		c.draw_polyline([at+axis*Vector2(3,-15),at+axis*Vector2(8,-38),at+axis*Vector2(20,-55),at+axis*Vector2(32,-61)],INK,2.4,true)
		for i in 6:
			var tuft := Vector2(8+2.4*i,-38-3.4*i)
			c.draw_line(at+tuft*axis,at+axis*(tuft+Vector2(-1,-9+i)),plum,1.4,true)
	_cut(c,[-6,-19,0,-29,7,-17,14,-9,9,1,12,13,5,39,0,48,-7,34,-10,12,-8,0,-14,-10],INK,at)
	_cut(c,[-10,-10,-2,-13,0,-9,8,-12,10,-5,3,1,0,8,-7,1],GOLD,at)
	for i in 3:
		c.draw_line(at+Vector2(-6+i,15+8*i),at+Vector2(6-i,15+8*i),feather,2.3,true)


static func _mirrors(c: Control, base: Vector2, t: float) -> void:
	# Three gilded clocks. The two reflected hands turn the other way.
	for side: float in [-1.0,1.0]:
		_tower(c,base+Vector2(228*side,0),0.81,t)
		_hall(c,base+Vector2(134*side,0),0.78,BLUE,-t)
		_tower(c,base+Vector2(112*side,0),0.58,t)
	_cut(c,[-94,0,-89,-214,0,-305,88,-214,94,0],INK,base)
	_cut(c,[-74,0,-63,-158,0,-222,64,-158,74,0],SLATE,base)
	for j in range(-2,3):
		var p := base+Vector2(j*26,-14)
		_cut(c,[-10,0,-9,-79,0,-103,9,-79,10,0],EDGE,p)
		_cut(c,[-6,0,-5,-73,0,-91,5,-73,6,0],INK,p)
		_light(c,p+Vector2(0,-63),0.52,BLUE)
	var dial := base+Vector2(0,-238)
	_aura(c,dial,201,Color(BLUE,0.43))
	for i in 24:
		var ray := Vector2.from_angle(PI*i/12)
		var far := ray * (136 if i%3==0 else 123)
		var cross := ray.orthogonal()*9
		c.draw_colored_polygon([dial+ray*100-cross,dial+far,dial+ray*100+cross],GOLD if i%3==0 else EDGE)
	_dial(c,dial,101.0,GOLD,t)
	c.draw_arc(dial,109,0,TAU,100,BLUE,1.5,true)
	var swing := Vector2.DOWN.rotated(0.21*sin(t*1.93))
	c.draw_line(dial,dial+swing*181,SNOW,4.0,true)
	_dial(c,dial+swing*181,19.0,GOLD,-t)
	for side: float in [-1.0,1.0]:
		var p := base+Vector2(140*side,-226)
		_cut(c,[-28,63,-31,-48,0,-106,28,-54,29,52,0,97],GOLD,p)
		_cut(c,[-25,58,-28,-46,0,-100,25,-51,26,50,0,91],INK,p)
		_cut(c,[-20,32,-20,-36,0,-84,19,-50,20,-14],EDGE,p)
		_cut(c,[-20,23,20,-25,20,-10,-20,38],Color(BLUE,0.38),p)
		_cut(c,[-17,45,20,0,20,17,-8,55],Color(BLUE,0.19),p)
		_star(c,p+Vector2(1,-54+6*sin(t*1.74)),10,SNOW)
		for k in 5:
			var at := p+Vector2(side*(34+k*17),-109+k*20)
			var h := 12 + 3*cos(k+t)
			_cut(c,[-0.35,0,0,-1,0.41,0,0,0.86],BLUE if k%2 else SNOW,at,h)


static func _lecture(c: Control, base: Vector2, t: float) -> void:
	# An open-air belfry above a stepped lecture hall. A quill traces
	# a circling stroke over the gold clapper.
	for side: float in [-1.0,1.0]:
		_hall(c,base+Vector2(150*side,0),0.87,GOLD,t)
		_tower(c,base+Vector2(221*side,0),0.61,t)
		_tower(c,base+Vector2(95*side,0),1.13,t)
		_cut(c,[-24,0,-22,-222,-9,-299,8,-348,21,-219,25,0],INK,base+Vector2(side*75,0))
		for k in 4:
			_light(c,base+Vector2(side*72,-38-k*34),0.87,GOLD)
	_cut(c,[-148,-235,-54,-321,0,-403,55,-319,140,-232,63,-257,0,-299,-59,-258],INK,base)
	_cut(c,[-106,-251,-46,-314,0,-394,38,-321,-2,-335,-35,-301],EDGE,base)
	_cut(c,[-61,0,-61,-114,0,-157,62,-113,62,0],INK,base)
	_cut(c,[-54,-11,-52,-94,0,-118,52,-94,54,-11],SLATE,base)
	_dial(c,base+Vector2(0,-70),32,GOLD,t)
	var yoke := base+Vector2(0,-299)
	_aura(c,yoke+Vector2(0,80),164,Color(GOLD,0.81))
	c.draw_line(yoke-Vector2(0,16),yoke+Vector2(0,10),GOLD,7,true)
	var swing := Vector2.DOWN.rotated(sin(t*2.4)*0.22)
	var ball := yoke+swing*118
	c.draw_line(yoke,ball,INK,6,true)
	c.draw_circle(ball,11,SNOW,true,-1.0,true)
	_cut(c,[-57,91,-40,77,-33,31,-22,15,0,7,22,15,33,31,40,77,57,91],GOLD,yoke)
	_cut(c,[-45,83,-34,70,-28,34,-12,18,-8,29,-17,68,-21,82],SNOW,yoke)
	_cut(c,[-52,91,-32,82,36,82,53,91],SLATE,yoke)
	_star(c,yoke+Vector2(5,53),17,SNOW)
	var quill := base+Vector2(56,-344)
	_cut(c,[0,0,22,-74,44,-66,37,-93,113,-142,102,-93,85,-79,92,-72,41,-44],SNOW,quill)
	_cut(c,[0,0,30,-73,41,-60,56,-85,104,-133],GOLD,quill)
	for i in 28:
		var p := quill+Vector2(-i*4,12*sin(0.31*i)+3.0*i)
		_star(c,p,(2+1.12*sin(t*3.2+i*0.43))*(1.0-i/37.0),SNOW)


static func _destination(c: Control, place: String, t: float) -> void:
	var base := Vector2(1091,554)
	_cut(c,[795,588,862,523,935,537,1064,524,1209,536,1305,524,1370,596],INK)
	match place:
		"lecture":
			_lecture(c,base,t)
		"mirror":
			_mirrors(c,base,t)
		"moth":
			for side in [-1,1]:
				_tower(c,base+Vector2(194*side,0),0.78,t)
				_hall(c,base+Vector2(90*side,0),0.52,Color("d2908f"),t)
			_hall(c,base,0.64,GOLD,t)
			_moth(c,t)
		"ink":
			for side in [-1,1]:
				_tower(c,base+Vector2(side*198,0),0.65,t)
			_whale(c,base+Vector2(12,-207),t)
		"atlas":
			for side in [-1,1]:
				_tower(c,base+Vector2(side*176,0),0.9,t)
				_hall(c,base+Vector2(side*115,0),0.75,GOLD,t)
			_hall(c,base,0.92,BLUE,t)
			var seal := base-Vector2(0,292)
			_aura(c,seal,140,Color(GOLD,0.42))
			for i in 2:
				c.draw_arc(seal,79+i*7,0,TAU,96,GOLD,1.4,true)
			for i in 12:
				var spoke := Vector2.from_angle(i*PI/6)
				c.draw_line(seal+spoke*68,seal+spoke*84,GOLD,1.5,true)
				_star(c,seal+spoke*93,4 if i%3 else 8,SNOW)
			_star(c,seal,20,BLUE)
			var spine := seal+Vector2(0,61+sin(t*1.6)*4)
			for side: float in [-1.0,1.0]:
				_cut(c,[0,7,73*side,-10,90*side,-64,34*side,-54,0,-34],INK,spine)
				_cut(c,[0,2,72*side,-13,88*side,-62,32*side,-53,0,-31],GOLD,spine)
				_cut(c,[0,-4,62*side,-20,76*side,-62,34*side,-53,0,-32],SNOW,spine)
				for i in 3:
					var p := spine+Vector2(13*side,-29+i*7)
					c.draw_line(p,p+Vector2(42*side,-14),Color("ac7453"),2,true)
			_cut(c,[0,-9,9,-10,12,25,5,20,0,26],Color("ef404e"),spine)
		"library":
			for j in 2:
				var p := base+Vector2(-132+264*j,0)
				_hall(c,p,0.77,GOLD,t)
				_tower(c,p+Vector2(-68+136*j,0),0.95,t)
			_hall(c,base,1.16,GOLD,t)
			# A winged book, wrought into the roof ridge.
			_cut(c,[-54,-40,-9,-25,0,-13,9,-25,54,-40,38,-11,0,0,-38,-11],GOLD,base-Vector2(0,298))
			_star(c,base-Vector2(0,357),14,SNOW)
		"greenhouse":
			for side in [-1,1]:
				_glass(c,base+Vector2(172*side,-12),92,t)
			_glass(c,base-Vector2(0,15),174,t)
			_hall(c,base,0.41,LEAF,t)
		"observatory":
			for side in [-1,1]:
				_tower(c,base+Vector2(149*side,0),0.62,t)
			c.draw_circle(base-Vector2(0,49),116,INK)
			for i in 4:
				c.draw_arc(base-Vector2(0,49),116-i*6,PI+0.24,TAU-0.24,48,EDGE,2.0,true)
			_cut(c,[-122,0,-124,-66,124,-66,122,0],INK,base)
			for i in 9:
				_light(c,base+Vector2(24*(i-4),-44),0.91,BLUE if i%2 else GOLD)
			_orrery(c,base-Vector2(0,248),t)
		"maker":
			for i in 3:
				var p := base+Vector2(-174+i*52,-179-43*i)
				_cut(c,[-23,201,-14,19,-21,0,21,0,15,19,22,201],INK,p)
				c.draw_line(p-Vector2(18,0),p+Vector2(18,0),GOLD,4)
				_aura(c,p,59,Color(GOLD,0.6))
				for j in 9:
					var f := fposmod(j/9.0+t*0.28,1.0)
					_star(c,p+Vector2(45*f+13*sin(j+f*5),-98*f),5*(1-f),GOLD)
			_hall(c,base+Vector2(87,0),0.92,GOLD,t)
			_hall(c,base-Vector2(81,0),0.62,GOLD,t)
			var gem := base+Vector2(87,-309+6*sin(t*1.8))
			_aura(c,gem,97,BLUE)
			_cut(c,[0,-48,27,0,0,51,-27,0],BLUE,gem)
			_cut(c,[0,-48,27,0,0,51,9,0],Color("4582b4"),gem)
			_cut(c,[-27,0,0,-48,-9,0],SNOW,gem)
		"duel","league","practice":
			for i in range(-2,3):
				var p := base+Vector2(85*i-42.5,-62-12*i*i)
				_arch(c,p,85,123,INK)
				if place == "league":
					var h := 129-20*absi(i)
					c.draw_line(p+Vector2(42,0),p+Vector2(42,-h),GOLD,2)
					_pennant(c,p+Vector2(42,-h),1.0,t,GOLD if i%2 else BLUE)
			if place == "practice":
				for i in [-1,0,1]:
					var p := base+Vector2(i*134,-231+57*i*i+sin(t+i)*9)
					_aura(c,p,94,Color(GOLD,0.7))
					for j in 6:
						c.draw_circle(p,(6-j)*(10-2*absi(i)),INK if j%2==0 else GOLD,true,-1.0,true)
					_star(c,p,18,SNOW)
			else:
				for side in [-1,1]:
					_brazier(c,base+Vector2(167*side,-237),BLUE if side<0 else GOLD,t)
				if place == "duel":
					for i in 2:
						var p := base+Vector2(0,-271)
						var v := Vector2(-105+210*i,66)
						var bend := Vector2(v.x*0.55,-40+sin(t*3+i)*9)
						c.draw_polyline(PackedVector2Array([p+v,p+bend,p+bend*0.52+Vector2(0,27),p]),BLUE if i==0 else GOLD,3,true)
					_aura(c,base-Vector2(0,271),71,SNOW)
					_star(c,base-Vector2(0,271),26+sin(t*4)*7,SNOW)
				else:
					_dial(c,base-Vector2(0,273),56,GOLD,t)
		_:
			_tower(c,base+Vector2(-49,0),1.19,t)
			_tower(c,base+Vector2(48,0),0.91,t)
			_tower(c,base+Vector2(151,0),0.73,t)
			_tower(c,base+Vector2(-167,0),0.8,t)
			_hall(c,base,0.92,GOLD,t)


static func _bank(c: Control, t: float) -> void:
	# Small, broken strokes in the lit channel between the two banks.
	for i in 35:
		var x := 1166+cos(15.52*i)*(80+5.8*i)+sin(t*0.86+i)*8
		var p := Vector2(x,622.0+4.6*i)
		c.draw_line(p,p+Vector2(18+15*sin(2.43*i),0),Color(SNOW,0.18+0.09*cos(i+t)),2)
	_cut(c,[697,575,874,536,978,535,1037,546,1192,537,1317,538,1403,601,1289,598,1243,646,
			1229,631,1206,654,1018,648,1009,624,979,641,935,614,910,615,867,582],INK)
	_cut(c,[917,567,1017,550,1222,555,1110,566,1121,576,971,567],SLATE)
	_cut(c,[1306,549,1403,601,1289,598,1243,646,1258,581],SLATE)
	_mist(c,641,t,Color(BLUE,0.096))
	for side in [-1,1]:
		var foot := Vector2(1110+side*470,0)
		var bank := PackedVector2Array()
		for ab in [Vector2(-576,856),Vector2(-332,726),Vector2(-250,718),Vector2(-103,634),
				Vector2(-55,633),Vector2(62,570),Vector2(62,920),Vector2(-576,920)]:
			bank.append(foot+Vector2(side*ab.x,ab.y))
		c.draw_colored_polygon(bank,INK)
		for i in 18:
			var p := foot+Vector2(-side*21*i,603+10*i)
			var size := (0.58+0.41*sin(i*2.3)+0.24*cos(i*0.8))*(1.7-i*0.056)
			_cut(c,[-45,14,-20,-28,-35,-24,-14,-66,-26,-59,-10,-99,-17,-93,0,-155,
					18,-93,11,-99,25,-56,14,-66,36,-23,22,-31,44,14],INK,p,size)


static func _sparks(c: Control, t: float) -> void:
	for i in 29:
		var p := Vector2(721+fposmod(i*193.17,875)+8*sin(t+i),526+fposmod(i*118.61,274)+13*sin(t*0.71+i*3.1))
		var glow := 0.7+0.28*cos(i*1.44+t*1.9)
		if i%4 == 0:
			_aura(c,p,16*glow,GOLD)
			_star(c,p,6*glow,SNOW)
		else:
			c.draw_circle(p,1.9*glow,Color(GOLD,glow),true,-1.0,true)
