extends RefCounted
## A thick stepped lens in brass jaws. Offset spectral images separate
## along its optical axis. The distance ticks stay visible edge-on.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("ffac30")
const CORE := Color("fffae2")
const TEAL := Color("40e5e1")
const ROSE := Color("ff5188")
const IRIS := Color("8463ef")
const UP := Vector3.UP


static func release() -> Dictionary:
	return {"chunks":[GOLD,TEAL,IRIS],"sparks":[CORE,ROSE],"light":GOLD,"n":14}


static func lens(out: Array, at: Vector3, x: Vector3, y: Vector3, k: float, t: float) -> void:
	var z := x.cross(y)
	var gap := (0.097 + 0.018*sin(t*4.0))*k
	for i in range(-5,6):
		var u := float(i)/5.0
		var h := sqrt(1.05-u*u)
		var mid := at + x*u*0.36*k
		for side in [-1.0,1.0]:
			var edge: Vector3 = mid + y*h*0.217*k*side
			out.append(VoxelShape.cube(edge,0.087*k,GOLD,1.02))
			var face: Vector3 = mid + z*gap*h*side
			out.append(VoxelShape.cube(face,0.079*k,TEAL if side>0 else IRIS,0.83))
			if i%2 == 0:
				out.append(VoxelShape.cube(edge + y*side*0.081*k,0.052*k,CORE,0.97))
	for j in range(-2,3):
		out.append(VoxelShape.cube(at+y*j*0.056*k,0.071*k,CORE,1.2))
		out.append(VoxelShape.cube(at+y*j*0.046*k-z*gap*1.8+x*gap,0.055*k,ROSE,0.84))


static func flight(k: float, t: float) -> Array:
	var out := []
	lens(out,Vector3.ZERO,Vector3.RIGHT,UP,k,t)
	return out


static func show(c: Node, out: Array) -> void:
	var t: float = 0.0 if c.quiet else c.age
	var x: Vector3 = c.flat_aim().cross(UP).normalized()
	for q: Dictionary in c.marks+c.fields+([] if c.trap.is_empty() else [c.trap]):
		var k := float(q.get("measure",0.68))
		var base: Vector3 = q.at + UP*0.07
		var high := 1.35 if c.spec.form == "raise" else 0.88
		if not q.has("peak"):
			if c.spec.form == "wall":
				# A pair of brass struts unfolds into the screen.
				var top := base+UP*0.57
				for sign_: float in [-1.0,1.0]:
					Ink.line(out,base+x*sign_*0.41,top,0.069,GOLD)
				lens(out,top,x,UP,0.81,t)
			else:
				lens(out,base,x,c.flat_aim(),1.28,t)
			continue
		var focus := base + UP*high
		lens(out,focus,x,UP,k,t)
		if c.spec.form == "raise":
			lens(out,base+UP*2.25,x,UP,k*0.73,t)
		for side in [-1.0,1.0]:
			var foot: Vector3 = base+x*side*q.r*0.62
			var cap := foot+UP*high*1.76
			Ink.line(out,foot,cap,0.064,GOLD)
			Ink.line(out,foot,focus,0.047,ROSE)
			Ink.line(out,focus,cap,0.047,TEAL)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		for i in range(-1,2):
			Ink.line(out,a,b+x*i*0.26,0.054,[ROSE,CORE,TEAL][i+1])
		for i in range(1,5):
			var at := a.lerp(b,i*0.2)
			lens(out,at,x,UP,c.at_range(at.distance_to(a)),t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		lens(out,c.source.torso.global_position+c.flat_aim()*0.38,x,UP,c.mantle_k,t)
	if is_instance_valid(c.viewer) and is_instance_valid(c.viewer.head):
		var brow: Vector3 = c.viewer.head.global_position+UP*0.34
		for side in [-1.0,1.0]:
			for i in 3:
				var at: Vector3 = brow+x*side*(0.11+i*0.087)
				out.append(VoxelShape.cube(at,0.049+i*0.014,[TEAL,GOLD,ROSE][i],0.85))
	for q: Dictionary in c.pops:
		for i in range(-2,3):
			var a: Vector3 = q.at+x*i*0.13*q.k
			Ink.line(out,a,a+(UP+x*i*0.41)*0.27*q.k,0.054,[IRIS,TEAL,CORE,GOLD,ROSE][i+2])
