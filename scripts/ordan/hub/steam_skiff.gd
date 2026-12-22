extends RefCounted
## Tiny demonstrator for the two Steam orders. Geometry shares the pupils'
## existing batch, including the moving sign. All dimensions in metres.
const INK := Color("192441")
const WOOD := Color("843833")
const GOLD := Color("ffca65")
const PALE := Color("fff2cc")
const SEA := Color("147c8a")
const SKY := Color("91eaff")
const LEAF := Color("8ceab1")
const FIRE := Color("ff8235")
const WATER := Color("47bbff")
const Y := Vector3.UP
const Z := Vector3.BACK


static func route(life, marker: float, stamps: int, detail: bool) -> void:
	var p := Vector3(0,2.83,-0.34)
	life._box(p,Vector3(1.41,0.12,0.09),INK)
	life._box(p+Z*0.055,Vector3(1.41,0.019,0.028),GOLD,1.0)
	# The two destinations face south, as do their floor glyphs.
	var book := p+Vector3.LEFT*0.83
	for side: int in [-1,1]:
		var b := Basis(Z,side*0.34)
		var page := book+b.x*side*0.09
		life._box(page,Vector3(0.19,0.18,0.08),SEA,0.7,b)
		life._box(page+Z*0.05,Vector3(0.152,0.14,0.022),PALE,1.4,b)
		if detail:
			for y: float in [-0.024,0.024]:
				life._box(page+b.y*y+Z*0.065,Vector3(0.09,0.014,0.012),INK,0.14,b)
	var vial := p+Vector3.RIGHT*0.83
	life._box(vial-Y*0.035,Vector3(0.23,0.14,0.12),WATER,1.6)
	life._box(vial+Y*0.041,Vector3(0.16,0.062,0.11),SKY,1.25)
	life._box(vial+Y*0.11,Vector3(0.086,0.114,0.08),PALE,1.1)
	life._box(vial+Y*0.17,Vector3(0.14,0.035,0.12),GOLD,1.3)
	var diamond := Basis(Z,PI*0.25)
	var pointer := p+Vector3(lerpf(-0.59,0.59,marker),0.083,0.09)
	life._box(pointer,Vector3.ONE*0.115,GOLD,1.6,diamond)
	if not detail:
		return
	life._box(pointer+Z*0.07,Vector3.ONE*0.051,PALE,2.1,diamond)
	for j in 8:
		var done := bool(stamps & (1<<j))
		var seal := p+Vector3((j-3.5)*0.142,-0.071,0.057)
		life._box(seal,Vector3.ONE*(0.075 if done else 0.048),LEAF if done else SEA,1.6 if done else 0.4,diamond)


static func keys(life, fire: Vector3, water: Vector3, active: int) -> void:
	for i in 2:
		var ink := FIRE if i==0 else WATER
		var p := (fire if i==0 else water)+Y*0.045
		var edge := GOLD if i==active else ink
		life._box(p,Vector3(0.88,0.028,0.78),edge,1.7 if i==active else 0.64)
		life._box(p+Y*0.013,Vector3(0.834,0.026,0.737),INK)
		for x: int in [-1,1]:
			for z: int in [-1,1]:
				life._box(p+Vector3(0.36*x,0.034,0.316*z),Vector3(0.047,0.017,0.047),edge,1.3,Basis(Y,0.785))
		if i==active:
			for side: int in [-1,1]:
				life._bar(p+Y*0.05+Z*0.26,p+Vector3(0.069*side,0.05,0.32),0.031,PALE,1.5)
		var prev := Vector3.ZERO
		var glyph := [Vector2(-0.25,0.21),Vector2(-0.17,-0.21),Vector2(0,0.06),Vector2(0.17,-0.21),Vector2(0.25,0.21)]
		for j in (5 if i==0 else 11):
			var v: Vector2 = glyph[j] if i==0 else Vector2((j-5)*0.059,-0.148*sin(TAU*j/10.0))
			var q := p+Vector3(v.x,0.047,v.y)
			if j>0:
				life._bar(prev,q,0.054,ink,2.25)
			prev = q


## Passenger on the travelling book. Made once, with no independent nodes.
static func cargo(life) -> void:
	var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.61),Vector3(0,0.245,0))
	_boat(life,xf,1,false,true)
	for s: int in [-1,1]:
		life._box(Vector3(0.155*s,0.184,0.12),Vector3.ONE*0.074,FIRE if s<0 else WATER,2.15,Basis(Z,0.77))


static func _boat(life, xf: Transform3D, stage: int, mastered: bool, detail: bool) -> void:
	var b := xf.basis
	life._box(xf.origin,Vector3(0.56,0.13,0.205),WOOD,0.65,b)
	life._box(xf*Vector3(0,0.052,0),Vector3(0.67,0.049,0.217),GOLD,1.03,b)
	life._box(xf*Vector3(0,-0.082,0),Vector3(0.39,0.059,0.17),SEA,1.2,b)
	life._box(xf*Vector3(-0.054,0.271,0),Vector3(0.026,0.464,0.03),GOLD,1.1,b)
	for j in (6 if detail else 3):
		var v := j/(6.0 if detail else 3.0)
		var width := 0.24-0.197*v
		var q := Vector3(-0.027+width*0.5,0.133+0.326*v,0.033+0.05*sin(v*PI))
		life._box(xf*q,Vector3(width,0.059 if detail else 0.112,0.045),PALE if j!=1 else WATER,1.32,b)
	if not detail:
		return
	for side: int in [-1,1]:
		life._box(xf*Vector3(side*0.292,0.023,0),Vector3(0.116,0.058,0.197),GOLD,0.86,b*Basis(Z,0.72*side))
	for j in 4:
		life._box(xf*Vector3(0.12*j-0.18,-0.006,0.105),Vector3.ONE*0.044,SKY,1.62,b)
	if stage>=1:
		for j in 3:
			life._box(xf*Vector3(-0.109-0.052*j,0.441,0),Vector3(0.054,0.115-0.034*j,0.033),FIRE,1.32,b)
	if stage>=2:
		for side: int in [-1,1]:
			life._box(xf*Vector3(-0.31,0.136,side*0.064),Vector3(0.18,0.064,0.069),LEAF,1.3,b*Basis(Z,-0.58*side))
	if stage>=3:
		for side: int in [-1,1]:
			life._box(xf*Vector3(-0.054,0.55,0),Vector3(0.043,0.144,0.033),GOLD,1.95,b*Basis(Z,0.785*side))
	if mastered:
		for j in 3:
			life._box(xf*Vector3(-0.21,0.09+j*0.052,0.13),Vector3(0.23-0.045*j,0.043,0.027),GOLD,1.9,b*Basis(Z,-0.37))


static func boat_pose(fire_first: bool, k: float) -> Transform3D:
	var launch := smoothstep(0.31,0.55,k)
	var settle := smoothstep(0.67,0.98,k)
	var lifted := launch-settle
	var p := Vector3(0,1.18,0.65)
	var roll := 0.0
	if fire_first:
		p.y += lifted*(0.97+0.045*sin(10.0*PI*k))
		p.x += lifted*0.104*sin(6.0*PI*k)
		roll = lifted*0.17*sin(9.0*PI*k)
	else:
		var dash := smoothstep(0.33,0.62,k)
		p.x += -0.61*smoothstep(0.0,0.30,k)+1.53*dash-0.92*settle
		p.y += (0.53+0.064*sin(12.0*PI*k))*lifted
		roll = 0.22*(smoothstep(0.31,0.44,k)-smoothstep(0.48,0.66,k))-0.12*(settle-smoothstep(0.87,1.0,k))
	return Transform3D(Basis(Z,roll),p)


static func show(life, fire_first: bool, k: float, stage: int, mastered: bool, detail: bool) -> void:
	var boat := boat_pose(fire_first,k)
	var contact := Vector3(0,0.92,0.66) if fire_first else Vector3(-1.0,1.16,0.64)
	# Sequential casts from two different hands. Each retains its own colour.
	for side: int in [-1,1]:
		var u := k-(0.0 if (side<0)==fire_first else 0.14)
		if u<0.0 or k>=0.39:
			continue
		var tint := FIRE if side<0 else WATER
		for j in (8 if detail else 3):
			var a := smoothstep(0.0,0.18,u-0.011*j)
			var p := Vector3(0.64*side,1.1,0.36).lerp(contact,a)+Y*0.49*sin(a*PI)
			p += Vector3(0.083*side*sin(j+u*23.0),0.038*j-0.085,0.065*cos(j+u*23.0))*a
			life._box(p,Vector3.ONE*(0.129-0.012*j),tint,1.9,Basis(Y,u*9.0+j))
	_boat(life,boat,stage,mastered,detail)
	var power := smoothstep(0.295,0.365,k)*(1.0-smoothstep(0.64,0.87,k))
	if power<=0.025:
		return
	var end := boat.origin+(Vector3.DOWN*0.17 if fire_first else Vector3.LEFT*0.35)
	var count := (30 if fire_first else 21) if detail else 7
	for j in count:
		var a := fposmod(4.44*k+j*0.382,1.0)
		var theta := j*2.4+2.0*a
		var reach := 0.055+0.34*sin(PI*a) if fire_first else 0.095+0.037*cos(theta)
		var scatter := Vector3(cos(theta),0,sin(theta)) if fire_first else Vector3(0,cos(theta),sin(theta))
		var puff := contact.lerp(end,a)+scatter*reach
		var size := ((0.132+0.105*sin(PI*a)) if fire_first else 0.096)*power
		var tint := SKY if j%3==0 else PALE
		var shape := Vector3.ONE if fire_first else Vector3(2.2,0.75,0.8)
		life._box(puff,shape*size,tint,1.07,Basis(Y,theta) if fire_first else Basis(Z,0.27))
	if stage>=3 and detail:
		for j in 6:
			var a := k*5.1+j*TAU/6.0
			var spark := boat.origin+Vector3(0.49*cos(a),0.29+0.14*sin(a*2),0.32*sin(a))
			life._box(spark,Vector3.ONE*0.05*power,GOLD,2.2,Basis(Z,a))
