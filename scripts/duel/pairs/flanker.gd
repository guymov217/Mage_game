extends "res://scripts/duel/pairs/lilac_hunt.gd"
## The phantom keeps the bitten part's frame. The real animal must
## reach the other side on its own legs in time for the return bite.
var clings := []
var turn := {}
var finished := {}
var decoy_origin := Vector3.INF


func raise() -> void:
	super()
	if not pets.is_empty():
		decoy_origin = start_at-across*0.66


func nova() -> void:
	super()
	if pets.is_empty():
		return
	for f: Fighter in others():
		if not can_bite(f) or flat_gap(f,start_at)>float(cfg.guard_m):
			continue
		var arm := brushes(f,source.torso.global_position,float(cfg.guard_m))
		if is_instance_valid(arm) and sees(source.torso.global_position,arm.global_position):
			_stamp(f,arm,arm.global_position,source.torso.global_position)


func _stamp(f: Fighter,p: VoxelPart,at: Vector3,from: Vector3) -> void:
	if shown or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	for q: Dictionary in clings.duplicate():
		if q.f==f:
			clings.erase(q)
	var face := at.direction_to(from)
	if face.is_zero_approx():
		face = -flat_aim()
	var anchor := p.to_local(at+face*0.115)
	var span := float(cfg.echo_s)*Tuning.f("combo.payload_share")
	clings.append({"f":f,"p":p,"local":anchor,"end":age+span})
	note("picture",p)


func strike_pet(pet: Pet,q: Dictionary,squeeze := false) -> bool:
	if finished.has(q.f.get_instance_id()) or pet.strikes>0 and turn.is_empty() and spec.form!="raise":
		return false
	if not turn.is_empty() and (q.f!=turn.f or not turn.ready):
		return false
	var a := pet.global_position+pet.hull.position
	if not super(pet,q,squeeze):
		return false
	var mail: Dictionary = receipts.back()
	mail["at"] = q.at
	mail["from"] = a
	mail["first"] = turn.is_empty()
	if mail.first:
		pet.prey = q.f.get_instance_id()
		pet.ready_at = age+0.34
	else:
		note("rear_contact",a)
		_end_turn(pet,"pounced")
	return true


func _end_turn(pet: Pet,reason: String) -> void:
	if not turn.is_empty() and is_instance_valid(turn.f):
		finished[turn.f.get_instance_id()] = true
	turn.clear()
	if not is_instance_valid(pet) or pet.dead or pet.pair!=self:
		return
	if spec.form=="raise":
		pet.prey = 0
		pet.ready_at = age+float(cfg.rest_s)
	else:
		pet.until = minf(pet.until,age+0.116)
		pet.ready_at = pet.until
	note(reason,pet.get_instance_id())


func can_bite(f: Fighter,single := 0) -> bool:
	return super(f,single) and not finished.has(f.get_instance_id())


func landed(q: Dictionary) -> void:
	var pet: Pet = q.pet
	if not is_instance_valid(pet) or pet.pair!=self or pet not in pets or retired:
		return
	if not q.first:
		note("second_wound",q.p)
		return
	if not can_bite(q.f,pet.prey) or not turn.is_empty():
		return
	_stamp(q.f,q.p,q.at,q.from)
	var f: Fighter = q.f
	var front: Vector3 = (q.from-f.torso.global_position).slide(UP).normalized()
	if front.is_zero_approx():
		front = -pet.face
	var deadline := age+Tuning.f("combo.flank.s")
	turn = {"f":f,"front":front,"side":-1.0 if cast_id%2 else 1.0,"began":age,"end":deadline,
			"progress":0.0,"ready":false,"path":pet.path}
	pet.ready_at = age+float(cfg.rest_s)
	note("first_wound",q.p)
	note("front",front)


func _shelter(pet: Pet,f: Fighter,back: Vector3) -> bool:
	var mid := Vector3(f.torso.global_position.x,pet.global_position.y,f.torso.global_position.z)
	var end := pet.floor_at(mid+back*float(cfg.arc_m),0.66)
	if not end.is_finite() or absf(end.y-mid.y)>0.21:
		return true
	var hull := pet.hull.position
	if not pet.clear_line(mid+hull,end+hull):
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = pet.hull.shape
	query.transform = Transform3D(Basis.IDENTITY,end+hull)
	query.collision_mask = MASK
	query.exclude = pet.ignored()
	return not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()


func _flank(pet: Pet,dt: float) -> void:
	var f: Fighter = turn.f
	if age>=float(turn.end) or not can_bite(f,pet.prey) or pet.pair!=self:
		_end_turn(pet,"escaped")
		return
	var floor_pt := pet.floor_at(pet.global_position,3.25)
	if not floor_pt.is_finite():
		_end_turn(pet,"gap")
		return
	if floor_pt.y<pet.global_position.y-0.058:
		var step := (floor_pt-pet.global_position).limit_length(dt*float(cfg.step_mps))
		if pet.move_and_collide(step)!=null:
			_end_turn(pet,"cut_off")
		return
	var front: Vector3 = turn.front
	if _shelter(pet,f,-front):
		_end_turn(pet,"back_wall")
		return
	var mid := Vector3(f.torso.global_position.x,pet.global_position.y,f.torso.global_position.z)
	var radial := (pet.global_position-mid).slide(UP)
	if radial.length()>float(cfg.escape_m):
		_end_turn(pet,"escaped")
		return
	var span := float(cfg.arc_m)
	var angle := float(turn.progress)
	if angle<PI-0.005:
		var there := mid+front.rotated(UP,float(turn.side)*angle)*span
		if angle==0.0 and radial.length()<0.34:
			pet.walk(there,dt,float(cfg.step_mps))
			return
		if angle==0.0 or pet.global_position.distance_to(there)<0.16:
			angle = minf(PI,angle+PI/6.0)
			turn.progress = angle
		var want := mid+front.rotated(UP,float(turn.side)*angle)*span
		if not pet.clear_line(pet.global_position+pet.hull.position,want+pet.hull.position):
			_end_turn(pet,"cut_off")
			return
		pet.walk(want,dt,float(cfg.step_mps))
		return
	if radial.normalized().dot(front)>-0.79 or pet.path-float(turn.path)<span*1.8:
		_end_turn(pet,"escaped")
		return
	var to := mid-front*span
	if pet.global_position.distance_to(to)>0.17:
		pet.walk(to,dt,float(cfg.step_mps))
		return
	var other := pet.choose(float(cfg.bite_m),false)
	if other.is_empty() or other.f!=f:
		_end_turn(pet,"evaded")
		return
	turn.ready = true
	pet.face = front
	note("behind",radial.normalized())
	if not strike_pet(pet,other):
		_end_turn(pet,"blocked_return")


func advance(pet: Pet,dt: float) -> void:
	if not turn.is_empty():
		_flank(pet,dt)
	elif pet.strikes==0 or spec.form=="raise":
		super(pet,dt)
	else:
		_end_turn(pet,"no_wound")


func _return_to_sender(pet: Pet,dt: float) -> void:
	if not turn.is_empty():
		if age>=pet.ready_at:
			_flank(pet,dt)
	else:
		super(pet,dt)


func maintain(dt: float) -> void:
	super(dt)
	if pets.is_empty():
		leave()
		return
	for q: Dictionary in clings.duplicate():
		if age>=float(q.end) or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.missing or q.p.severed or Exposed.marked(q.f):
			clings.erase(q)
	if not turn.is_empty() and (age>=float(turn.end) or not is_instance_valid(turn.f)):
		_end_turn(pets[0],"escaped")


func unmask() -> void:
	super()
	clings.clear()
	decoy_origin = Vector3.INF


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	super(a,b,width,skin)
	if retired or shown:
		return
	for q: Dictionary in clings:
		if q.f==skin or (is_instance_valid(q.p) and shine_near(q.p.to_global(q.local),a,b,width)):
			unmask()
			return
	if decoy_origin.is_finite() and shine_near(decoy_origin+UP*0.31,a,b,width):
		unmask()
	elif not trap.is_empty() and shine_near(trap.at+UP*0.31,a,b,width):
		unmask()


func leave() -> void:
	clings.clear()
	turn.clear()
	decoy_origin = Vector3.INF


func paint(out: Array) -> void:
	super(out)
	if pets.is_empty():
		return
	if spec.form=="wall":
		# Hook both ends inward to show the hunter's return around the rival.
		for side: float in [-1.0,1.0]:
			var post := center+across*float(cfg.half_m)*side
			var bend := post+across*side*0.19+UP*0.64
			var tip := post-across*side*0.17+UP*0.78
			Ink.line(out,post+UP*0.12,bend,0.088,VIOLET)
			Ink.line(out,bend,tip,0.078,LILAC)
			Ink.line(out,tip,tip-across*side*0.12-UP*0.19,0.071,RIM,0.88)
	if not trap.is_empty() and not shown:
		fox(out,trap.at+UP*0.26,flat_aim(),0.98,0.0,0.0)
	if decoy_origin.is_finite():
		fox(out,decoy_origin+UP*0.26,flat_aim(),1.0,0.0,0.0)
	for q: Dictionary in clings:
		if is_instance_valid(q.p) and not q.p.missing and not q.p.severed:
			var at: Vector3 = q.p.to_global(q.local)
			var aim: Vector3 = (q.p.global_position-at).slide(UP).normalized()
			fox(out,at,aim if not aim.is_zero_approx() else flat_aim(),0.54,0.0,0.63)
	for pet: Pet in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var step := 0.0 if quiet else pet.path*6.18
		var snap := clampf(1.0-(age-pet.snap)*6.4,0.0,1.0)
		var dim := not shown and (not turn.is_empty() or spec.form=="raise" or not trap.is_empty())
		fox(out,pet.global_position+pet.hull.position,pet.face,pet.amount,step,snap,dim)
