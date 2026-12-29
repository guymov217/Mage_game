extends "res://scripts/duel/pairs/flight_cast.gd"
## A fragile lamp hunts once. Reveal follows a living, visible lamp,
## never a timer left behind by a dead summon or an old player slot.
const Fold := preload("res://scripts/duel/pairs/gilt_wings.gd")
const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
const Flash := preload("res://scripts/duel/pairs/glare_flash.gd")
var lit := {}
var tails := []
var scored := {}


func release_look() -> Dictionary:
	return {"chunks":[Fold.INK,Fold.TEAL],"sparks":[Fold.MINT,Fold.BUTTER],"light":Fold.SUN,"n":10}


func _face(f: Fighter) -> VoxelPart:
	if not f is Creature and is_instance_valid(f.head) and not f.head.missing and not f.head.severed:
		return f.head
	return f.torso


func _launch(at: Vector3,d: Vector3,mode: String,single := 0,life := -1.0) -> Bird:
	var body := hatch(at,d,float(cfg.flight_s) if life<0.0 else life,single,true)
	if body==null:
		return null
	body.tree_exiting.connect(_removed.bind(body),CONNECT_ONE_SHOT)
	body.mode = mode
	body.route = {"orbit":0,"signed":1.0,"pilot":d,"age":age}
	cue("snow_glint",at)
	return body


func bolt() -> void:
	_launch(ev.tip,ev.aim_dir,"dive",0,Tuning.f("combo.beasts.bite_time"))


func burst() -> void:
	for s: float in [-1.0,1.0]:
		var d := flat_aim().rotated(UP,0.37*s)
		var body := _launch(ev.tip+d*0.23+flat_aim().cross(UP)*s*0.25,d,"dive")
		if body!=null:
			body.route.signed = s


func open_beam() -> void:
	_launch(jet.from,jet.dir,"dive")


func raise() -> void:
	_launch(launch_at+UP*1.88+flat_aim()*0.68,flat_aim(),"patrol",0,INF)


func wall() -> void:
	for p: Vector3 in row(2,float(cfg.half_m)):
		var at := p+UP*1.33
		if not sees(ev.tip,at):
			continue
		var body := _launch(at,flat_aim(),"gate")
		if body!=null:
			body.ready_at = age+float(cfg.wall_s)


func nova() -> void:
	# One flock lease. Lesser sparks cross the gap independently and
	# disappear with the vulnerable queen. Each needs a real clear path.
	var at := launch_at+UP*1.48
	var body := _launch(at,flat_aim(),"queen")
	if body==null:
		return
	for f: Fighter in others():
		if not valid(f):
			continue
		var a := skin_at(f,at)
		if a.distance_to(at)<=float(cfg.ring_m) and body.clear(at,a):
			tails.append({"id":f.get_instance_id(),"at":at,"on":false,"queen":body})
	if tails.is_empty():
		body.retire("empty")


func rune() -> void:
	super()
	if trap.is_empty():
		return
	var body := _launch(trap.at+UP*0.38,flat_aim(),"sleep",0,spec.duration_s)
	if body==null:
		trap.clear()


func intercept(f: Fighter,at: Vector3) -> void:
	if spec.form=="rune":
		if not birds.is_empty():
			var body: Bird = birds[0]
			body.mode = "dive"
			body.prey = f.get_instance_id()
			body.until = age+float(cfg.flight_s)
			body.ready_at = age
	elif spec.form=="imbue":
		var start := source.torso.global_position+UP*0.29
		if sees(start,at):
			_launch(start,flat_aim(),"dive",f.get_instance_id())


func _light(f: Fighter) -> void:
	var id := f.get_instance_id()
	if not lit.has(id):
		Reveal.mark(self,f)
		lit[id] = f
		note("revealed",id)


func _unlight(id: int) -> void:
	if lit.has(id):
		if is_instance_valid(lit[id]):
			Reveal.clear(self,lit[id])
		lit.erase(id)
		note("unlit",id)


func _sting(f: Fighter,p: VoxelPart,a: Vector3,at: Vector3) -> bool:
	var id := f.get_instance_id()
	if scored.has(id) or not valid(f) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	var d := a.direction_to(at)
	if d.is_zero_approx():
		d = flat_aim()
	if warded(f,d,at,"beasts"):
		return false
	var weight := float(cfg.mass_kg)*float(cfg.pace_mps)*clampf(spec.power,0.41,1.29)
	var force := minf(weight,budget*float(cfg.bite_k))*(0.66 if f.head==p else 1.0)
	var h := blow(f,p,at,d,force,"beasts","burn",0.2)
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.44,1.3)))
	var axis := d.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	var scale := 0.2 if Knockback.guarded(f) or Anchors.anchored(self,f) or float(locks.get(id,0.0))>age else 1.0
	var look := {"kind":"plaster","colors":[Fold.MINT,Fold.SUN,Fold.BUTTER],"emit":1.24,"fill":0.101,"climb_s":0.11,"burn_s":0.153,"linger_s":0.47}
	pay_off(f,axis,float(cfg.push_mps)*scale/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	scored[id] = true
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	splash(at,UP,11,1.82,0.062,[Fold.SUN,Fold.BUTTER,Fold.MINT],1.1)
	cue("prism_ray",at)
	# Test the near edge of the sting. The physical lamp behind that
	# edge must not block the gaze test with its own collision sphere.
	Flash.flash(self,at,1.47,float(cfg.strobe_s),1.0,false,f)
	_light(f)
	return true


func _select(body: Bird) -> Dictionary:
	var best := float(cfg.seek_m)
	var chosen := {}
	var a := body.global_position
	var guided := spec.form=="beam" and held>=0.0 and not jet.is_empty()
	var d: Vector3 = jet.dir if guided else body.route.pilot
	for f: Fighter in others():
		if not valid(f,body.prey) or scored.has(f.get_instance_id()):
			continue
		var q := target_piece(body,f,false)
		if q.is_empty() or not body.clear(a,q.at):
			continue
		if body.mode=="gate" and q.gap>float(cfg.wake_m):
			continue
		if body.mode=="patrol" and flat_gap(f,source.torso.global_position)>float(cfg.guard_m):
			continue
		var score := float(q.gap)
		if body.prey==0 and body.mode=="dive" and score>1.16:
			var alignment := a.direction_to(q.at).dot(d)
			if alignment<0.37:
				continue
			score *= 1.0+(1.0-alignment)*2.31
		if score<best:
			chosen = q
			best = score
	return chosen


func _orbit(f: Fighter,s: float) -> Vector3:
	var offset := flat_aim().rotated(UP,age*4.18*s)
	return _face(f).global_position+offset*float(cfg.orbit_m)+UP*(0.22+sin(age*5.17)*0.079)


func _close(body: Bird,a: Vector3,f: Fighter) -> bool:
	if not valid(f) or not is_instance_valid(_face(f)):
		return false
	var face := _face(f).global_position
	return a.distance_to(face)<float(cfg.break_m)+_face(f).half_ext.length() and body.clear(a,face)


func _queen(body: Bird,dt: float) -> void:
	for item: Dictionary in tails.duplicate():
		var f := instance_from_id(item.id) as Fighter
		if not valid(f) or (item.on and not _close(body,item.at,f)):
			_drop(item)
			continue
		var a: Vector3 = item.at
		var p := brushes(f,a,float(cfg.ring_m)+1.25) if f is Creature else f.torso
		if not is_instance_valid(p):
			_drop(item)
			continue
		var q := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var next := _orbit(f,1.0) if item.on else q
		if not body.clear(a,next):
			_drop(item)
			continue
		if not item.on and a.distance_to(q)<=float(cfg.beak_m):
			if not _sting(f,p,a,q):
				_drop(item)
				continue
			item.on = true
		else:
			item.at = a.move_toward(next,dt*float(cfg.pace_mps))
	if tails.is_empty():
		body.retire("spent")


func advance(body: Bird,dt: float) -> void:
	if body.mode=="queen":
		_queen(body,dt)
		return
	if body.mode=="sleep":
		if trap.is_empty():
			body.retire("expired")
		return
	var a := body.global_position
	var pace := float(cfg.pace_mps)
	if body.mode=="orbit":
		var victim := instance_from_id(body.route.orbit) as Fighter
		if not _close(body,a,victim):
			body.retire("lost")
			return
		body.fly(_orbit(victim,body.route.signed),pace,dt)
		return
	var q := _select(body)
	if q.is_empty():
		if body.mode=="patrol":
			body.fly(_orbit(source,1.0),pace,dt)
		elif body.mode=="dive":
			if not body.fly(a+(body.route.pilot as Vector3),pace,dt):
				body.retire("spent")
		return
	var f: Fighter = q.f
	if body.mode=="dive" and q.gap<1.59 and warded(f,a.direction_to(q.at),q.at,"beasts"):
		body.retire("repelled")
		return
	if body.mode!="patrol":
		body.mode = "dive"
		if spec.form!="beam" or held<0.0:
			body.prey = f.get_instance_id()
	if q.gap>float(cfg.beak_m):
		body.fly(q.at,pace,dt)
		return
	if not _sting(f,q.p,a,q.at):
		body.retire("spent")
		return
	if spec.form=="raise":
		body.mode = "patrol"
		return
	body.mode = "orbit"
	body.route.orbit = f.get_instance_id()
	note("orbit",body.route.orbit)


func _drop(item: Dictionary) -> void:
	_unlight(item.id)
	tails.erase(item)


func _removed(body: Bird) -> void:
	# Court cleanup may free one lamp directly while its sibling and
	# the spell remain. Normal retirement already calls unload.
	if not body.dead and body in birds:
		unload(body)
		birds.erase(body)


func unload(body: Bird) -> void:
	if body.mode=="sleep":
		trap.clear()
	elif body.mode=="queen":
		for item: Dictionary in tails.duplicate():
			_drop(item)
	elif body.mode=="patrol":
		for id: int in lit.keys():
			_unlight(id)
	elif body.route.has("orbit"):
		_unlight(body.route.orbit)


func _extinguish(at: Vector3,r: float,reason: String) -> void:
	if retired:
		return
	for body: Bird in birds.duplicate():
		if at.distance_to(body.global_position)<=r and body.clear(body.global_position,at):
			body.retire(reason)
	for item: Dictionary in tails.duplicate():
		if at.distance_to(item.at)<=r and item.queen.clear(item.at,at):
			_drop(item)
			note(reason,item.id)


func water(at: Vector3,r: float) -> void:
	_extinguish(at,r,"drowned")


func shade(at: Vector3,r: float) -> void:
	_extinguish(at,r,"smothered")


func rain_on(f: Fighter,at: Vector3,r: float) -> void:
	if is_instance_valid(f) and lit.has(f.get_instance_id()):
		water(at,r)


func felt(school: String,at: Vector3,r: float,energy: float,from_at: Vector3) -> void:
	super(school,at,r,energy,from_at)
	if school=="psychic":
		_extinguish(at,r,"scared")


func flock(_dt: float) -> void:
	for body: Bird in birds.duplicate():
		var a := body.global_position
		var floor_at := body.floor_at(a)
		if floor_at.is_finite() and a.y-floor_at.y<0.44 and home.soaked(floor_at):
			body.retire("drowned")
			continue
		if body.mode!="patrol":
			continue
		var seen := {}
		for f: Fighter in others():
			if valid(f) and a.distance_to(skin_at(f,a))<=float(cfg.guard_m) and body.clear(a,skin_at(f,a)):
				_light(f)
				seen[f.get_instance_id()] = true
		for id: int in lit.keys():
			if not seen.has(id):
				_unlight(id)


func retire() -> void:
	super()
	for id: int in lit.keys():
		_unlight(id)
	tails.clear()


func glows() -> Array:
	var points := []
	for item: Dictionary in tails:
		if points.size()<3:
			points.append({"at":item.at,"r":3.65,"e":1.18,"c":Fold.BUTTER})
	for body: Bird in birds:
		if points.size()<3:
			points.append({"at":body.global_position,"r":4.47,"e":0.39 if body.mode=="sleep" else 1.63,"c":Fold.SUN})
	return points


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	for body: Bird in birds:
		if body.mode=="sleep" and not trap.is_empty():
			Fold.seed(out,trap.at,body.face.cross(UP),t,1.16)
			continue
		var a := body.global_position
		Fold.insect(out,a,body.face,t,1.19 if body.mode!="queen" else 1.51,true)
		for i: int in body.trail.size():
			var p: Vector3 = body.trail[i]
			out.append(VoxelShape.cube(p,0.075-0.008*i,Fold.BUTTER if i%2 else Fold.MINT,1.18-i*0.15))
		if body.mode=="gate":
			Fold.seed(out,body.origin-UP*1.33,body.axis.cross(UP),t,1.42)
	for item: Dictionary in tails:
		Fold.insect(out,item.at,flat_aim().rotated(UP,t*3.14),t,0.89,true)
	if coat>0.0 and is_instance_valid(casting_arm()):
		var arm := casting_arm()
		var d := flat_aim().rotated(UP,t*3.6)
		Fold.insect(out,arm.global_position+d*0.164,d.cross(UP),t,0.87,true)
	if held>=0.0 and not jet.is_empty():
		Line.line(out,jet.from,jet.to,0.085,Fold.MINT,1.14)
