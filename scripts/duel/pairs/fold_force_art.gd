extends RefCounted
## White-hot core and fractured violet meridians. The rising fan draws
## attention up. The side mouth pulls all four blades inward instead.
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const WHITE := Color("fffdec")
const IRIS := Color("ba93fe")
const SLATE := Color("51417c")


static func mark() -> Dictionary:
	return {"kind":"plaster","colors":[IRIS,Lip.JADE,WHITE],"size":0.048,"fill":0.105,
		"emit":0.93,"climb_s":0.11,"burn_s":0.14,"linger_s":0.42,"top":0.75}


static func orb(out: Array,p: Vector3,r: float,t: float) -> void:
	out.append(VoxelShape.cube(p,r*1.19,WHITE,1.34))
	for axis: Vector3 in [Vector3.RIGHT,UP,Vector3.BACK]:
		var x := Vector3.RIGHT if axis==UP else UP
		for i in 9:
			var u := float(i)/9.0
			var d := x.rotated(axis,t*3.8+TAU*u)
			out.append(VoxelShape.cube(p+d*r,r*(0.58 if i%3==0 else 0.34),IRIS if i%3==1 else WHITE,0.78))


static func flight(t: float,_speed: float) -> Array:
	var out := []
	orb(out,Vector3.ZERO,0.17,t)
	for i in 6:
		var x := Vector3.RIGHT.rotated(Vector3.BACK,t*2.4+i*TAU/6.0)
		Ink.line(out,x*0.076-Vector3.BACK*0.39,x*0.18,0.046,Lip.JADE,0.91)
	return out


static func blades(out: Array,at: Vector3,n: Vector3,t: float,r: float) -> void:
	var x := Vector3.RIGHT if absf(n.y)>0.96 else n.cross(UP).normalized()
	for i in 4:
		var d := x.rotated(n,float(i)*PI*0.5+t*1.72)
		var u := d.cross(n)
		var end := at+d*r
		var heel := at+d*r*0.63+n*0.128
		Ink.line(out,heel,end,0.084,SLATE)
		Ink.line(out,end,end+u*0.21+n*0.11,0.075,IRIS,0.91)
		Ink.line(out,end+u*0.21+n*0.11,heel,0.044,WHITE,1.16)
