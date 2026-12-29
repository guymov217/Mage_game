extends "res://scripts/duel/pairs/root_gate.gd"
## The same floor probe as Root Gate ends in a fence, never a swing.
## The contacts use a body-only mask so spell and visibility rays pass.
var hedge := []
var cover: SpellFx
var expiry := INF
var next_nick := {}
var whip := {}
var blunt := false


func release_look() -> Dictionary:
	return {"chunks":Leaf.LEAVES,"sparks":[Color("fff096"),Leaf.LEAVES[3]],"light":Leaf.LEAVES[1],"n":15}


func wall() -> void:
	_race(feet_point(),ev.lock_point,0.74,false)


func nova() -> void:
	_ring(feet_point(),minf(spec.radius_m,float(cfg.ring_rad_m)*1.47))


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.23):
		_ring(at,0.73)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		var d := from.direction_to(p.global_position)
		_nick(f,p,d if not d.is_zero_approx() else flat_aim(),k)
		return
	super(f,p,from,k)


func _tell(f: Fighter,way: Vector3,speed: float) -> void:
	pay_off(f,way,speed,{"kind":"plaster","colors":Leaf.LEAVES,"fill":0.15,"size":0.059,"climb_s":0.13,"burn_s":0.19,"linger_s":0.47,"top":0.43},"nature")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var at: Vector3 = q.road[-1]
	if spec.form=="beam":
		whip = {"path":q.road,"born":age}
		_lash(q)
		return
	if q.full or spec.form=="rune":
		_ring(at,float(cfg.ring_rad_m) if q.full else 0.61)
		return
	var side: Vector3 = q.d.cross(UP)
	var length := Tuning.f("combo.sawgrass.length_m")
	# Stop both ends separately, including at a broken tile or step.
	for sign_: float in [-1.0,1.0]:
		var a := at
		for i in 5:
			var b := _ground_step(a,a+side*sign_*length*0.1)
			if not b.is_finite():
				break
			_leaf(a,b)
			a = b


func _ring(at: Vector3,radius: float) -> void:
	var n := int(cfg.ring_n)
	for i: int in n:
		var a := ground(at+flat_aim().rotated(UP,TAU*i/n)*radius+UP*0.36,0.79)
		var b := ground(at+flat_aim().rotated(UP,TAU*(i+1)/n)*radius+UP*0.36,0.79)
		if a.is_finite() and b.is_finite() and sees(at+UP*0.13,a+UP*0.13) and sees(a+UP*0.16,b+UP*0.16):
			_leaf(a,b)


func _leaf(a: Vector3,b: Vector3) -> void:
	var center := a.lerp(b,0.5)
	if a.distance_to(b)<0.08 or hedge.size()>=14:
		return
	if not is_instance_valid(cover):
		cover = SpellFx.new()
		cover.name = "SawgrassFence"
		add_child(cover)
		expiry = age+float(cfg.wall_s)
		var spells := court.get_node_or_null("DuelSpells") as DuelSpells
		if spells!=null:
			spells._track_wall(ev.slot,cover)
		else:
			var count := 1
			for c: Node in home.casts:
				if is_instance_valid(c) and c!=self and not c.retired and c.source==source and c.spec.subject=="nature" and c.spec.payload=="blades" and is_instance_valid(c.cover):
					count += 1
					if count>Tuning.i("duel.max_walls"):
						c.retire()
		cue("stone_whistle",center)
	var fence := StaticBody3D.new()
	fence.collision_layer = 0
	fence.collision_mask = VoxelPart.LAYER_BODY
	var piece := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(cfg.width_m),0.072,a.distance_to(b)+0.041)
	piece.shape = box
	piece.position = UP*0.036
	fence.add_child(piece)
	fence.position = to_local(center)
	fence.basis = Basis.looking_at((b-a).slide(UP).normalized(),UP)
	add_child(fence)
	hedge.append({"a":a,"b":b,"body":fence,"shape":piece,"born":age,"u":0.0})
	note("hedge",center)


func _lash(q: Dictionary) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not valid(f) or age<float(next_nick.get(id,0.0)):
			continue
		for foot: Vector3 in q.road:
			var p := _shin(f,foot)
			if p!=null and p.global_position.distance_to(foot+UP*float(cfg.shin_m))<=0.61 and sees(foot+UP*0.2,p.global_position):
				_nick(f,p,q.d,0.79)
				break


func _nick(f: Fighter,p: VoxelPart,d: Vector3,k: float) -> void:
	if blunt or not valid(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if age<float(next_nick.get(id,0.0)) or warded(f,d,p.global_position,"nature"):
		return
	var first := not struck.has(id)
	var h := blow(f,p,p.global_position,d,budget*float(cfg.nick_k)*k,"blades","cut")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.nick_m))
	h.can_sever = false
	next_nick[id] = age+float(cfg.again_s)
	note("edge",p)
	note("nicks",int(told.get("nicks",0))+1)
	if first:
		# The first rising ring pushes away from the contacted edge.
		# Repeated nicks never pay another shove.
		_tell(f,d,1.12 if spec.form in ["nova","raise"] else 0.0)
	splash(p.global_position,UP,6,1.23,0.049,Leaf.LEAVES,0.45)


func _block(row: Dictionary,f: Fighter,dt: float) -> void:
	if not valid(f) or (not f is Creature and f.in_air()):
		return
	var at: Vector3 = Geometry3D.get_closest_point_to_segment(f.torso.global_position,row.a,row.b)
	var p := _shin(f,at)
	if p==null:
		return
	var offset := (f.torso.global_position-at).slide(UP)
	var gap := offset.length()
	if gap>0.54+p.half_ext.x or not sees(at+UP*0.22,p.global_position):
		return
	var normal := offset.normalized() if gap>0.015 else -flat_aim()
	var velocity := f.torso.linear_velocity.slide(UP)
	var pushing := velocity.dot(normal)<-float(cfg.brace_mps) or f.last_move.dot(normal)<-0.11
	if not next_nick.has(f.get_instance_id()) or pushing:
		_nick(f,p,normal,1.0)
	if pushing and gap<0.37:
		carry(f,velocity.slide(normal),12.0,dt)


func advance(dt: float) -> void:
	for q: Dictionary in races.duplicate():
		_run(q,dt)
	if not whip.is_empty() and age-float(whip.born)>0.25:
		whip.clear()
	if hedge.is_empty():
		return
	if age>=expiry or not is_instance_valid(cover) or cover.done:
		_clear()
		return
	for row: Dictionary in hedge:
		var u := smoothstep(0.0,float(cfg.rise_s),age-float(row.born))
		row.u = u
		var shape: CollisionShape3D = row.shape
		var box := shape.shape as BoxShape3D
		var high := lerpf(0.072,float(cfg.height_m),u)
		box.size.y = high
		shape.position = UP*high*0.5
		if u>0.19:
			for f: Fighter in others():
				_block(row,f,dt)


func _clear() -> void:
	for row: Dictionary in hedge:
		if is_instance_valid(row.body):
			row.body.collision_mask = 0
			row.body.queue_free()
	hedge.clear()
	if is_instance_valid(cover) and not cover.done:
		cover.finish_now()


func moving() -> bool:
	return not races.is_empty() or not hedge.is_empty() or not whip.is_empty()


func release_all() -> void:
	super()
	_clear()
	whip.clear()


func _touching(at: Vector3,r: float) -> bool:
	for row: Dictionary in hedge:
		var foot := Geometry3D.get_closest_point_to_segment(at,row.a,row.b)
		foot.y += clampf(at.y-foot.y,0.0,float(cfg.height_m)*float(row.u))
		if foot.distance_to(at)<=r+float(cfg.width_m):
			return true
	return false


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	if _touching(at,r):
		for row: Dictionary in hedge:
			splash(row.a+UP*0.48,UP,4,1.58,0.084,Leaf.FIRE)
		_clear()
		note("burnt",at)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school=="earth" and _touching(at,r):
		blunt = true
		note("dulled",at)


func paint(out: Array) -> void:
	if retired:
		return
	if held>=0.0 and not jet.is_empty():
		var beam_a: Vector3 = jet.from
		var beam_b: Vector3 = jet.to
		for strip in 9:
			Ink.line(out,beam_a.lerp(beam_b,strip/9.0),beam_a.lerp(beam_b,(strip+1)/9.0),0.096,Color("ddef8a") if strip%3 else Color("c6ffcb"),1.18)
	for q: Dictionary in races:
		_trail(out,q.road,0.058)
	if not whip.is_empty():
		_trail(out,whip.path,0.18+0.58*sin(PI*(age-float(whip.born))/0.25))
	if not trap.is_empty():
		for j in 5:
			var d := flat_aim().rotated(UP,TAU*j/5.0)
			_branch(out,trap.at+UP*0.092,trap.at+d*0.44+UP*0.17)
	if coat>0.0 and is_instance_valid(source):
		var at := source.torso.global_position
		for j in 8:
			var d := flat_aim().rotated(UP,TAU*j/8.0)
			Ink.line(out,at+d*0.22-UP*0.29,at+d*0.32+UP*0.21,0.072,Leaf.LEAVES[j%4])
	for row: Dictionary in hedge:
		var side: Vector3 = (row.b-row.a).normalized()
		for j in 6:
			var root: Vector3 = row.a.lerp(row.b,j/6.0)
			var tip: Vector3 = root+UP*(0.077+float(row.u)*float(cfg.height_m)*(0.74+0.17*cos(j*2.11)))
			tip += side.cross(UP)*(0.114*sin(j*3.1+(0.0 if quiet else age*3.7)))
			var fold := root.lerp(tip,0.58)+side*0.132
			Ink.line(out,root,fold,0.088,Leaf.LEAVES[j%4])
			Ink.line(out,fold,tip,0.073,Leaf.LEAVES[(j+1)%4])
			Ink.line(out,fold+side*0.04,tip+UP*0.063,0.034,Leaf.BARK[0] if blunt else Color("fff5ac"),0.86)


func _trail(out: Array,path: PackedVector3Array,h: float) -> void:
	for i in range(1,path.size()):
		Ink.line(out,path[i-1]+UP*h,path[i]+UP*h,0.083,Leaf.BARK[i%4])
		if i%2==0:
			Ink.line(out,path[i]+UP*h,path[i]+UP*(h+0.143)+flat_aim()*0.074,0.037,Leaf.LEAVES[i%4])
