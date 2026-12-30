extends "res://scripts/duel/pairs/amber_pack.gd"
## One real box animal, one movable mouth, one advertised return slot.
## A transferred body is the original projectile, never a new attack.
const Rim := preload("res://scripts/duel/pairs/portal_lip.gd")
const Trip := preload("res://scripts/duel/pairs/portal_transit.gd")
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
var throat := {}
var ticket := {}
var drop := {}
var fall := {}
var grounded := false
var gulps := 0
var next_gulp := 0.0


func release_look() -> Dictionary:
	return {"chunks":[OCHRE,DASH],"sparks":[TEAL,GOLD],"light":TEAL,"n":13}


func burst() -> void:
	introduce(start_at+flat_aim()*0.74,flat_aim(),float(cfg.rush_s))


func nova() -> void:
	introduce(start_at+flat_aim()*0.97,flat_aim(),float(cfg.pet_s))


func raise() -> void:
	introduce(start_at+flat_aim()*0.83,flat_aim(),INF)


func _register(active: bool) -> void:
	if is_instance_valid(court) and is_instance_valid(court.solid):
		if active and self not in court.solid.blade_walls:
			court.solid.blade_walls.append(self)
		elif not active:
			court.solid.blade_walls.erase(self)


func _free(p: Vector3,r: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = maxf(r,0.08)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY,p)
	query.collision_mask = Path.SOLID
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()


func _book(pet: Pet) -> void:
	if grounded or pet.dead or pet.strikes>0 or age<next_gulp or not drop.is_empty() or not fall.is_empty():
		throat.clear()
		ticket.clear()
		return
	var q := pet.choose(float(cfg.seek_m),false)
	if q.is_empty():
		throat.clear()
		ticket.clear()
		return
	var f: Fighter = q.f
	var dir := pet.global_position.direction_to(q.at).slide(UP).normalized()
	if dir.is_zero_approx():
		dir = pet.face
	var y := 0.18 if pet.waiting else float(cfg.run_h_m)
	var at := pet.global_position+dir*0.42+UP*y
	if not pet.clear_line(pet.global_position+pet.hull.position,at):
		throat.clear()
		return
	var old: Vector3 = throat.get("at",at)
	throat = {"at":at,"prev":old,"dir":dir,"pet":pet,"f":f}
	if not ticket.is_empty() and ticket.f==f:
		return
	ticket.clear()
	var forward := Vector3(sin(f.yaw),0.0,cos(f.yaw))
	var exit := f.torso.global_position-forward*float(cfg.back_m)
	var base := Path._floor(self,Vector3(exit.x,f.ground_level,exit.z))
	if not base.is_finite() or not _free(exit,0.26) or not sees(f.torso.global_position,exit):
		return
	ticket = {"exit":exit,"f":f,"way":forward,"due":age+float(cfg.chime_s)}
	note("exit",exit)
	cue("charge_hum_rise",exit)


func crossing(_a: Vector3,_d: Vector3,_kind: String,_reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if retired or grounded or throat.is_empty() or not is_instance_valid(throat.pet) or throat.pet.dead or p.state!=SolidPieces.FLY or p.form!="bolt" or p.contacts>0 or p.ward_hit or p.has_meta(&"space_crossed") or not is_instance_valid(p.caster) or p.caster!=throat.f or not can_bite(p.caster):
		return {}
	var dir: Vector3 = throat.dir
	var from: Vector3 = throat.prev
	var to: Vector3 = throat.at
	if p.school in ["psychic","arcane"]:
		var point := Geometry3D.get_closest_point_to_segment(to,p.pos,p.pos+motion)
		if point.distance_to(to)<float(cfg.mouth_m) and sees(point,to):
			return {"curtain":self,"fraction":p.pos.distance_to(point)/maxf(0.0001,motion.length()),"dispel":true}
		return {}
	if ticket.is_empty() or ticket.f!=p.caster or age<float(ticket.due) or p.school=="space" or p.vel.dot(dir)>=0.0 or p.mass_kg*p.vel.length()>budget+0.001:
		return {}
	var d := (p.pos-from).dot(dir)
	var advance_m := (to-from-motion).dot(dir)
	if advance_m<=0.0 or d<0 or d>advance_m:
		return {}
	var u := d/advance_m
	var a := p.pos+motion*u
	var offset := a-from.lerp(to,u)
	var radius := maxf(p.radius,p.half.length())
	if offset.length()+radius>float(cfg.mouth_m) or not sees(a,to):
		return {}
	return {"curtain":self,"fraction":u,"at":a,"offset":offset,"radius":radius}


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if retired or grounded or throat.is_empty() or not is_instance_valid(throat.pet) or throat.pet.dead or p.caster!=throat.f or not is_instance_valid(p.caster) or not can_bite(p.caster):
		return false
	if cut.get("dispel",false):
		if p.school=="psychic":
			throat.pet.retire("scared")
		_shut()
		return false
	if ticket.is_empty() or ticket.f!=p.caster or age<float(ticket.due) or p.has_meta(&"space_crossed") or not p.in_flight():
		return false
	var dir: Vector3 = ticket.way
	var rotation := Basis(UP,(-throat.dir).signed_angle_to(dir,UP))
	var exit: Vector3 = ticket.exit
	var end: Vector3 = exit+rotation*cut.offset+dir*float(cut.radius)
	if not _free(exit,0.26) or not _free(end,float(cut.radius)) or not sees(exit,end) or not sees(exit,p.caster.torso.global_position):
		return false
	p.set_meta(&"space_crossed",true)
	p.pos = end
	p.prev = end
	p.basis = rotation*p.basis
	p.prev_basis = p.basis
	p.vel = rotation*p.vel
	p.spin_axis = rotation*p.spin_axis
	gulps += 1
	next_gulp = age+Tuning.f("combo.gullet.gulp_s")
	var pet: Pet = throat.pet
	pet.ready_at = next_gulp
	note("gulp",p.get_instance_id())
	cue("bubble_out",exit)
	splash(exit,dir,14,1.69,0.063,[TEAL,OCHRE],0.74)
	if spec.form!="raise" or gulps>=mini(Tuning.i("combo.gullet.gulps"),int(Tuning.value("lab.freefall").pass_limit)):
		pet.retire("fed")
		_register(false)
		coat = 0.0
		trap.clear()
	throat.clear()
	ticket.clear()
	return true


func advance(pet: Pet,dt: float) -> void:
	if pet.strikes>0 or age<float(cfg.guard_s):
		return
	var q := pet.choose(float(cfg.seek_m),false)
	if not q.is_empty():
		var gap: Vector3 = (q.at-center).slide(UP)
		if (spec.form=="raise" and gap.length()>float(cfg.guard_m)) or (spec.form=="wall" and absf(gap.dot(flat_aim()))>float(cfg.wall_m)) or (spec.form=="nova" and gap.length()>float(cfg.ring_m)) or (spec.form=="burst" and gap.normalized().dot(flat_aim())<0.23):
			q.clear()
	if not q.is_empty():
		if q.gap<=float(cfg.bite_m):
			strike_pet(pet,q)
			return
		pet.walk(q.at,dt,float(cfg.step_mps))
	elif spec.form=="wall":
		pet.orbit += dt*3.67
		pet.walk(center+across*float(cfg.half_m)*cos(pet.orbit),dt,float(cfg.step_mps))
	elif spec.form=="nova":
		pet.orbit += dt*2.83
		pet.walk(center+across.rotated(UP,pet.orbit)*1.47,dt,float(cfg.step_mps))
	elif target_point.is_finite():
		pet.walk(target_point,dt,float(cfg.step_mps))


func landed(q: Dictionary) -> void:
	var f: Fighter = q.f
	q.pet.retire("bitten")
	_register(false)
	ticket.clear()
	throat.clear()
	if grounded or gulps>0 or not Trip.allowed(self,f):
		return
	var at := ground(f.torso.global_position)
	if not at.is_finite():
		return
	drop = {"f":f,"at":at,"due":age+float(cfg.drop_s)}
	note("mouth",at)
	cue("charge_hum_rise",at)


func _land(a: Dictionary) -> void:
	var f: Fighter = a.f
	if not is_instance_valid(f) or not can_bite(f):
		return
	var p := Growth.lowest(f)
	if not is_instance_valid(p):
		return
	var h := blow(f,p,p.global_position,Vector3.DOWN,Trip.fall_J(self,a,float(cfg.fall_k)),"space")
	if h!=null:
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.pit_m)*0.63)
		cue("impact_floor",a.foot)
		note("landed",f.get_instance_id())


func maintain(dt: float) -> void:
	if not drop.is_empty() and age>=float(drop.due):
		var f: Fighter = drop.f
		if is_instance_valid(f) and can_bite(f) and Trip.allowed(self,f):
			fall = Trip.begin(self,f,drop.at,float(cfg.drop_m))
		drop.clear()
	if not fall.is_empty():
		var state := Trip.step(self,fall,dt)
		if not state.is_empty():
			if state=="landed":
				_land(fall)
			fall = {}
	if grounded or pets.is_empty() or not is_instance_valid(pets[0]):
		_register(false)
		throat.clear()
		ticket.clear()
		return
	_book(pets[0])
	_register(not throat.is_empty())


func fold_mouths() -> Array:
	var out := []
	if not throat.is_empty():
		out.append(throat.at)
	if not ticket.is_empty():
		out.append(ticket.exit)
	if not drop.is_empty():
		out.append(drop.at+UP*0.15)
		out.append(drop.at+UP*Tuning.f("space.drop_height_m"))
	return out


func _shut() -> void:
	grounded = true
	throat.clear()
	ticket.clear()
	drop.clear()
	_register(false)
	note("sealed")


func arcane(p: Vector3,r: float) -> void:
	for a: Vector3 in fold_mouths():
		if p.distance_to(a)<r+0.61 and sees(p,a):
			_shut()
			break


func extra() -> bool:
	return not drop.is_empty() or not fall.is_empty()


func leave() -> void:
	_register(false)
	if not fall.is_empty():
		Trip.end(self,fall)
	fall.clear()
	throat.clear()
	ticket.clear()
	drop.clear()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.071,Color("ffc577"),1.02)
	super(out)
	var t := 0.0 if quiet else age
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var side := pet.face.cross(UP)
		var foot := pet.global_position
		var jaw := foot+UP*0.41
		var top: Vector3 = throat.at if not throat.is_empty() else jaw+UP*0.43
		Ink.line(out,jaw,top,0.37,OCHRE)
		for i: int in [-1,1]:
			var a: Vector3 = foot+side*i*0.18
			Ink.line(out,a,a+UP*0.28+pet.face*(0.093*sin(t*12.0+i)),0.16,DASH)
			var lip: Vector3 = top+side*i*0.34
			Ink.line(out,lip,lip-pet.face*0.36+UP*0.16,0.16,OCHRE)
			out.append(VoxelShape.cube(lip+UP*0.39,0.129,PAPER,0.52))
			out.append(VoxelShape.cube(lip+UP*0.39+pet.face*0.055,0.061,DASH,0.4))
		if not throat.is_empty():
			Rim.lip(out,top,throat.dir,float(cfg.mouth_m),t,1.0)
	if not ticket.is_empty():
		Rim.lip(out,ticket.exit,ticket.way,0.44,t,0.94)
	for a: Dictionary in [drop,fall]:
		if not a.is_empty():
			Rim.lip(out,a.at+UP*0.081,UP,0.56,t,1.0)
			Rim.lip(out,a.at+UP*Tuning.f("space.drop_height_m"),-UP,0.55,t,0.94)
