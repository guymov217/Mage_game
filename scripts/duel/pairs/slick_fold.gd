extends RefCounted
## A whole prop stays in the map registry at its original pid. Its
## collision and bot footprint are absent while its animal is loose.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const SEAL := &"ord_scale_lease"
const GREEN := Color("256454")
const SILVER := Color("e3fff3")
const JADE := Color("56d8af")
const FIN := Color("ff9355")
const GILL := Color("1d3245")
const UP := Vector3.UP


static func safe(b: Breakable) -> bool:
	if not is_instance_valid(b) or b.is_queued_for_deletion() or b.broken or b.has_meta(SEAL) or b._assembled or b._note_queued:
		return false
	if not is_instance_valid(b.whole_shape) or b.whole_shape.disabled or b.collision_layer==0 or b.whole_shape.shape==null:
		return false
	if (b.structure!=null and b.carrying) or b.family=="tile" or b.get_meta(&"tag","")=="floor":
		return false
	return true


static func hide_piece(c: Node,b: Breakable) -> Dictionary:
	if not safe(b):
		return {}
	var box: AABB = c.Growth.box_of(b)
	if box.size.length()>3.85 or box.size.y<0.17 or box.size.x>2.95 or box.size.z>2.95:
		return {}
	var q := {"b":b,"box":box,"index":b.obs.find(b.foot) if not b.foot.is_empty() else -1,
		"layer":b.collision_layer,"shown":b.visible,"origin":b.global_transform}
	b.set_meta(SEAL,c.get_instance_id())
	b.broken = true
	b.collision_layer = 0
	b.visible = false
	if q.index>=0:
		b.obs.remove_at(q.index)
	return q


static func held(c: Node,q: Dictionary) -> bool:
	return not q.is_empty() and is_instance_valid(q.b) and not q.b.is_queued_for_deletion() and q.b.get_meta(SEAL,0)==c.get_instance_id()


static func put_back(c: Node,q: Dictionary,restore: bool,check := true) -> bool:
	if not held(c,q):
		return false
	var b: Breakable = q.b
	if restore and check:
		if not is_instance_valid(b.whole_shape) or not b.is_inside_tree() or not b.global_transform.is_equal_approx(q.origin):
			restore = false
		else:
			var probe := PhysicsShapeQueryParameters3D.new()
			probe.shape = b.whole_shape.shape
			probe.transform = b.whole_shape.global_transform
			probe.collision_mask = VoxelPart.LAYER_BODY
			probe.exclude = [b.get_rid()]
			restore = b.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()
	b.remove_meta(SEAL)
	b.broken = false
	if not restore:
		b.away()
		return false
	b.collision_layer = q.layer
	b.visible = q.shown
	if q.index>=0 and not b.foot in b.obs:
		b.obs.insert(mini(q.index,b.obs.size()),b.foot)
	return true


static func hide_grip(c: Node,f: Fighter,limb: VoxelPart=null,remaining := 0.0) -> void:
	for g: Node in c.get_tree().get_nodes_in_group("pair_grips"):
		if g.done or g.f!=f:
			continue
		if limb==null:
			g.release("slipped")
		elif limb in g.limbs and not g.has_meta(&"ord_fish_slipped"):
			g.set_meta(&"ord_fish_slipped",true)
			g.left *= remaining
			if g.left<0.08:
				g.release("slipped")


static func skin(out: Array,at: Vector3,d: Vector3,w: float,t: float) -> void:
	var a := d.cross(UP).normalized()
	if a.is_zero_approx():
		a = Vector3.RIGHT
	for i in range(-1,2):
		var z := at+a*w*0.62*i-UP*w*(0.31*absi(i)+0.08*sin(t*7.0))
		var size_ := 0.32*w
		Ink.line(out,z-a*size_,z-UP*size_,size_*0.67,SILVER,0.98)
		Ink.line(out,z+a*size_,z-UP*size_,size_*0.67,JADE,0.75)


static func paint(out: Array,c: Node,pet: Node,folded: bool) -> void:
	if not is_instance_valid(pet) or pet.dead:
		return
	var s: Vector3 = pet.hull.shape.size
	var way: Vector3 = pet.face
	var side := way.cross(UP)
	var t := 0.0 if c.quiet else float(c.age)
	var born := clampf((float(c.age)-float(pet.get_meta(&"ord_scale_born",0.0)))*4.8,0.0,1.0)
	var beat := 0.0 if c.quiet else sin(float(pet.path)*9.2+t*2.1)
	var center: Vector3 = pet.global_position+pet.hull.position+UP*beat*0.017
	var jaw := center+way*0.49/(maxf(absf(way.x)/s.x,absf(way.z)/s.z))
	var k := clampf(s.length()*0.19,0.095,0.33)
	var bite := maxf(0.0,1.0-absf(t-float(pet.snap)-0.073)*7.4)
	var w := clampf(s.length()*0.11,0.071,0.21)
	for a: float in [-1.0,1.0]:
		for b: float in [-1.0,1.0]:
			var toe := Vector3(a*s.x,0.0,b*s.z)*0.42
			var hip := center+toe-UP*s.y*0.23
			var foot: Vector3 = pet.global_position+toe*1.18+way*beat*a*b*0.072+UP*(0.028+maxf(0.0,beat*a*b)*0.043)
			Ink.line(out,hip,hip.lerp(foot,born),w*0.72,GILL)
			Ink.line(out,foot,foot+way*k*born,w*0.57,FIN)
			var edge := center+toe
			Ink.line(out,edge-UP*0.34*s.y,edge+UP*0.5*s.y,w,GREEN)
			Ink.line(out,edge+UP*0.44*s.y,center+UP*0.48*s.y,w,SILVER if folded else JADE)
		var eye := jaw+side*a*k*0.75+UP*k*0.74
		out.append(VoxelShape.cube(eye,w*0.73,FIN,1.14))
		Ink.line(out,jaw+side*a*k,jaw+way*k*born,w,JADE,1.11)
		Ink.line(out,jaw+side*a*k-UP*w,jaw+way*k-UP*(w+k*(bite+0.24)),w*0.74,SILVER)
	for j in 4:
		var x := (j/3.0-0.5)*s.x*0.75
		var axis := center+Vector3(x,0,0)
		Ink.line(out,axis-Vector3.BACK*s.z*0.42,axis+Vector3.BACK*s.z*0.46,w*1.45,GILL if folded else GREEN)
		skin(out,axis+UP*s.y*0.49,Vector3.RIGHT,s.z*0.39,t+j)
	var tail := center-(jaw-center)
	Ink.line(out,tail,tail-way*k*1.3+side*beat*k,w,FIN)
	skin(out,jaw+UP*k*0.31+way*(k*0.79),way,k,t)
