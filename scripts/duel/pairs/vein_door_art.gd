extends RefCounted
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const RED := [Color("421128"),Color("9b1237"),Color("e93947"),Color("ff9d78")]
const UP := Vector3.UP


## A corkscrewing ribbon of beads, with a visible direction of flow.
static func drops(out: Array,a: Vector3,b: Vector3,age: float,wide: float) -> void:
	if a.distance_squared_to(b)<0.001:
		return
	var d := a.direction_to(b)
	var right := d.cross(UP).normalized() if absf(d.dot(UP))<0.97 else Vector3.RIGHT
	var n := clampi(ceili(a.distance_to(b)/0.11),4,27)
	for i: int in n:
		var u := fposmod(float(i)/n+age*1.47,1.0)
		var offset := right.rotated(d,age*3.1+u*TAU*1.7)*wide*(0.23+0.61*sin(PI*u))
		var at := a.lerp(b,u)+offset
		out.append(VoxelShape.cube(at,wide*(0.57+0.67*u),RED[i%3],0.075))
		if i%3==0:
			out.append(VoxelShape.cube(at-offset*0.61,wide*0.61,RED[3],0.28))


static func threshold(out: Array,p: Vector3,h: float,t: float) -> void:
	Lip.lip(out,p+UP*h,-UP,0.57,t,0.98)
	for i in 5:
		var d := Vector3.RIGHT.rotated(UP,i*TAU/5.0)
		var edge := p+d*0.56
		Ink.line(out,edge+UP*0.09,edge+UP*0.29+d*0.12,0.074,Lip.JADE,0.89)
		drops(out,edge+UP*h,edge+UP*0.09,t+float(i)*0.19,0.067)


static func stain(out: Array,p: Vector3,flashed: bool,t: float) -> void:
	out.append(VoxelShape.cube(p+UP*0.033,0.178,Lip.JADE if flashed else RED[1],0.14,1.0,0.28))
	var d := Vector3.RIGHT.rotated(UP,p.x*13.9+p.z*9.23)
	out.append(VoxelShape.cube(p+d*0.052+UP*0.046,0.113,RED[2 if sin(t*2.0+p.x*1.86)>0.39 else 0],0.18,1.0,0.23))
