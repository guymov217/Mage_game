extends RefCounted
const UP := Vector3.UP
const INK := [Color("161522"),Color("32223a"),Color("54435d")]
const OAK := Color("dc995e")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")


static func sample(body: Node3D) -> Array:
	var points := []
	var bounds := AABB()
	var init := false
	for shape: CollisionShape3D in body.find_children("*","CollisionShape3D",true,false):
		if shape.disabled or not shape.shape is BoxShape3D:
			continue
		var box := shape.shape as BoxShape3D
		for i in 8:
			var end := AABB(-box.size*0.5,box.size).get_endpoint(i)
			var p := body.to_local(shape.to_global(end))
			bounds = bounds.expand(p) if init else AABB(p,Vector3.ZERO)
			init = true
			points.append(p)
		if points.size()>=72:
			break
	var out := []
	var size := maxf(0.18,bounds.size.length())
	for p: Vector3 in points:
		out.append((p-bounds.get_center())/size)
	if out.is_empty():
		var fallback := AABB(Vector3(-0.38,-0.17,-0.2),Vector3(0.76,0.34,0.4))
		for j in 8:
			out.append(fallback.get_endpoint(j))
	return out


static func powder() -> Dictionary:
	return {"kind":"plaster","colors":INK,"emit":0.09,"fill":0.11,"size":0.06,"climb_s":0.12,"burn_s":0.17,"linger_s":0.36}


static func stamp(c: Node,out: Array,at: Vector3,d: Vector3,k: float,rise: float) -> void:
	var x := d.cross(UP)
	var axis := d*cos(PI*rise*0.5)+UP*sin(PI*rise*0.5)
	var list := []
	for v: Vector3 in c.outline:
		var p := at+(x*v.x+axis*v.y+d*v.z*(0.56+rise*0.32))*k+UP*0.05
		list.append(p)
	for j: int in list.size():
		for bit: int in [1,2,4]:
			if j&bit:
				continue
			Line.line(out,list[j],list[j+bit],0.074,INK[j%3],0.063)
		if j%4==0:
			out.append(VoxelShape.cube(list[j]+UP*0.041,0.093,OAK,0.66))


static func paint(c: Node,out: Array) -> void:
	var d: Vector3 = c.flat_aim()
	var x := d.cross(UP)
	var k := 0.67+float(c.prop.get("k",0.0))*0.89
	for q: Dictionary in c.tracks:
		stamp(c,out,q.at,q.d,k,0.0)
		for i in 7:
			out.append(VoxelShape.cube(q.at-q.d*i*0.103+UP*0.046,0.113-i*0.012,INK[0],0.056))
	for q: Dictionary in c.blooms:
		var u := 1.0 if c.quiet else smoothstep(0.0,0.13,c.age-float(q.born))
		var end: Vector3 = q.p.to_global(q.lp) if is_instance_valid(q.p) else q.at+UP*0.79
		stamp(c,out,q.at.lerp(end,u),q.d,k,u)
	for foot: Vector3 in c.posts:
		var seat := foot+UP*0.62
		for s: float in [-1.0,1.0]:
			Line.line(out,foot+x*s*0.33,seat+x*s*0.29,0.128,INK[0])
			Line.line(out,seat+x*s*0.29,seat+x*s*0.34+UP*0.91,0.104,INK[2])
		for i in 3:
			var a := seat+UP*(0.38+i*0.216)
			Line.line(out,a-x*0.31,a+x*0.31,0.111,OAK if i==2 else INK[1])
		Line.line(out,seat-x*0.41,seat+x*0.41,0.19,INK[1])
		stamp(c,out,foot+d*0.22,d,0.69,0.0)
	if c.altar.is_finite():
		for i in 3:
			stamp(c,out,c.altar+UP*(0.34+i*0.44),d.rotated(UP,i*0.45),0.88,0.67)
	if not c.trap.is_empty():
		stamp(c,out,c.trap.at,d,1.63,0.0)
	if c.coat>0.0:
		var p: VoxelPart = c.casting_arm()
		if is_instance_valid(p):
			stamp(c,out,p.to_global(Vector3.RIGHT*0.115),-p.global_basis.z,0.38,0.49)
