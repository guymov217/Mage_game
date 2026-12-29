extends "res://scripts/duel/pairs/amber_pack.gd"
## The ribbon is a trail of actual swept positions, not a ray to the
## target. A full-sized head can cash one paid blunt strike for a coil.
var closed := {}


func initial(_pet: Pet) -> float:
	return Tuning.f("size.max_scale" if reverse else "size.min_scale")


func burst() -> void:
	introduce(start_at+across*0.91,flat_aim(),2.74)


func nova() -> void:
	introduce(start_at+across*float(cfg.ring_m),flat_aim(),3.28)


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite():
		center = a
		var pet := introduce(a-across*0.67,flat_aim(),float(cfg.pet_s))
		if pet!=null:
			pet.ready_at = float(cfg.arm_s)


func diminish(pet: Pet) -> void:
	if pet.cut_back:
		return
	pet.cut_back = true
	pet.fit(Tuning.f("size.min_scale"))
	if is_instance_valid(pet.held_by) and not pet.held_by.done:
		pet.held_by.release("shrunk")
	_ribbon(pet)
	note("shrinking",pet.get_instance_id())


func _scale_head(pet: Pet) -> void:
	if pet.cut_back:
		return
	var u := clampf(pet.path/Tuning.f("size.grow_range_m"),0.0,1.0)
	var next := lerpf(Tuning.f("size.min_scale"),Tuning.f("size.max_scale"),1.0-u if reverse else u)
	if pet.fit(next):
		note("scale",pet.amount)


func _ribbon(pet: Pet) -> void:
	if pet.waiting:
		return
	if pet.track.is_empty() or pet.track[0].distance_to(pet.global_position)>0.092:
		pet.track.insert(0,pet.global_position)
	if pet.track.size()>76:
		pet.track.resize(76)
	if not is_instance_valid(pet.ribbon):
		pet.ribbon = StaticBody3D.new()
		pet.ribbon.collision_layer = VoxelPart.LAYER_WORLD
		pet.ribbon.collision_mask = 0
		pet.add_child(pet.ribbon)
		pet.ribbon.top_level = true
		pet.ribbon.global_transform = Transform3D.IDENTITY
		pet.add_collision_exception_with(pet.ribbon)
	var length := float(cfg.span_m)*pet.amount
	var distance := 0.0
	var previous := pet.global_position
	var step := 0.168+pet.amount*0.056
	pet.trailing.clear()
	for pos: Vector3 in pet.track:
		var span := previous.distance_to(pos)
		if span<step:
			continue
		distance += span
		if distance>length or pet.trailing.size()>=18:
			break
		var point := pos+UP*(0.089+0.091*pet.amount)
		if not pet.clear_line(previous+UP*0.14,point):
			break
		var index := pet.trailing.size()
		if pet.ribbon.get_child_count()<=index:
			var box := CollisionShape3D.new()
			box.shape = SphereShape3D.new()
			pet.ribbon.add_child(box)
		var shape := pet.ribbon.get_child(index) as CollisionShape3D
		(shape.shape as SphereShape3D).radius = minf(0.177,0.073+pet.amount*0.053)*(1.0-0.36*distance/length)
		shape.position = point
		shape.disabled = false
		pet.trailing.append(point)
		previous = pos
	for i in range(pet.trailing.size(),pet.ribbon.get_child_count()):
		(pet.ribbon.get_child(i) as CollisionShape3D).disabled = true


func landed(q: Dictionary) -> void:
	var pet: Pet = q.pet
	var f: Fighter = q.f
	if not q.squeeze or pet.cut_back or not mobile(f) or not pet.clear_line(pet.global_position+pet.hull.position,q.p.global_position):
		return
	var key := f.get_instance_id()
	if closed.has(key) or Tuning.i("combo.summon_control_hits")<1:
		return
	var span := float(cfg.wind_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.08:
		return
	var leash := hold(f,q.p.global_position,span,{"colors":[GOLD,PAPER,TEAL],"slow":0.22,"width_m":0.091,"turns":2.4})
	if is_instance_valid(leash):
		closed[key] = true
		pet.held_by = leash
		pet.latched = f
		pet.until = maxf(pet.until,age+span)
		note("coil",key)
		cue("vine_snap",q.p.global_position)


func _patrol(pet: Pet,dt: float) -> Vector3:
	if spec.form=="wall":
		pet.orbit += dt*4.58
		return center+across*cos(PI+pet.orbit)*float(cfg.half_m)+flat_aim()*sin(pet.orbit)*0.34
	if spec.form=="raise":
		pet.orbit += dt*4.74
		return center-across*cos(pet.orbit)*0.67+flat_aim()*sin(pet.orbit)*0.67
	pet.orbit += dt*(6.87 if spec.form=="burst" else 5.12)
	return start_at+(across*cos(pet.orbit)+flat_aim()*sin(pet.orbit))*(0.91 if spec.form=="burst" else float(cfg.ring_m))


func maintain(_dt: float) -> void:
	for pet: Pet in pets:
		if not is_instance_valid(pet.held_by) or pet.held_by.done:
			continue
		var f := pet.latched
		if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.global_position.distance_to(pet.global_position)>2.61 or not pet.clear_line(pet.global_position+pet.hull.position,f.torso.global_position):
			pet.held_by.release("escaped")


func advance(pet: Pet,dt: float) -> void:
	if is_instance_valid(pet.held_by) and not pet.held_by.done:
		return
	_scale_head(pet)
	var reach := float(cfg.bite_m)*sqrt(pet.amount)
	var q := pet.choose(reach,false)
	if not q.is_empty() and not closed.has(q.f.get_instance_id()):
		var full := pet.amount>=Tuning.f("size.max_scale")-0.014
		if strike_pet(pet,q,full):
			note("length",float(cfg.span_m)*pet.amount)
			note("squeeze" if full else "cut")
		return
	var goal := Vector3.INF
	var pace := float(cfg.step_mps)
	if spec.form in ["wall","raise","nova","burst"]:
		var near := pet.choose(float(cfg.guard_m),false)
		if not near.is_empty() and (near.at as Vector3).distance_to(center)<(2.97 if spec.form in ["burst","nova"] else float(cfg.guard_m)):
			goal = near.at
		else:
			goal = _patrol(pet,dt)
	elif target_point.is_finite():
		goal = target_point
	else:
		var next := pet.choose(float(cfg.seek_m),true)
		if not next.is_empty():
			goal = next.at
		elif spec.form=="bolt":
			goal = pet.global_position+pet.face*0.83
	if goal.is_finite():
		pet.walk(goal,dt,pace)
	_ribbon(pet)


func _hood(out: Array,a: Vector3,d: Vector3,k: float,t: float,open: float) -> void:
	var right := d.cross(UP)
	for sign_: float in [-1.0,1.0]:
		for i in 4:
			var corner := a+(right*sign_*(0.181-0.019*i)+d*(i*0.075-0.13)+UP*0.043)*k
			out.append(VoxelShape.cube(corner,0.182*k,OCHRE if i%2 else GOLD,0.34))
			if i==2:
				out.append(VoxelShape.cube(corner+(UP*0.097+d*0.051)*k,0.085*k,TEAL,1.21))
				out.append(VoxelShape.cube(corner+(UP*0.104+d*0.092)*k,0.044*k,DASH,0.0))
		var ear := a+right*sign_*0.16*k
		Ink.line(out,ear,ear+(right*sign_*0.16-d*0.25+UP*0.24)*k,0.091*k,PAPER)
		var fang := a+(right*0.095*sign_+d*0.181)*k
		Ink.line(out,fang,fang-UP*(0.094+open*0.089)*k,0.055*k,PAPER,0.52)
		var tip := a+(d*(0.39+sin(t*14.0)*0.073)-UP*0.06)*k
		Ink.line(out,a+d*0.18*k,tip,0.043*k,OCHRE)
		Ink.line(out,tip,tip+(d*0.087+right*sign_*0.061)*k,0.032*k,OCHRE)
	out.append(VoxelShape.cube(a+d*0.089*k,0.259*k,GOLD,0.37))
	out.append(VoxelShape.cube(a+(d*0.112-UP*(0.084+open*0.119))*k,0.164*k,DASH,0.16))


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for pet: Pet in pets:
		var d := pet.face
		var k := pet.amount
		var a := pet.global_position+pet.hull.position
		_hood(out,a,d,k,t,clampf(1.0-(age-pet.snap)/0.24,0.0,1.0))
		var prev := a
		var index := 0
		for point: Vector3 in pet.trailing:
			var side := d.cross(UP)
			var r := (0.14+0.081*k)*(1.0-0.54*index/maxf(1,pet.trailing.size()))
			var b := point+side*sin(t*12.3-index*0.72)*r*0.23
			Ink.line(out,prev,b,r,PAPER if index%3 else OCHRE,0.22)
			var ridge := b+UP*r*0.51
			Ink.line(out,ridge+side*0.41*r,ridge+d*0.59*r,0.21*r,GOLD,1.23)
			Ink.line(out,ridge-side*0.41*r,ridge+d*0.59*r,0.21*r,GOLD,1.23)
			prev = b
			index += 1
		if is_instance_valid(pet.held_by) and not pet.held_by.done and is_instance_valid(pet.latched):
			var hip := pet.latched.torso.global_position
			for i in 36:
				var turn := i*0.427+t*1.6
				var r := float(cfg.coil_m)*(0.78+0.07*sin(t*10.0))
				var segment := hip+Vector3.RIGHT.rotated(UP,turn)*r+UP*(-0.76+0.031*i)
				out.append(VoxelShape.cube(segment,0.199,PAPER if i%4 else GOLD,0.54))
		elif pet.waiting or spec.form=="raise":
			var loops := 11 if pet.waiting else 28
			for i: int in loops:
				var bend := i*0.52
				var point := a+(Vector3.RIGHT.rotated(UP,bend)*0.24+UP*(i*0.039-0.18))*(0.74 if pet.waiting else 1.32)
				out.append(VoxelShape.cube(point,0.159,PAPER if i%3 else GOLD,0.46))
