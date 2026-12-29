extends "res://scripts/duel/pairs/marrow_cast.gd"
## A weightless point can unweight boots briefly. Only a living,
## breakable frame can carry a collar through a full ascent.
const Lift := preload("res://scripts/duel/pairs/sky_lift.gd")
var feathers := []


func rider(f: Fighter,_p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	note("buoyed",f.get_instance_id())
	var body := rouse(face,f)
	if body!=null:
		return
	var span := control(f,0.27 if spec.form=="nova" else 0.19)
	if span>0.0:
		feathers.append({"f":f,"end":age+span,"start":f.torso.global_position})


func extra() -> bool:
	return not feathers.is_empty() or super()


func _roof(f: Fighter,body: Guard=null) -> float:
	var top := f.head if is_instance_valid(f.head) and not f.head.missing and not f.head.severed else f.torso
	var a := top.global_position
	var query := PhysicsRayQueryParameters3D.create(a,a+UP*(top.half_ext.y+0.87),MASK)
	if body!=null:
		query.exclude = [body.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return INF if hit.is_empty() else maxf(0.0,a.distance_to(hit.position)-top.half_ext.y-0.06)


func _after_guard(dt: float) -> void:
	for rec: Dictionary in feathers.duplicate():
		if age>=float(rec.end) or not _live_foe(rec.f) or not mobile(rec.f) or _roof(rec.f)<0.09:
			feathers.erase(rec)
			continue
		var f: Fighter = rec.f
		if f.torso.global_position.distance_to(rec.start)>1.1:
			feathers.erase(rec)
			continue
		Lift._drive(f,1.35*clampf(float(home.room.yields(f)),0.0,1.0),dt,true)


func _beat_guard(body: Guard,dt: float) -> void:
	if body.air:
		_ascend(body,dt)
		return
	var f := choose(body)
	if f==null:
		return
	var pt := collar(body,f)
	if not pt.is_finite() or not body.pursue(pt,dt,float(cfg.step_mps),float(cfg.claw_m)):
		return
	if not mobile(f) or not rake(body,f,pt):
		body.retire()
		return
	var span := Tuning.f("levitation.hang_s")*Tuning.f("combo.payload_share")
	if spec.form=="nova":
		span *= 0.61
	var paid := control(f,span)
	if paid<=0.0 or _roof(f,body)<0.14:
		body.retire()
		return
	body.air = true
	body.curl = 1.0
	body.release_at = age+paid
	body.anchor = body.global_position
	body.lead = {"base":f.torso.global_position,"at":body.grip_part.to_local(pt)}
	note("hoisted",f.get_instance_id())
	cue("bone_click",pt)


func _ascend(body: Guard,dt: float) -> void:
	var f := body.quarry
	var p := body.grip_part
	if age>=body.release_at or not _live_foe(f) or not mobile(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		body.retire()
		return
	var point := p.to_global(body.lead.at)
	if not body.clear_to(point) or body.gap(point)>1.44:
		body.retire()
		return
	var h := minf(Tuning.f("combo.hoist.height_m"),Tuning.f("levitation.max_drift_m"))
	var rate := float(cfg.climb_mps)*clampf(float(home.room.yields(f)),0.0,1.0)
	var target := body.anchor.y+h
	var remaining := target-body.global_position.y
	var headroom := _roof(f,body)
	if headroom<0.06:
		note("roof",point)
		body.retire()
		return
	var rise := clampf(minf(remaining,headroom)*5.9,0.0,rate)*dt
	var drift := (f.torso.global_position-(body.lead.base as Vector3)).slide(UP)
	var follow := (body.anchor+drift-body.global_position).slide(UP).limit_length(dt*2.38)
	var hit := body.move_and_collide(UP*rise+follow)
	if hit!=null and hit.get_normal().y < -0.43:
		body.retire()
		return
	var height := body.global_position.y-body.anchor.y
	var error := float(body.lead.base.y)+height-f.torso.global_position.y
	Lift._drive(f,clampf(error*13.0,-0.42,rate),dt,true)
	carry(f,Vector3.ZERO,8.6,dt)
	if height>0.41 and not told.has("aloft"):
		note("aloft",height)


func cut_loose(body: Guard) -> void:
	super(body)
	if body.air and not retired:
		note("dropped",body.global_position.y-body.anchor.y)


func harm_guard(body: Guard,amount: float,school: String) -> void:
	if school=="gravity":
		body.retire()
		note("grounded")
		return
	super(body,amount,school)


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school not in ["gravity","life"]:
		return
	for rec: Dictionary in feathers.duplicate():
		if not is_instance_valid(rec.f) or brushes(rec.f,at,r)!=null:
			feathers.erase(rec)
	if school=="gravity":
		for body: Guard in guards.duplicate():
			if body.gap(at)<=r or (body.air and _live_foe(body.quarry) and brushes(body.quarry,at,r)!=null):
				body.retire()
				note("grounded")
		disperse(at,r)


func _leave() -> void:
	feathers.clear()


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	var k := body.growth
	var center := body.global_position+UP*k*0.83
	for j in 3:
		for i in 18:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/18.0)
			var p := center+d*k*(0.49-0.056*j)+UP*k*(0.37*j-0.66)
			out.append(VoxelShape.cube(p,k*0.052,LILAC,0.51))
	if body.air and is_instance_valid(body.grip_part):
		var pt := body.grip_part.to_global(body.lead.at)
		for hand: Vector3 in hands:
			Anatomy.bone(out,hand,pt,0.054,LILAC)
		Fingers.hand(out,pt-UP*0.08,UP,body.face,0.46,1.0)


func _extras(out: Array) -> void:
	for rec: Dictionary in feathers:
		if not is_instance_valid(rec.f) or not is_instance_valid(rec.f.torso):
			continue
		var a: Vector3 = rec.f.torso.global_position
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP,i*TAU/12.0)
			out.append(VoxelShape.cube(a+d*0.41-UP*0.23,0.063,LILAC,0.38))


func _wall_art(out: Array,at: Vector3,across: Vector3,_t: float,primed: bool) -> void:
	var base := at+UP*(0.14 if primed else 1.01)
	Anatomy.bone(out,at,base,0.089)
	for s: float in [-1.0,1.0]:
		var arm := base+across*s*0.34+UP*0.22
		Anatomy.bone(out,base,arm,0.081,LILAC)
		Fingers.hand(out,arm,UP,flat_aim(),0.67,0.11,s)
