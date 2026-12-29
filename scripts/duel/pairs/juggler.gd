extends "res://scripts/duel/pairs/amber_pack.gd"
## One flotation lease follows the first paid bite. Later bites steer
## the body inside it. A wall stops drift without capturing the victim.
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
const LILAC := Color("e6d8ff")
const VIOLET := Color("793f9d")
const RED := Color("ec6453")
var rides := {}
var next_hit := {}
var grounded := {}


func initial(pet: Pet) -> float:
	return 0.81 if pet.small else 1.0


func burst() -> void:
	for sign_: float in [-1.0,1.0]:
		var d := flat_aim().rotated(UP,sign_*0.48)
		introduce(start_at+d*0.83,d,float(cfg.sprint_s),true)


func raise() -> void:
	introduce(start_at+flat_aim()*0.86,flat_aim(),INF)


func nova() -> void:
	var pet := introduce(start_at+across*0.83,flat_aim(),float(cfg.pet_s))
	if pet==null:
		return
	var a := source.torso.global_position
	for row_: Array in near(a,float(cfg.ring_m)):
		var f: Fighter = row_[0]
		var p: VoxelPart = row_[2]
		if not can_bite(f) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
			continue
		var at := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var d := a.direction_to(at)
		if d.is_zero_approx() or not pet.clear_line(a,at) or warded(f,d,at,"beasts"):
			continue
		var h := blow(f,p,at,d,budget*float(cfg.bite_k),"beasts","blunt")
		if h==null:
			continue
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.48,1.14)))
		pay_off(f,d,1.24,Ink.pay(false),"beasts")
		if f is Creature and trial_id>0:
			h.set_meta(&"gauge_body",true)
			Arrival.ticket(self,h,f,p)
		receipts.append({"f":f,"p":p,"h":h,"pet":pet,"k":pet.amount,"squeeze":true,"paid":false,"end":age+0.32})
		next_hit[f.get_instance_id()] = age+float(cfg.rest_s)
		note("pressure",f.get_instance_id())
	splash(a,UP,16,3.65,0.074,[LILAC,RED,PAPER],0.78)


func _wall(f: Fighter,d: Vector3) -> bool:
	var side := d.cross(UP)
	for shift: float in [-0.21,0.0,0.21]:
		var a := f.torso.global_position+side*shift
		var ray := PhysicsRayQueryParameters3D.create(a,a+d*float(cfg.brace_m),MASK)
		ray.hit_from_inside = true
		for pet: Pet in pets:
			if is_instance_valid(pet):
				var exclude := ray.exclude
				exclude.append(pet.get_rid())
				ray.exclude = exclude
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return true
	return false


func _bump(f: Fighter,dv: Vector3) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze and p.fighter==f:
			p.apply_central_impulse(dv*p.mass)


func landed(q: Dictionary) -> void:
	var f: Fighter = q.f
	var id := f.get_instance_id()
	if grounded.has(id) or not mobile(f):
		return
	var d: Vector3 = q.h.velocity.slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	if not rides.has(id):
		var span := control(f,Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share"))
		if span<=0.0:
			return
		var a := f.torso.global_position
		rides[id] = {"f":f,"end":age+span,"start":a,"d":d,"hits":1,"pushed":false,"braced":false}
		_bump(f,UP*float(cfg.pop_mps))
		cue("bubble_out",a)
		note("floating",id)
	else:
		var s: Dictionary = rides[id]
		if age>=float(s.end) or s.braced:
			return
		s.d = d
		s.hits = int(s.hits)+1
		var velocity := f.torso.linear_velocity.slide(UP)
		var limit := float(cfg.max_mps)
		var next := (velocity+d*float(cfg.bat_mps)).limit_length(limit)
		if not _wall(f,d):
			_bump(f,(next-velocity).limit_length(float(cfg.bat_mps)))
			cue("rune_carve",q.p.global_position)
			note("bat",s.hits)


func strike_pet(pet: Pet,q: Dictionary,_squeeze := false) -> bool:
	var id: int = q.f.get_instance_id()
	if age<float(next_hit.get(id,0.0)):
		return false
	if not super(pet,q,true):
		return false
	next_hit[id] = age+float(cfg.rest_s)
	pet.orbit += PI*0.78
	return true


func _drop(id: int,why: String) -> void:
	if not rides.has(id):
		return
	rides.erase(id)
	grounded[id] = true
	note(why,id)


func _ride(id: int,s: Dictionary,dt: float) -> void:
	var f: Fighter = s.f
	if age>=float(s.end) or not is_instance_valid(f) or not f.alive or not home.can_hit(f) or not is_instance_valid(f.torso) or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.state in ["down","rising"]:
		_drop(id,"fell")
		return
	var a := f.torso.global_position
	var delta: Vector3 = a-s.start
	if delta.length()>Tuning.f("levitation.max_drift_m"):
		_drop(id,"limit")
		return
	var d := f.torso.linear_velocity.slide(UP)
	if not s.braced and d.length()>0.19 and _wall(f,d.normalized()):
		s.braced = true
		_bump(f,-d.limit_length(float(cfg.max_mps)))
		note("braced",id)
	if not s.braced and f.in_air() and d.length()<float(cfg.drift_mps):
		_bump(f,(s.d as Vector3)*minf(float(cfg.drift_mps)-d.length(),dt*2.74))
	var top := f.head if is_instance_valid(f.head) and not f.head.severed and not f.head.missing else f.torso
	var ray := PhysicsRayQueryParameters3D.create(top.global_position,top.global_position+UP*(top.half_ext.y+0.28),MASK)
	var room := get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var rise := clampf((float(cfg.lift_m)-delta.y)*4.5,-0.47,float(cfg.pop_mps))
	Lift._drive(f,rise if room else minf(rise,0.0),dt,true)


func maintain(dt: float) -> void:
	for id: int in rides.keys():
		_ride(id,rides[id],dt)


func advance(pet: Pet,dt: float) -> void:
	var guard := spec.form=="raise"
	var lane := spec.form=="wall"
	var home_at := feet_point() if guard else center
	var q := pet.choose(float(cfg.seek_m),false)
	if not q.is_empty():
		var delta: Vector3 = (q.at-home_at).slide(UP)
		if (guard and delta.length()>float(cfg.guard_m)) or (lane and absf(delta.dot(flat_aim()))>float(cfg.wall_m)) or (spec.form=="burst" and delta.normalized().dot(flat_aim())<0.42):
			q.clear()
	var pace := float(cfg.step_mps)
	if not q.is_empty():
		var d: Vector3 = (q.at-pet.global_position).slide(UP).normalized()
		if not d.is_zero_approx():
			pet.face = d
		if q.gap<=float(cfg.bite_m)*sqrt(pet.amount):
			strike_pet(pet,q,true)
			return
		var goal: Vector3 = q.at
		if rides.has(q.f.get_instance_id()):
			goal += d.cross(UP)*sin(pet.orbit)*0.48
		pet.walk(goal,dt,pace)
	elif target_point.is_finite():
		pet.walk(target_point,dt,pace)
	elif lane:
		pet.orbit += dt*3.84
		pet.walk(center-across*cos(pet.orbit)*float(cfg.half_m),dt,pace)
	elif guard:
		pet.walk(home_at+flat_aim()*0.94,dt,pace)
	elif spec.form in ["bolt","burst"]:
		pet.walk(pet.global_position+pet.face,dt,pace)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if school=="gravity":
		for id: int in rides.keys():
			var f: Fighter = rides[id].f
			if not is_instance_valid(f) or brushes(f,at,r+0.31)!=null:
				_drop(id,"grounded")
		for q: Dictionary in receipts:
			if is_instance_valid(q.p) and q.p.global_position.distance_to(at)<r+0.31:
				grounded[q.f.get_instance_id()] = true
	if school=="psychic" and pets.is_empty():
		for id: int in rides.keys():
			_drop(id,"released")


func extra() -> bool:
	return not rides.is_empty()


func leave() -> void:
	rides.clear()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in rides.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		for i in 13:
			var d := Vector3.RIGHT.rotated(UP,i*2.19+t*3.3)
			var pos: Vector3 = q.f.torso.global_position+d*0.414+UP*(0.136*i-0.85)
			Ink.line(out,pos,pos+d.cross(UP)*0.083-UP*0.067,0.06,LILAC,0.88)
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var d := pet.face
		var x := d.cross(UP)
		var k := pet.amount
		var bounce := absf(sin(pet.path*5.7+t*4.2))
		var snap := clampf(1.0-(age-pet.snap)/0.22,0.0,1.0)
		var a := pet.global_position+pet.hull.position+UP*(bounce*0.069-0.04)
		var nose := a+(d*0.237+UP*0.109)*k
		Ink.line(out,a-d*0.227*k,nose,0.221*k,VIOLET)
		Ink.line(out,a-d*0.212*k,a+(-d*0.45+UP*0.267)*k,0.081*k,LILAC)
		out.append(VoxelShape.cube(nose,0.143*k,RED,0.42))
		for s: float in [-1.0,1.0]:
			var eye := nose+(x*s*0.091+UP*0.069-d*0.047)*k
			Ink.line(out,eye,eye+(x*s*0.102+UP*0.142-d*0.092)*k,0.083*k,PAPER)
			out.append(VoxelShape.cube(eye+d*0.047*k,0.057*k,DASH,0.0))
			var paw := a+(x*s*0.244+d*(0.193+snap*0.24)+UP*(0.049+snap*0.251))*k
			Ink.line(out,a,paw,0.083*k,LILAC,1.08)
			out.append(VoxelShape.cube(paw,0.169*k,GOLD,0.0))
			var foot := a+(x*s*0.119-d*0.192-UP*(0.213+bounce*0.065))*k
			Ink.line(out,a,foot,0.11*k,PAPER)
			out.append(VoxelShape.cube(foot+d*0.092*k,0.129*k,RED,0.0))
			var ball := a+(x*s*cos(t*5.4)*0.239+UP*(0.41+0.135*sin(t*5.4)*s))*k
			out.append(VoxelShape.cube(ball,0.104*k,LILAC,1.19))
