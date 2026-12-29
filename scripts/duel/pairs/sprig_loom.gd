extends RefCounted
## Amber points keep the edge distinct even on dark ground.
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const SEED := [Color("1f7148"),Color("9be276"),Color("d8ffd0"),Color("e0c951")]
const VINE := [Color("1d614f"),Color("25b583"),Color("fff194"),Color("ed874e")]
const NIGHT := [Color("1a1529"),Color("392950"),Color("835580"),Color("ffae5a")]
const UP := Vector3.UP


static func shoot(out: Array,a: Vector3,x: Vector3,y: Vector3,k: float,ink: Array,time: float) -> void:
	var tip := a+y*k*0.16
	var side := x.rotated(y,time*3.1)
	for n in 5:
		var arm := side.rotated(y,TAU*n/5.0)
		var mid := a+arm*k*0.1
		out.append(VoxelShape.cube(mid,0.107*k,ink[n%2],0.0))
		out.append(VoxelShape.cube(mid*0.46+tip*0.54,0.062*k,ink[2],0.0))
		out.append(VoxelShape.cube(a+arm*k*0.16-y*k*0.072,0.054*k,ink[3],0.0))
	out.append(VoxelShape.cube(a-y*k*0.089,k*0.12,ink[0],0.0))


static func show(c: Node,out: Array) -> void:
	var ink: Array = c.palette()
	var t: float = 0.0 if c.quiet else c.age
	var d: Vector3 = c.flat_aim()
	var x := d.cross(UP)
	for q: Dictionary in c.marks+c.fields+([] if c.trap.is_empty() else [c.trap]):
		var r := float(q.r)
		var foot: Vector3 = q.at+UP*0.071
		var sign_ := -1.0 if c.reverse else 1.0
		for n in range(5):
			var axis := d.rotated(UP,TAU*n/5.0)
			var base := foot+axis*r*0.21
			var tip := foot+axis*r*0.78
			var wing := axis.cross(UP)*minf(0.41,r*0.23)*sign_
			var bend := base.lerp(tip,0.53)+wing
			Line.line(out,base,bend,0.079,ink[0],0.0)
			Line.line(out,bend,tip,0.073,ink[1],0.0)
			out.append(VoxelShape.cube(tip,0.091,ink[3],0.0))
			if q.has("peak"):
				var m := float(q.get("measure",1.0))
				var h := (1.06 if c.spec.form in ["wall","raise"] else 0.27)*m
				Line.line(out,bend,bend+UP*h-wing*0.72,0.084,ink[2],0.0)
		if out.size()>490:
			break
	if not c.jet.is_empty():
		var jet: Dictionary = c.jet
		for i in 21:
			var a: Vector3 = jet.from.lerp(jet.to,i/20.0)
			var w: float = 0.084*c.at_range(jet.from.distance_to(a))
			var side := x.rotated(jet.dir,i*0.71+t*4.1)
			out.append(VoxelShape.cube(a+side*w,w*1.29,ink[1],0.0))
			out.append(VoxelShape.cube(a-side*w,w,ink[3],0.0))
	if c.coat>0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 4:
			var ray := d.rotated(UP,TAU*i/4.0+t*0.63)
			shoot(out,c.source.torso.global_position+ray*0.45,ray,UP,0.85,ink,t)
