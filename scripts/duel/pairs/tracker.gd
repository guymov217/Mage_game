extends "res://scripts/duel/pairs/grave_minutes.gd"
## Necromancy then Time. A skeleton walks the paid target's recorded
## route. It has no steering toward the target's current position.
var followed := {}
var watch := {}
var click_at := 0.0
var lag := 0.0


func start() -> void:
	lag = Tuning.f("combo.tracker.lag_s")
	super()


func imbue() -> void:
	super()
	if rouse(feet_point(),source)!=null:
		watch[source.get_instance_id()] = echoes.clock


func rider(f: Fighter,_p: VoxelPart,face: Vector3,_d: Vector3,_k: float) -> void:
	var track := source if spec.form=="imbue" else f
	var at := source.torso.global_position if track==source else face
	note("tagged",track.get_instance_id())
	watch[track.get_instance_id()] = echoes.clock
	if spec.form not in ["nova","raise"] or spent==0:
		rouse(at,track)


func setup_site(q: Dictionary) -> void:
	if spec.form not in ["nova","raise"]:
		return
	var targets := []
	for f: Fighter in others():
		if _live_foe(f) and flat_gap(f,q.at)<=float(q.r) and sees(q.at+UP*0.53,f.torso.global_position):
			targets.append(f)
	targets.sort_custom(func(a: Fighter,b: Fighter): return flat_gap(a,q.at)<flat_gap(b,q.at))
	for f: Fighter in targets:
		if spent>=(2 if spec.form=="nova" else 1):
			break
		if rouse(q.at,f)!=null:
			watch[f.get_instance_id()] = echoes.clock


func on_surface(_hit: Dictionary,_k: float) -> void:
	# An arrow in a wall never tags the player behind it.
	pass


func rouse(at: Vector3,foe: Fighter = null) -> Guard:
	if not is_instance_valid(foe) or followed.has(foe.get_instance_id()) or (spent>0 and spec.form!="nova"):
		return null
	var body := super(at,foe)
	if body==null:
		return null
	var id := foe.get_instance_id()
	followed[id] = true
	# Record from the tag onward. A runner cannot be hit before the
	# amber prints catch up to the frame. The path includes his dodge.
	body.lead = {"id":id,"at":echoes.clock,"lock":false,"last":Vector3.INF}
	note("tracking",id)
	return body


func _beat_guard(body: Guard,dt: float) -> void:
	super(body,dt)
	if body.dead or body.used_hand:
		return
	if not is_instance_valid(body.quarry) or not body.quarry.alive or not home.can_hit(body.quarry):
		body.retire()
		return
	if age>=click_at:
		cue("bone_click",body.global_position+UP)
		click_at = age+float(cfg.tick_s)
	var trail := body.lead
	if echoes.clock-float(trail.at)<lag:
		return
	var mark := echoes.behind(int(trail.id),lag)
	if not mark.is_finite():
		if trail.lock:
			body.retire()
			note("lost_track")
		return
	var here := body.global_position
	var along := (mark-here).slide(UP)
	if not trail.lock and along.length()>float(cfg.join_m):
		# A Nova starts at its grave, then meets the recorded lane.
		# It cannot skip the ground between the grave and that lane.
		if not body.clear_to(mark):
			body.retire()
			note("lost_track")
			return
		body.pursue(mark,dt,float(cfg.step_mps),0.06)
		return
	if trail.lock and mark.distance_to(trail.last)>float(cfg.break_m):
		body.retire()
		note("lost_track")
		return
	trail.last = mark
	trail.lock = true
	if along.length_squared()>0.000001:
		var step := along.limit_length(dt*float(cfg.follow_mps))
		var floor_ := body.floor_at(here+step)
		if not floor_.is_finite() or absf(floor_.y-here.y)>0.17:
			body.retire()
			note("lost_track")
			return
		body.face = step.normalized()
		body.move_and_collide(step)
		body.stride += here.distance_to(body.global_position)*5.8
	if (body.global_position-mark).slide(UP).length()>float(cfg.break_m):
		body.retire()
		note("blocked_path")
		return
	if not told.has("following"):
		note("following",mark)
	for f: Fighter in others():
		if not _live_foe(f) or flat_gap(f,mark)>float(cfg.cross_m) or flat_gap(f,body.global_position)>float(cfg.claw_m):
			continue
		var pt := collar(body,f)
		if not pt.is_finite() or body.gap(pt)>float(cfg.claw_m) or absf(pt.y-mark.y)>1.08:
			continue
		var d := (pt-body.global_position).slide(UP)
		if not d.is_zero_approx():
			body.face = d.normalized()
		if timed_hit(body,f,pt):
			note("crossed",f.get_instance_id())
			if mobile(f) and Tuning.i("combo.summon_control_hits")>0 and not used.has(f.get_instance_id()):
				used[f.get_instance_id()] = true
				var span := float(cfg.catch_s)*float(home.room.dazes(f))
				if span>0.06:
					body.chain = hold(f,body.global_position,span,{"limbs":[body.grip_part],"colors":[GOLD,PEARL,Fingers.IVORY],"turns":1.48,"width_m":0.057})
					if body.chain!=null:
						note("held",f.get_instance_id())
		return


func extra() -> bool:
	return not watch.is_empty() or super()


func _after_guard(_dt: float) -> void:
	for id: int in watch.keys():
		if not echoes.footprints.has(id) or (echoes.clock-float(watch[id])>lag and not followed.has(id)):
			watch.erase(id)


func cut_loose(body: Guard) -> void:
	if body.lead.has("id"):
		watch.erase(body.lead.id)
	super(body)


func _leave() -> void:
	watch.clear()


func felt(school: String,at: Vector3,r: float,energy: float,from_: Vector3) -> void:
	super(school,at,r,energy,from_)
	if retired or school not in ["chaos","life"]:
		return
	for body: Guard in guards.duplicate():
		if body.gap(at)<=r or (school=="chaos" and is_instance_valid(body.quarry) and body.quarry.torso.global_position.distance_to(at)<=r+0.28):
			body.retire()
			note("scrambled" if school=="chaos" else "dust",at)


func _print(out: Array,a: Vector3,d: Vector3,s: float,k: float) -> void:
	var side := d.cross(UP)*s
	for i in 3:
		var step := a+side*0.137+d*(i-1)*0.116
		out.append(VoxelShape.cube(step,(0.119 if i else 0.083)*k,GOLD,0.51))
		if i==2:
			for digit in 3:
				out.append(VoxelShape.cube(step+side*(digit-1)*0.069+d*0.087,0.055*k,PEARL,0.33))


func _extras(out: Array) -> void:
	for id: int in watch:
		var rows: Array = echoes.footprints.get(id,[])
		var last := Vector3.INF
		var sign_ := 1.0
		var drawn := 0
		for q: Dictionary in rows:
			if q.t<watch[id] or q.t<echoes.clock-lag:
				continue
			var pos: Vector3 = q.at
			if not last.is_finite():
				last = pos
				continue
			var d := (pos-last).slide(UP)
			if d.length()<0.39:
				continue
			last = pos
			if d.length()>float(cfg.break_m):
				continue
			var foot := ground(pos)
			if foot.is_finite():
				_print(out,foot+UP*0.052,d.normalized(),sign_,1.0)
				drawn += 1
				sign_ *= -1.0
				if drawn>=19:
					break


func _decorate(out: Array,body: Guard,hands: PackedVector3Array) -> void:
	var k := body.growth
	var sternum := body.global_position+UP*1.13*k
	var side := body.face.cross(UP)
	for i: int in hands.size():
		var shoulder := sternum+side*(i*2-1)*0.29*k
		Anatomy.bone(out,shoulder,hands[i],0.062*k,GOLD)
		for j in 4:
			var offset := side*(i*2-1)*(0.33-0.03*j)-UP*(0.14*j)
			out.append(VoxelShape.cube(sternum+offset*k,0.086*k,GOLD,0.6))
	var arm := side if quiet else (-UP).rotated(body.face,sin(age*PI/float(cfg.tick_s))*0.68)
	Anatomy.bone(out,sternum,sternum+arm*0.52*k,0.057*k,PEARL)
	out.append(VoxelShape.cube(sternum+arm*0.52*k,0.147*k,GOLD,0.63))


func _site_art(out: Array,at: Vector3,r: float,_t: float,primed: bool) -> void:
	var d := flat_aim()
	var side := d.cross(UP)
	var span := 0.91 if spec.form=="wall" else minf(2.83,r)
	for i in 7:
		var a := at+d*span*(i-3)/3.0+UP*0.066
		_print(out,a,d,1.0 if i%2==0 else -1.0,1.13)
	for s: float in [-1.0,1.0]:
		var a := at+side*s*0.37
		var b := a+UP*(0.28 if primed else (1.71 if spec.form=="wall" else 0.86))
		Anatomy.bone(out,a,b,0.095)
		Fingers.hand(out,b,d,UP,0.87,0.39,s)
