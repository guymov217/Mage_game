extends "res://scripts/duel/pairs/woken_club.gd"
## Reuse the real summon slot and material hull only. A porter
## never calls the attack, lunge, chase or grip of an armed club.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("f4fffe")
var ward: Fighter
var max_hp := 0.0
var next_turn := 0.0
var planted := false
var model := ""


func stand(c: Node3D,item: Dictionary,point: Vector3,protect: Fighter,way: Vector3) -> void:
	wake(c,item,point)
	ward = protect
	model = item.model
	hp = float(item.hp)
	max_hp = hp
	finish_at = pair.age+float(pair.cfg.guard_s)
	loose = true
	var col := get_child(0) as CollisionShape3D
	var shape := col.shape as BoxShape3D
	shape.size = Vector3(0.87,1.57,0.42)
	axis = way.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = pair.flat_aim()
	side = axis.cross(UP)
	look_at(global_position+axis,UP)
	collision_mask = MASK
	# The first little jerk is an actual swept movement, not a warp.
	_advance(global_position+axis*float(pair.cfg.jerk_m),float(pair.cfg.walk_mps),0.05)


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or not is_instance_valid(pair) or pair.retired or contact.get("collider")!=self or p.ward_hit or not contact.get("first",false) or p.cast==pair.cast_id:
		return
	if p.school=="necromancy":
		pair.note("unbound",origin_id)
		retire()
		return
	var j := maxf(float(contact.get("J",0.0)),p.mass_kg*float(contact.get("speed",0.0)))
	hp -= maxf(0.31,j*j*Breakable.DAMAGE_K)
	pair.note("intercepted",p.cast)
	pair.note("remaining",hp)
	pair.cue("rock_knock",global_position)
	if hp<=0.0:
		pair.note("splintered",origin_id)
		retire()


func _think() -> void:
	var a := ward.torso.global_position
	var best := INF
	foe = null
	for f: Fighter in pair.others():
		if not pair.adversary(f) or not is_instance_valid(f.torso):
			continue
		var b := f.torso.global_position
		var dist := a.distance_squared_to(b)
		if dist<best and _clear(b):
			foe = f
			best = dist
	if foe==null:
		target = Vector3.INF
		return
	var d := (foe.torso.global_position-a).slide(UP).normalized()
	if d.is_zero_approx():
		target = Vector3.INF
		return
	var to := a+d*minf(float(pair.cfg.guard_m),sqrt(best)*0.44)
	var ignore: Array[RID] = [get_rid()]
	var ray := PhysicsRayQueryParameters3D.create(to+UP*0.38,to-UP*2.61,MASK,ignore)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or floor_hit.normal.y<0.64:
		target = Vector3.INF
		return
	target = floor_hit.position+UP*0.99
	axis = d
	side = axis.cross(UP)
	look_at(global_position+axis,UP)


func step(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(ward) or not ward.alive or not pair.friend(ward) or pair.age>=finish_at:
		retire()
		return
	if pair.age>=next_turn:
		next_turn = pair.age+float(pair.cfg.refresh_s)
		_think()
	if not target.is_finite():
		return
	var dist := global_position.distance_to(target)
	if dist>0.044:
		_advance(target,float(pair.cfg.walk_mps),dt)
	if not planted and global_position.distance_to(target)<=0.14:
		planted = true
		pair.note("planted",origin_id)
		pair.cue("hand_close",global_position)


func paint(out: Array,t: float) -> void:
	if dead:
		return
	var a := global_position
	var rim := Color("4cf2bd")
	var wood := OAK if material not in ["iron","bronze"] else STEEL
	for i in range(-2,3):
		if hp<0.48*max_hp and i==-1:
			continue
		var base := a+side*0.168*i
		Ink.line(out,base-UP*0.68,base+UP*0.68,0.185,wood,0.42)
	for s: int in [-1,1]:
		var post := a+side*0.414*s
		Ink.line(out,post-UP*0.74,post+UP*0.74,0.071,WHITE,0.83)
		var crossbar := a+UP*0.61*s
		Ink.line(out,crossbar-side*0.41,crossbar+side*0.41,0.106,COPPER,0.71)
		for face: int in [-1,1]:
			var eye := a+side*0.153*s+axis*0.138*face+UP*0.28
			Ink.line(out,eye,eye+UP*0.109,0.092,rim,1.22)
			Ink.line(out,eye+UP*0.18-side*0.07*s,eye+UP*0.23+side*0.13*s,0.057,WHITE,0.77)
		var leg := a+side*0.27*s-UP*0.688
		var k := sin(stride+s*PI*0.5)
		var foot := leg+axis*0.161*k-UP*(0.24-0.071*absf(k))
		Ink.line(out,leg,foot,0.104,rim,1.0)
		Ink.line(out,foot-axis*0.081,foot+axis*0.16,0.133,COPPER,0.66)
