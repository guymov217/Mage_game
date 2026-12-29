extends RefCounted
## Both calls use actual brittle matter. Keep a per-cast cap even for a
## permanent guardian. A sound may reach round a corner but a burst of
## glass cannot break something farther down the hall on its own.
const Quill := preload("res://scripts/duel/pairs/wing_etch.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const U := Vector3.UP
const DARK := Color("32234d")
const FOLD := Color("7c549c")
const PALE := Color("fff8ce")
const EAR := Color("f67c8b")
const MINT := Color("65ffd0")
const SKY := Color("47c5ff")
const RED := Color("b54534")
const GOLD := Color("f9ae52")
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var broken := {}


func brittle(c: Node,at: Vector3,r: float,body: CollisionObject3D = null) -> void:
	var top := int(c.cfg.shatter_n)
	if broken.size()>=top:
		return
	var skip: Array[RID] = []
	if is_instance_valid(body):
		skip.append(body.get_rid())
	for b: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(b) or b.broken or b.kind not in ["ice","glass","crystal"] or b.is_queued_for_deletion():
			continue
		if not c.court.is_ancestor_of(b) or broken.has(b.get_instance_id()):
			continue
		var box := Growth.box_of(b)
		var edge := at.clamp(box.position,box.end)
		if at.distance_to(edge)>r or box.size[box.size.min_axis_index()]>0.35:
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,box.get_center(),MASK,skip)
		var h: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
		if not h.is_empty() and SolidPieces.breakable_of(h.collider)!=b:
			continue
		var serial := b.get_instance_id()
		broken[serial] = true
		var d := at.direction_to(box.get_center())
		b.burst_now(edge,d if not d.is_zero_approx() else c.flat_aim(),c.budget*0.087)
		c.note("brittle",serial)
		if broken.size()>=top:
			return
	for other: Node in c.home._alive():
		if other==c or other.retired:
			continue
		for patch: Vector3 in other.ice_points().duplicate():
			if at.distance_to(patch)>r or broken.has(patch):
				continue
			var far := patch+patch.direction_to(at)*minf(0.19,at.distance_to(patch))
			var ray := PhysicsRayQueryParameters3D.create(at,far,MASK,skip)
			if not c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			other.shatter(patch,0.49)
			if "ice" in other and other.ice!=null:
				other.ice.melt(patch,0.49)
			broken[patch] = true
			c.note("ice_crack",patch)
			if broken.size()>=top:
				return


static func arcs(out: Array,a: Vector3,d: Vector3,r: float) -> void:
	var x := d.cross(U).normalized()
	if x.is_zero_approx():
		x = Vector3.RIGHT
	for i in 3:
		for j in range(-6,7):
			var k := j/6.0
			var p := a+x*k*r*(1.0-i*0.143)-d*(k*k*r*0.54+i*0.143)+U*(0.097*i)
			out.append(VoxelShape.cube(p,0.06+0.066*r,[MINT,PALE,SKY][i],1.09))


static func wings(out: Array,a: Vector3,d: Vector3,t: float,perch: bool,k: float) -> void:
	var x := d.cross(U).normalized()
	var raised := 0.43*sin(t*19.4)
	var brow := a+(d*0.17+U*0.084)*k
	Quill.line(out,a-d*0.23*k,brow,0.209*k,DARK,0.18)
	out.append(VoxelShape.cube(brow,0.243*k,FOLD,0.39))
	for s: float in [-1.0,1.0]:
		var side := x*s
		var ear := brow+(side*0.124+U*0.292-d*0.051)*k
		Quill.line(out,brow+side*0.074*k,ear,0.117*k,DARK)
		Quill.line(out,brow+(side*0.087+d*0.066+U*0.106)*k,ear+d*0.042*k,0.059*k,EAR,0.95)
		out.append(VoxelShape.cube(brow+(side*0.061+d*0.12)*k,0.053*k,MINT,1.44))
		var knuckle := a+(side*(0.16 if perch else 0.46)+d*0.153+U*(0.13 if perch else raised))*k
		var wing := a+(side*(0.158 if perch else 0.89)-d*0.246+U*(-0.205 if perch else raised*1.36-0.16))*k
		Quill.line(out,a,knuckle,0.101*k,DARK)
		Quill.line(out,knuckle,wing,0.091*k,MINT,0.92)
		for i in range(1,6):
			var edge := a.lerp(wing,float(i)/5.0)-d*0.084*k*(i%2)
			var joint := a.lerp(knuckle,minf(i*0.325,1.0))
			Quill.line(out,joint,edge,k*(0.096 if i%2 else 0.069),FOLD if i%2 else DARK)
		Quill.line(out,a-d*0.194*k,a+(side*0.11-d*0.345)*k,0.06*k,SKY)


static func throat(out: Array,mouth: Vector3,d: Vector3,w: float) -> void:
	var x := d.cross(U).normalized()
	Quill.line(out,mouth-d*0.11,mouth+d*0.2+U*0.038,0.139,RED)
	Quill.line(out,mouth-U*(0.09+w*0.19),mouth+d*0.18-U*(0.081+w*0.22),0.085,PALE)
	for i in 16:
		var angle := i*TAU/16.0
		var axis := x*cos(angle)+U*sin(angle)
		var at := mouth-U*(0.045+w*0.06)+d*0.194
		out.append(VoxelShape.cube(at+axis*(0.059+w*0.169),0.044+0.036*w,SKY if i%3 else MINT,1.23))


static func hound(out: Array,a: Vector3,d: Vector3,t: float,w: float,move: bool) -> void:
	var x := d.cross(U)
	var back := a+U*0.31-d*0.27
	var chest := a+d*0.167+U*(0.365+0.363*w)
	var head := chest+d*0.158+U*0.14
	Quill.line(out,back,chest,0.307,RED,0.29)
	Quill.line(out,back+U*0.154,chest+U*0.162,0.118,DARK)
	Quill.line(out,back,back-d*0.31+U*0.226,0.105,GOLD)
	out.append(VoxelShape.cube(head,0.286,GOLD,0.42))
	for s: float in [-1.0,1.0]:
		var bend := x*s
		for i in 2:
			var hip := (chest if i else back)+bend*0.108
			var claws := hip+d*(0.089+0.139*s*(1 if i else -1)*sin(t*18.7) if move else 0.076)
			claws.y = a.y+0.048+(0.385*w if i else 0.0)
			var knee := hip.lerp(claws,0.48)-d*0.113
			Quill.line(out,hip,knee,0.094,RED)
			Quill.line(out,knee,claws,0.088,DARK)
			out.append(VoxelShape.cube(claws,0.118,PALE,0.51))
		Quill.line(out,head+bend*0.085,head+bend*0.217+U*0.213-d*0.136,0.105,DARK)
		out.append(VoxelShape.cube(head+bend*0.093+d*0.126+U*0.059,0.052,MINT,1.39))
	throat(out,head+d*0.115,d,w)


static func ripple(out: Array,a: Vector3,r: float,u: float) -> void:
	for i in 28:
		var d := Vector3.FORWARD.rotated(U,TAU*i/28.0)
		var crest := a+d*r*u
		var h := sin(PI*u)*(0.11 if i%3 else 0.37)
		Quill.line(out,crest-d*0.17,crest+U*h,0.084,SKY if i%2 else MINT,1.11)
		out.append(VoxelShape.cube(crest-d*0.21-U*h,0.09,PALE,0.72))
