extends RefCounted
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const JADE := Color("51fbc9")
const SHADE := Color("127284")
const GOLD := Color("ffbe45")
const WHITE := Color("fffbe0")
const UP := Vector3.UP


## Four hinged brass shutters open around a white glass prism.
static func iris(out: Array, p: Vector3, n: Vector3, r: float, age: float) -> void:
	var x := n.cross(UP).normalized() if absf(n.dot(UP))<0.95 else Vector3.RIGHT
	Lip.lip(out,p,n,r,age,0.94)
	for i in 4:
		var axis := x.rotated(n,i*PI*0.5+0.21*sin(age*2.1))
		var tip := p+axis*r*1.23
		var side := n.cross(axis)*r*0.24
		for edge: Vector3 in [side,-side]:
			var a := p+axis*r*0.84+edge
			Ink.line(out,a,tip,0.093*r,SHADE)
			Ink.line(out,tip,a+n*r*0.22,0.058*r,GOLD,1.03)
		Ink.line(out,tip,p+axis*r*1.38,0.078*r,WHITE,1.22)


static func beam(out: Array, a: Vector3, b: Vector3, t: float, wide: float) -> void:
	if a.distance_squared_to(b)<0.01:
		return
	var d := a.direction_to(b)
	var u := d.cross(UP).normalized() if absf(d.dot(UP))<0.98 else Vector3.RIGHT
	Ink.line(out,a,b,wide,WHITE,1.32)
	for i in 3:
		var phase := fposmod(t*1.82+float(i)/3.0,1.0)
		var off := u.rotated(d,t*1.73+i*TAU/3.0)*wide*1.89
		Ink.line(out,a.lerp(b,phase)+off,a.lerp(b,minf(1.0,phase+0.23))+off,wide*0.59,JADE if i==1 else GOLD,0.82)


static func beacon(out: Array, p: Vector3, h: float, t: float, r: float) -> void:
	iris(out,p+UP*h,-UP,r,t)
	for i in 4:
		var edge := p+Vector3.RIGHT.rotated(UP,i*PI*0.5+t)*r*0.94
		var s := fposmod(-t*1.44+float(i)*0.25,1.0)
		Ink.line(out,edge+UP*h*s,edge+UP*h*minf(1.0,s+0.27),0.05,JADE if i%2==1 else GOLD,1.16)
