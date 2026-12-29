extends "res://scripts/duel/pairs/amber_pack.gd"
## Two independently hittable summons. Only the moving furniture can
## hurt anyone. A frightened shepherd leaves a headless ram behind.
const Seat := preload("res://scripts/duel/pairs/woken_club.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const SADDLE := Color("793d4b")
const HONEY := Color("ffc759")
var prop := {}
var chair: Seat
var nipped := false
var turn_at := 0.0
var detour := 0.0
var wavering := false
var jag := 1.0


func start() -> void:
	if not Slots.enough(self):
		note("full")
		return
	prop = Stock.nearest(court,source.torso.global_position,false)
	if prop.is_empty() or prop.body.has_meta(&"ord_woken_prop"):
		note("no_prop")
		prop.clear()
		return
	super()


func release_look() -> Dictionary:
	return {"chunks":[PAPER,OCHRE,SADDLE],"sparks":[HONEY,TEAL],"light":HONEY,"n":10}


func introduce(a: Vector3,d: Vector3,life: float,small := false) -> Pet:
	if sent or prop.is_empty() or not is_instance_valid(prop.get("body")):
		return null
	var pet := super(a,d,life,small)
	if pet==null:
		return null
	if not Slots.enough(self):
		pet.retire("full")
		return null
	var item := Seat.new()
	var ignore: Array[RID] = [prop.body.get_rid()]
	var start := pet.global_position+UP*0.334
	var pos := Vector3.INF
	for way: Vector3 in [d,d.cross(UP),-d.cross(UP),-d]:
		var guess := start+way*float(cfg.trail_m)
		var point := item.fit(self,guess,ignore)
		if not point.is_finite() or point.distance_to(start)>float(cfg.lag_m):
			continue
		var path := PhysicsRayQueryParameters3D.create(start,point,MASK,[pet.get_rid(),prop.body.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(path).is_empty():
			pos = point
			break
	if not pos.is_finite() or not Stock.take(prop):
		item.free()
		pet.retire("occupied")
		return null
	chair = item
	chair.wake(self,prop,pos)
	chair.hp *= Tuning.f("combo.payload_share")
	chair.carry_by(pet)
	chair.axis = d
	chair.side = d.cross(UP)
	chair.finish_at = pet.until
	jag = 1.0 if cast_id%2==0 else -1.0
	note("mass",chair.kg)
	return pet


func burst() -> void:
	introduce(start_at+flat_aim()*0.67,flat_aim(),Tuning.f("combo.beasts.bite_time"),true)


func nova() -> void:
	introduce(start_at+across*0.73,flat_aim(),float(cfg.pet_s))


func _set_watch(life: float) -> Pet:
	var at := spot_ahead()
	if not at.is_finite():
		return null
	center = at
	return introduce(at-flat_aim()*1.18,flat_aim(),life)


func wall() -> void:
	var pet := _set_watch(float(cfg.pet_s))
	if pet!=null:
		pet.ready_at = age+float(cfg.arm_s)


func raise() -> void:
	_set_watch(INF)


func rune() -> void:
	var pet := _set_watch(spec.duration_s+float(cfg.pet_s))
	if pet!=null:
		set_trap(center,float(cfg.rune_m))


func _active() -> bool:
	return is_instance_valid(chair) and not chair.dead and not chair.is_queued_for_deletion()


func extra() -> bool:
	return _active()


func leave() -> void:
	if _active():
		chair.retire()


func _stray() -> void:
	if wavering or not _active():
		return
	if not nipped or spec.form=="imbue" or age>=chair.finish_at:
		chair.retire()
		return
	wavering = true
	chair.drop()
	chair.launched = true
	chair.foe = null
	chair.finish_at = minf(chair.finish_at,age+Tuning.f("combo.herder.wander_s"))
	chair.axis = chair.axis.rotated(UP,jag*float(cfg.swerve))
	detour = 0.0
	turn_at = 0.0
	note("wander",chair.origin_id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if not _active():
		return
	if school=="necromancy" and at.distance_to(chair.global_position)<=r+0.28:
		note("seized",chair.origin_id)
		chair.retire()
	elif pets.is_empty():
		_stray()


func _select(pet: Pet) -> Fighter:
	var winner: Fighter
	var best := INF
	for f: Fighter in others():
		if not can_bite(f,pet.prey) or struck.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var to := f.torso.global_position
		var delta := (to-center).slide(UP)
		var gap := (to-chair.global_position).slide(UP).length()
		if gap>float(cfg.seek_m):
			continue
		if not nipped:
			match spec.form:
				"wall":
					if absf(delta.dot(across))>float(cfg.half_m) or absf(delta.dot(flat_aim()))>float(cfg.wall_m):
						continue
				"burst":
					if delta.length()>float(cfg.fan_m) or delta.normalized().dot(flat_aim())<0.27:
						continue
				"nova","raise":
					if delta.length()>float(cfg.guard_m):
						continue
		var score := gap
		if spec.form=="beam" and not jet.is_empty():
			score += 3.0*to.distance_to(Geometry3D.get_closest_point_to_segment(to,jet.from,jet.to))
		if score<best:
			best = score
			winner = f
	return winner


func _bump(single: int) -> bool:
	for f: Fighter in others():
		if not can_bite(f,single) or struck.has(f.get_instance_id()):
			continue
		if not chair._punch(f,false):
			continue
		if struck.has(f.get_instance_id()):
			note("rammed",f.get_instance_id())
			if spec.form=="imbue":
				note("returned",f.get_instance_id())
		if spec.form=="raise" and not wavering and not blocked.has(f.get_instance_id()):
			nipped = false
			center = chair.global_position
			if not pets.is_empty():
				pets[0].ready_at = age+float(cfg.rest_s)
		else:
			chair.retire()
		return true
	return false


func _step_seat(d: Vector3,speed: float,dt: float) -> bool:
	var pos := chair.global_position
	var next := pos+d*speed*dt
	var avoid: Array[RID] = [chair.get_rid()]
	if is_instance_valid(chair.keeper):
		avoid.append(chair.keeper.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(next+UP*0.103,next-UP*1.98,MASK,avoid)
	var ground_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if ground_hit.is_empty() or ground_hit.normal.y<0.65 or float(ground_hit.position.y)>pos.y-0.1:
		return false
	next.y = move_toward(pos.y,float(ground_hit.position.y)+0.314+absf(sin(chair.stride))*0.092,dt*5.6)
	if chair.test_move(chair.global_transform,next-pos):
		return false
	chair.axis = d
	chair.side = d.cross(UP)
	return chair._advance(next,speed,dt)


func _push(course: Vector3,speed: float,dt: float) -> void:
	if course.is_zero_approx():
		course = chair.axis
	if age<turn_at and _step_seat(course.rotated(UP,detour),speed,dt):
		return
	for angle: float in [0.0,jag*0.63,jag*1.27,jag*1.58,-jag*1.27,-jag*1.58]:
		if not _step_seat(course.rotated(UP,angle),speed,dt):
			continue
		if absf(angle)>0.5:
			detour = angle
			turn_at = age+float(cfg.veer_s)
			note("steered",angle)
		return


func _follow(pet: Pet,dt: float) -> bool:
	var desired := chair.global_position-chair.axis*float(cfg.trail_m)
	pet.walk(desired,dt,float(cfg.step_mps))
	var jaw := pet.global_position+pet.hull.position
	var gap := chair.global_position-jaw
	var clear := chair._clear(jaw)
	pet.face = gap.slide(UP).normalized()
	if pet.face.is_zero_approx():
		pet.face = chair.axis
	return clear and gap.length()<=float(cfg.lag_m)


## A sheathed pair travels at the wearer's boots, including a room
## transfer. Require clear local floor at the new pose for both hulls.
func _heel(pet: Pet) -> void:
	if coat<=0.0:
		retire()
		return
	var anchor := source.torso.global_position
	var ignore: Array[RID] = [pet.get_rid(),chair.get_rid()]
	var world := get_world_3d().direct_space_state
	var check := PhysicsShapeQueryParameters3D.new()
	check.exclude = ignore
	check.collision_mask = MASK|VoxelPart.LAYER_BODY
	for offset: Vector3 in [across,-across,-flat_aim()]:
		var a := anchor+offset*0.77
		var ray := PhysicsRayQueryParameters3D.create(a,a-UP*2.74,MASK,ignore)
		var floor_hit := world.intersect_ray(ray)
		if floor_hit.is_empty() or floor_hit.normal.y<0.67:
			continue
		var foot: Vector3 = floor_hit.position
		var jaw := foot+pet.hull.position
		if not world.intersect_ray(PhysicsRayQueryParameters3D.create(anchor,jaw,MASK,ignore)).is_empty():
			continue
		check.shape = pet.hull.shape
		check.transform = Transform3D(Basis.IDENTITY,jaw)
		if not world.intersect_shape(check,1).is_empty():
			continue
		for way: Vector3 in [flat_aim(),-flat_aim(),across,-across]:
			var pos := foot+way*float(cfg.trail_m)+UP*0.34
			check.shape = (chair.get_child(0) as CollisionShape3D).shape
			check.transform = Transform3D(Basis.IDENTITY,pos)
			if not world.intersect_shape(check,1).is_empty() or not world.intersect_ray(PhysicsRayQueryParameters3D.create(jaw,pos,MASK,ignore)).is_empty():
				continue
			pet.global_position = foot
			chair.global_position = pos
			pet.face = way
			chair.axis = way
			chair.side = way.cross(UP)
			return
	if anchor.distance_to(pet.global_position)>2.84:
		retire()


func work(dt: float) -> void:
	if retired:
		return
	if prop.is_empty() or not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if held>=0.0:
		jet = stream(dt)
		if not sent and not jet.is_empty():
			introduce(jet.from+flat_aim()*0.41,flat_aim(),float(cfg.pet_s))
	if not _active():
		# The chair is consumed on impact. The paid Ray continues to
		# follow the wand until release without waking another prop.
		if sent and (held<0.0 or not told.has("rammed")):
			retire()
		return
	_answer()
	if pets.is_empty():
		_stray()
		if not _active():
			return
		if age>=chair.finish_at:
			chair.retire()
			return
		_push(chair.axis.rotated(UP,jag*dt*2.29),float(cfg.solo_mps),dt)
		_bump(0)
		return
	var pet: Pet = pets[0]
	if not is_instance_valid(pet) or pet.dead or pet.pair!=self:
		pets.erase(pet)
		_stray()
		return
	if age>=pet.until:
		retire()
		return
	if pet.waiting:
		_heel(pet)
		return
	if spec.form=="rune" and not told.has("sprung"):
		if trap.is_empty():
			retire()
			return
		var stepper := sprung(true)
		if stepper==null:
			return
		if not can_bite(stepper) or not chair._clear(skin_at(stepper,trap.at)):
			told.erase("sprung")
			return
		pet.prey = stepper.get_instance_id()
		pet.until = age+float(cfg.pet_s)
		chair.finish_at = pet.until
		trap.clear()
	if age<pet.ready_at or spec.form=="imbue" and pet.prey==0:
		return
	if not _follow(pet,dt):
		return
	var challenger := _select(pet)
	if challenger==null:
		return
	if not nipped:
		pet.snap = age
		nipped = true
		cue("vine_snap",chair.global_position)
		note("nipped",chair.origin_id)
	var dir := (challenger.torso.global_position-pet.global_position).slide(UP).normalized()
	chair.axis = dir if not dir.is_zero_approx() else flat_aim()
	chair.side = chair.axis.cross(UP)
	if _bump(pet.prey):
		return
	_push(chair.axis,float(cfg.tool_mps),dt)
	_bump(pet.prey)


func hazard(at: Vector3) -> Vector3:
	if _active() and near_flat(at,chair.global_position,float(cfg.tool_m)+0.57):
		return chair.global_position
	return Vector3.INF


func paint(out: Array) -> void:
	super(out)
	if held>=0.0 and not jet.is_empty():
		for j: int in 6:
			Ink.line(out,jet.from.lerp(jet.to,j/6.0),jet.from.lerp(jet.to,(j+1)/6.0),0.083,HONEY,1.12)
	if retired or not _active():
		return
	var t := 0.0 if quiet else age
	chair.paint(out,t)
	if pets.is_empty():
		return
	var pet: Pet = pets[0]
	if not is_instance_valid(pet) or pet.dead:
		return
	var dog := pet.global_position+pet.hull.position
	var nose := pet.face
	var flank := nose.cross(UP)
	var head := dog+nose*0.165+UP*0.077
	var snap := maxf(0.0,1.0-absf(age-pet.snap)*5.65)
	Ink.line(out,dog-nose*0.173,dog+nose*0.149,0.191,PAPER,0.22)
	Ink.line(out,dog+UP*0.062,head,0.172,SADDLE,0.3)
	Ink.line(out,head,head+nose*(0.157+snap*0.11),0.13,PAPER,0.36)
	Ink.line(out,head-UP*0.072,head+nose*0.173-UP*(0.068+snap*0.061),0.061,HONEY)
	var tail := dog-nose*0.16
	Ink.line(out,tail,tail+UP*0.21-nose*0.111+flank*0.11*sin(t*18.0),0.078,PAPER)
	for j: int in [-1,1]:
		var ear := head+flank*j*0.094
		Ink.line(out,ear,ear+UP*0.144-nose*0.116,0.094,SADDLE,0.23)
		out.append(VoxelShape.cube(ear+nose*0.063,0.064,TEAL,1.32))
		for k: int in [-1,1]:
			var knee := dog+flank*j*0.103+nose*k*0.122
			var flex := j*k*0.07*sin(t*18.0)
			var paw := knee-UP*(0.201+flex*0.43)+nose*flex
			Ink.line(out,knee,paw,0.077,OCHRE)
			out.append(VoxelShape.cube(paw,0.083,HONEY,0.69))
		if spec.form=="wall":
			var foot := center+across*j*float(cfg.half_m)
			Ink.line(out,foot,foot+UP*0.52,0.066,SADDLE)
			Ink.line(out,foot+UP*0.51,foot+UP*0.36-across*j*0.27,0.074,HONEY)
	if nipped and dog.distance_to(chair.global_position)<float(cfg.lag_m):
		for i in 4:
			var u := fposmod(t*4.8+i*0.25,1.0)
			var spark := head.lerp(chair.global_position,u)+UP*0.13*sin(u*PI)
			out.append(VoxelShape.cube(spark,0.064,HONEY,1.48))
