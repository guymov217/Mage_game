extends "res://scripts/duel/pairs/pond_fold.gd"
## The head is a swept hull. Its visible dimensions, reach, health
## and impact mass change together. A low passage can stop growth.
var amount := 1.0
var mass_kg := 0.0
var max_hp := 0.0
var base_hp := 0.0
var hull: CollisionShape3D
var ribbon: StaticBody3D
var track := PackedVector3Array()
var trailing := PackedVector3Array()
var held_by: Node3D
var latched: Fighter
var orbit := 0.0
var waiting := false
var cut_back := false


func fit(k: float) -> bool:
	k = clampf(k,Tuning.f("size.min_scale"),Tuning.f("size.max_scale"))
	if hull==null:
		hull = get_child(0) as CollisionShape3D
		base_hp = hp
		max_hp = hp
	if is_equal_approx(k,amount) and mass_kg>0.0:
		return true
	var size_ := (Vector3(0.39,0.34,0.43) if pair.spec.subject=="size" else Vector3(0.46,0.43,0.49))*k
	var center := UP*(0.061+size_.y*0.5)
	if k>amount:
		var box := BoxShape3D.new()
		box.size = size_
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(Basis.IDENTITY,global_position+center)
		q.collision_mask = SOLID
		q.exclude = ignored()
		if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			return false
	var fraction := hp/maxf(max_hp,0.001)
	amount = k
	max_hp = base_hp*clampf(k,0.58,1.87)
	hp = fraction*max_hp
	mass_kg = float(pair.cfg.beast_kg)*minf(Tuning.f("size.max_mass_mult"),pow(k,Tuning.f("size.mass_exponent")))
	(hull.shape as BoxShape3D).size = size_
	hull.position = center
	return true


func ignored() -> Array[RID]:
	var list: Array[RID] = [get_rid()]
	if is_instance_valid(ribbon):
		list.append(ribbon.get_rid())
	return list


func floor_at(a: Vector3,drop := 0.49) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(a+UP*0.171,a-UP*drop,SOLID,ignored())
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if not hit.is_empty() and hit.normal.y>0.67 else Vector3.INF


func clear_line(a: Vector3,b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var ray := PhysicsRayQueryParameters3D.create(a,b,SOLID,ignored())
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func choose(distance: float,through_corner: bool) -> Dictionary:
	var a := global_position+hull.position
	var choice := {}
	for f: Fighter in pair.others():
		if not pair.can_bite(f,prey):
			continue
		var p: VoxelPart = pair.brushes(f,a,distance)
		if not is_instance_valid(p) or p.fighter!=f:
			continue
		var b := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var gap := a.distance_to(b)
		if gap>distance:
			continue
		var open := clear_line(a,b)
		if not open and not through_corner:
			continue
		distance = gap
		choice = {"p":p,"f":f,"at":b,"gap":gap,"open":open}
	return choice


func walk(goal: Vector3,dt: float,speed: float) -> void:
	var delta := (goal-global_position).slide(UP)
	if delta.length()<0.047:
		return
	var d := delta.normalized()
	var angles := [0.0,0.56,-0.56,1.16,-1.16,1.52,-1.52]
	for angle: float in angles:
		var course := d.rotated(UP,angle)
		var step := course*minf(speed*dt,delta.length())
		var foot := floor_at(global_position+step)
		if not foot.is_finite() or absf(foot.y-global_position.y)>0.14:
			continue
		var move := foot-global_position
		if test_move(global_transform,move):
			continue
		face = course
		var prev := global_position
		move_and_collide(move)
		path += global_position.distance_to(prev)
		return


func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or p.ward_hit or p.caster==pair.source or not h.get("first",false):
		return
	var body: Variant = h.get("collider")
	if body!=self and (not is_instance_valid(ribbon) or body!=ribbon):
		return
	if p.school=="psychic":
		retire("scared")
	elif p.school=="size":
		pair.diminish(self)
	else:
		hp -= clampf(p.mass_kg*float(h.get("speed",p.vel.length()))*0.22,0.27,3.54)
		if hp<=0.0:
			retire("slain")


func retire(reason := "evicted") -> void:
	if dead:
		return
	if is_instance_valid(held_by) and not held_by.done:
		held_by.release("loose")
	if is_instance_valid(ribbon):
		ribbon.collision_layer = 0
	super(reason)
