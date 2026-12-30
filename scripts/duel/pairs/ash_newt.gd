extends "res://scripts/duel/pairs/ember_litter.gd"
## The same lizard travels the full line. Winding around cover costs
## real life. Beam pressure changes direction, never health or slots.
var scraps := []
var wood := {}
var next_check := 0.0


func release_look() -> Dictionary:
	return {"chunks":[CHAR,PAPER,FLARE],"sparks":[HOT,FLARE],"light":HOT,"n":14}


func burst() -> void:
	introduce(start_at+flat_aim()*0.69,flat_aim(),float(cfg.rush_s))


func raise() -> void:
	introduce(start_at+flat_aim()*0.82,flat_aim(),INF)


func nova() -> void:
	for i in 2:
		if not Slots.enough(self):
			break
		var d := flat_aim()*(1.0 if i==0 else -1.0)
		var pet := introduce(start_at+d*0.87,d,float(cfg.rush_s),true) as Cinder
		if pet!=null:
			pet.orbit = 1.0 if i==0 else -1.0


func _burn_distance(pet: Cinder) -> void:
	var moved := pet.path-pet.ash_mark
	if moved<=0.0 or pet.dead:
		return
	pet.ash_mark = pet.path
	pet.hp = maxf(0.0,pet.hp-moved*Tuning.f("combo.salamander.burn_per_m"))
	if pet.hp<=0.0:
		pet.retire("ash")
		return
	var scale_ := pet.start_k*lerpf(0.51,1.0,clampf(pet.hp/pet.max_hp,0.0,1.0))
	if scale_<pet.amount-0.025:
		pet.fit(scale_)
		note("smaller",pet.amount)
	if pet.track.is_empty() or pet.global_position.distance_to(pet.track[-1])>float(cfg.scrap_m):
		pet.track.append(pet.global_position)
		if pet.track.size()>8:
			pet.track.remove_at(0)
		if scraps.size()<int(cfg.paper_n):
			var at := pet.floor_at(pet.global_position)
			if at.is_finite():
				scraps.append({"at":at,"way":pet.face,"end":age+Tuning.f("spell.duration_s.wall")*Tuning.f("combo.payload_share")})
				note("trail",at)


func _goal(pet: Cinder,q: Dictionary,dt: float) -> Vector3:
	if spec.form=="wall":
		pet.orbit += dt*4.1
		var a := center-across*float(cfg.half_m)
		var b := center+across*float(cfg.half_m)
		if not q.is_empty():
			var cross_at := Geometry3D.get_closest_point_to_segment(q.at,a,b)
			if cross_at.distance_to(q.at)<float(cfg.wall_m):
				return q.at
		return center-across*float(cfg.half_m)*cos(pet.orbit)
	if spec.form=="nova":
		var d := flat_aim()*pet.orbit
		if not pet.turning and pet.path>float(cfg.ring_m):
			pet.turning = true
			note("second_spoke",pet)
		if pet.turning:
			d = d.rotated(UP,PI*0.5)
		if not q.is_empty() and q.gap<=float(cfg.ring_m) and (q.at-start_at).slide(UP).normalized().dot(d)>0.54:
			return q.at
		return start_at+d*float(cfg.ring_m)
	if spec.form=="burst":
		if not q.is_empty() and (q.at-start_at).slide(UP).normalized().dot(flat_aim())>0.45:
			return q.at
		return start_at+flat_aim()*float(cfg.ring_m)+across*sin(minf(pet.path,PI))*1.25
	if spec.form=="beam" and target_point.is_finite():
		return target_point
	if not q.is_empty() and (spec.form!="raise" or (q.at-source.torso.global_position).slide(UP).length()<=float(cfg.guard_m)):
		return q.at
	if spec.form=="raise":
		pet.orbit += dt*3.71
		return source.torso.global_position+across.rotated(UP,pet.orbit)*1.39
	return pet.global_position+pet.face*1.27


func advance(body: Pet,dt: float) -> void:
	var pet := body as Cinder
	if _flight(pet,dt):
		if not pet.dead and pet.fleeing:
			_burn_distance(pet)
		return
	var q := pet.choose(float(cfg.seek_m),false)
	var goal := _goal(pet,q,dt)
	if not q.is_empty() and q.gap<=float(cfg.bite_m)*sqrt(pet.amount) and (spec.form!="beam" or not target_point.is_finite() or (target_point-q.at).slide(UP).length()<1.17):
		strike_pet(pet,q)
		return
	pet.walk(goal,dt,float(cfg.step_mps))
	_burn_distance(pet)


func _kindle(a: Vector3) -> void:
	if wood.size()>=int(cfg.wood_n) or not is_instance_valid(court.matter):
		return
	for b: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(b) or b.broken or b.kind not in ["wood","paper","straw"] or b.is_queued_for_deletion() or not court.is_ancestor_of(b) or wood.has(b.get_instance_id()):
			continue
		var box := Growth.box_of(b)
		var p := a.clamp(box.position,box.end)
		if a.distance_to(p)>0.36:
			continue
		var ray := PhysicsRayQueryParameters3D.create(a+UP*0.11,p,MASK,[b.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		wood[b.get_instance_id()] = true
		court.matter.contact_prop(b,p,"fire",null,Tuning.f("combo.payload_share"))
		note("fuel",p)
		break


func maintain(dt: float) -> void:
	super(dt)
	if age<next_check:
		return
	next_check = age+float(cfg.scan_s)
	var bodies := others()
	for q: Dictionary in scraps.duplicate():
		var a: Vector3 = q.at
		var floor_at := ground(a,0.31)
		if age>=q.end or not floor_at.is_finite() or absf(floor_at.y-a.y)>0.09:
			scraps.erase(q)
			continue
		if not q.has("sampled"):
			q["sampled"] = true
			_kindle(a)
		for f: Fighter in bodies:
			if not can_bite(f) or f.in_air() or singed.has(f.get_instance_id()) or flat_gap(f,a)>float(cfg.strip_m):
				continue
			var p := leg(f)
			if is_instance_valid(p) and absf(a.y-p.global_position.y)<0.81 and sees(a+UP*0.09,p.global_position) and not warded(f,q.way,p.global_position,"fire"):
				_light(f,p,p.global_position,0.41)


func water(a: Vector3,r: float) -> void:
	super(a,r)
	for q: Dictionary in scraps.duplicate():
		if a.distance_to(q.at)<=r+0.19 and sees(a,q.at+UP*0.09):
			scraps.erase(q)
			note("damped",q.at)


func extra() -> bool:
	return super() or not scraps.is_empty()


func leave() -> void:
	super()
	scraps.clear()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in scraps:
		var a: Vector3 = q.at+UP*0.054
		var d: Vector3 = q.way
		# Show a burnt paper curl only at an existing spent trail site.
		var crease := a-d*0.131
		var curl := crease+UP*(0.098+0.02*sin(12.0*t+a.z))-d*0.051
		Ink.line(out,crease,curl,0.061,PAPER,0.25)
		Ink.line(out,curl,curl+d*0.063+UP*0.044,0.052,CHAR,0.28)
		Ink.line(out,a-d*0.16,a+d*0.16,0.094,CHAR,0.2)
		Ink.line(out,a,a+UP*(0.13+0.045*sin(17.1*t+a.x))+d.cross(UP)*0.056,0.077,FLARE,1.12)
		out.append(VoxelShape.cube(a+d*0.12,0.065,HOT,1.07))
	for pet: Cinder in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var k := pet.amount
		var d := pet.face
		var side := d.cross(UP)
		var a := pet.global_position+pet.hull.position
		var top := a+UP*0.086*k
		Ink.line(out,a-d*0.18*k,a+d*0.18*k,0.18*k,PAPER,0.13)
		for sign_: float in [-1.0,1.0]:
			var jaw := top+d*0.22*k+side*sign_*0.081*k
			Ink.line(out,a+side*sign_*0.116*k,jaw,0.089*k,FLARE,1.05)
			out.append(VoxelShape.cube(jaw,0.074*k,HOT,1.33))
			out.append(VoxelShape.cube(jaw+d*0.037*k,0.042*k,CHAR,0.0))
			for j: float in [-1.0,1.0]:
				var joint := a+(side*sign_*0.26+d*j*0.122)*k
				var toe := joint+(d*(0.13*sin(16.0*t+sign_*j*1.57))-UP*0.14)*k
				Ink.line(out,a,joint,0.061*k,PAPER)
				Ink.line(out,joint,toe,0.053*k,FLARE)
		var prev := a-d*0.14*k
		for i in 5:
			var next := a-d*(0.21+0.08*i)*k+side*(0.056+0.031*i)*sin(t*11.7-i*0.59)*k+UP*0.023*i*k
			Ink.line(out,prev,next,(0.1-i*0.014)*k,FLARE if i%2 else CHAR)
			prev = next
		out.append(VoxelShape.cube(prev,0.077*k,HOT,1.7))
