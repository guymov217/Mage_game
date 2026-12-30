extends "res://scripts/duel/pairs/hanging_lens.gd"
## Each ball has a world position and a velocity. A gust changes who
## can get hurt without reassigning the original paid attack.
const Gale := preload("res://scripts/duel/pairs/gale.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const MOSS := Color("6d9336")
const THORN := Color("69402e")
const LILAC := Color("e6d8ff")
const TIP := Color("d9fa75")
var hooks := {}
var air_from := Vector3.INF
var next_wind := 0.0


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[MOSS,THORN,TIP],"sparks":[LILAC,TIP],"light":LILAC,"n":17}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single) or friend(f):
		return false
	if f is Creature:
		var owner := int(f.memory.get("summoner",-1))
		if owner>=0 and (owner==source.slot or SpellHits.teammate(owner,source)):
			return false
	return true


func _size_m() -> float:
	return Tuning.f("combo.thorn_ball.size_m")


func bolt() -> void:
	_gate(ev.tip,ev.tip+ev.aim_dir*float(cfg.range_m),ev.aim_dir,_size_m(),"sail")


func burst() -> void:
	var side := flat_aim().cross(UP)
	var goal := ev.tip+ev.aim_dir*float(cfg.burst_m)
	for j: int in [0,-1,1]:
		var p := ev.tip+side*j*0.54
		if sees(ev.tip,p):
			var q := _gate(p,goal,p.direction_to(goal),_size_m()*0.67,"train",0.74)
			q["bundle"] = true


func _tangle() -> void:
	if spec.form!="burst" or gates.size()<2 or age<float(cfg.burst_m)/float(cfg.orb_mps)-0.083:
		return
	var first := {}
	for q: Dictionary in gates.duplicate():
		if not q.get("bundle",false) or q.get("blown",false) or q.mode=="fall":
			continue
		if first.is_empty():
			first = q
			continue
		if first.at.distance_to(q.at)>float(cfg.join_m) or not sees(first.at,q.at):
			continue
		gates.erase(q)
		for entry: Dictionary in hooks.values():
			if entry.ball==q:
				entry.ball = first
		first.r = minf(_size_m()*1.37,float(first.r)+_size_m()*0.35)
		first.k = minf(1.0,float(first.k)+0.13)
		_flash(first.at,first.n,first.k)
		note("tangled",first.id)


func _open(q: Dictionary) -> void:
	if spec.form=="raise":
		var a: Vector3 = q.at+UP*float(cfg.high_m)
		if sees(q.at+UP*0.12,a):
			var ball := _gate(a,a,flat_aim(),_size_m(),"park",q.k)
			ball["hunt"] = true
			note("hunting",ball.id)
		return
	super(q)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	if serial==0:
		_gate(jet.from,jet.to,jet.dir,_size_m(),"tow",0.89)
	if gates.is_empty() or gates[0].mode!="tow":
		return
	var q: Dictionary = gates[0]
	var a: Vector3 = jet.from
	var b: Vector3 = jet.to
	q.goal = a.move_toward(b,minf(float(cfg.tow_m),maxf(0.0,a.distance_to(b)-0.18)))
	q.n = jet.dir


func _prick(q: Dictionary,f: Fighter,p: VoxelPart,point: Vector3) -> bool:
	var d: Vector3 = q.n
	if d.slide(UP).length_squared()<0.035:
		d = flat_aim()
	if warded(f,d,point,"levitation"):
		gates.erase(q)
		return false
	var k := float(q.k)
	var j := maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.impact)*k)
	var h := blow(f,p,point,d,j,"levitation","cut")
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"depth_k",Tuning.f("combo.payload_share")*0.44)
	SpellHits.set_edge(h,d.cross(UP).normalized()*0.094)
	eats(h,float(cfg.pit_m)*clampf(sqrt(k*spec.power),0.58,1.0))
	var dust := Prism.pay()
	dust.colors = [MOSS,TIP,LILAC]
	var push := minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*sqrt(k))
	pay_off(f,d.slide(UP).normalized(),push/maxf(0.1,Tuning.f("knockback.gain_hit")),dust,"levitation")
	var id := f.get_instance_id()
	note("pressure",id)
	if f==source:
		note("backfire_burr",id)
	if spec.form=="imbue":
		note("returned",id)
	_flash(point,d,k)
	if not mobile(f) or Tuning.i("combo.zone_control_hits")<1:
		return true
	var span := float(cfg.hold_s)*Tuning.f("combo.payload_share")*clampf(float(home.room.dazes(f)),0.0,1.0)
	var knot := hold(f,point,span,{"limbs":[p],"colors":[THORN,MOSS,LILAC],"slow":0.0,"turns":2.4,"width_m":0.053,"emit":0.43})
	if knot!=null:
		hooks[id] = {"f":f,"part":p,"knot":knot,"ball":q}
		note("caught",p)
	return true


func _touch_gate(q: Dictionary) -> void:
	var people := others()
	if q.get("blown",false) and q.single==0 and not other_gust(source):
		people.append(source)
	for f: Fighter in people:
		var id := f.get_instance_id()
		if struck.has(id) or blocked.has(id) or not home.can_hit(f) or DuelDodge.passing(f):
			continue
		if f!=source and not eligible(f,q.single):
			continue
		var p := brushes(f,q.at,float(q.r))
		if not is_instance_valid(p) or p.freeze or p.missing or p.severed or p.fighter!=f:
			continue
		var point := p.to_global(p.to_local(q.at).clamp(-p.half_ext,p.half_ext))
		if not sees(q.at,point):
			continue
		if _prick(q,f,p,point):
			if q.mode not in ["park","tow"]:
				_park(q)
			q["hunt"] = false
		if not gates.has(q):
			return


func _hunt(q: Dictionary) -> Vector3:
	var a: Vector3 = q.at
	var best := float(cfg.chase_m)
	var goal := a
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(f.torso):
			continue
		var b := f.torso.global_position
		if a.distance_to(b)<best and sees(a,b):
			best = a.distance_to(b)
			goal = b
	return a.direction_to(goal)*float(cfg.chase_mps)


func _drift(q: Dictionary,v: Vector3,dt: float) -> void:
	if v.length_squared()<0.0001:
		return
	var a: Vector3 = q.at
	var n := v.normalized()
	var b := a+v*dt
	var ray := PhysicsRayQueryParameters3D.create(a,b+n*float(cfg.sweep_m),MASK)
	ray.hit_from_inside = true
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		q.at = a.move_toward(wall.position,maxf(0.0,a.distance_to(wall.position)-float(cfg.sweep_m)))
		q["velocity"] = Vector3.ZERO
		if q.mode=="tow":
			_park(q)
		note("stopped",q.at)
		return
	q.n = n
	q.at = b
	q["roll"] = float(q.get("roll",0.0))+v.length()*dt*1.91


func _move_gate(q: Dictionary,dt: float) -> void:
	if q.mode=="wand":
		if coat<=0.0:
			gates.erase(q)
			return
		var top := source.head if is_instance_valid(source.head) and not source.head.missing and not source.head.severed else source.torso
		q.at = top.global_position+UP*(top.half_ext.y+0.22)
		q.n = flat_aim()
		return
	if q.mode=="tow":
		if jet.is_empty():
			_park(q)
		else:
			var velocity: Vector3 = (q.goal-q.at).limit_length(13.2*dt)/maxf(dt,0.0001)
			_drift(q,velocity,dt)
			if q.mode=="tow":
				_touch_gate(q)
		return
	if q.mode!="park":
		super(q,dt)
		return
	var v: Vector3 = _hunt(q) if q.get("hunt",false) else q.get("velocity",Vector3.ZERO)
	_drift(q,v,dt)
	if q.get("blown",false):
		q.velocity = (q.velocity as Vector3)*exp(-dt*float(cfg.drag_hz))


func _push(q: Dictionary,d: Vector3,scale: float) -> void:
	if q.mode in ["wand","fall"] or q.single!=0 or scale<=0.0 or d.is_zero_approx():
		return
	if q.mode!="park":
		_park(q)
	var speed := float(cfg.breeze_mps)*Tuning.f("combo.thorn_ball.push_mult")
	var v: Vector3 = q.get("velocity",Vector3.ZERO)
	q["velocity"] = (v*0.19+d.normalized()*speed*scale).limit_length(speed)
	q["blown"] = true
	q["hunt"] = false
	q.n = (q.velocity as Vector3).normalized()
	note("blown",q.id)


func gust(at: Vector3,r: float) -> void:
	var point := air_from if air_from.is_finite() else at
	air_from = Vector3.INF
	if retired:
		return
	for q: Dictionary in gates:
		if q.at.distance_to(at)>r+float(q.r) or not sees(at,q.at) or not sees(point,q.at):
			continue
		var d := point.direction_to(q.at)
		_push(q,d if not d.is_zero_approx() else -q.n,1.0)


func _weather() -> void:
	if age<next_wind or gates.is_empty():
		return
	next_wind = age+float(cfg.turn_s)
	for actor: Node in home._alive():
		if actor==self or actor.retired or not actor.get("wind") is Gale:
			continue
		var gale: Gale = actor.get("wind")
		for q: Dictionary in gates:
			var read := gale.felt(q.at)
			if float(read[0])<=0.0:
				continue
			var wave: Dictionary = read[2]
			if not sees(wave.from,q.at):
				continue
			var key := "%d.%d" % [actor.get_instance_id(),wave.n]
			var seen: Dictionary = q.get("seen_waves",{})
			if not seen.has(key):
				seen[key] = true
				q["seen_waves"] = seen
				_push(q,read[1],float(read[0]))


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if retired:
		return
	if school=="gravity":
		for q: Dictionary in gates:
			if q.mode=="fall" or q.at.distance_to(at)>r+float(q.r) or not sees(at,q.at):
				continue
			if q.mode=="wand":
				coat = 0.0
			if q.mode=="tow":
				held = -1.0
				jet.clear()
			var soil := ground(q.at,13.0)
			q.goal = soil+UP*0.076 if soil.is_finite() else q.at-UP*3.0
			q.mode = "fall"
			q.end = age+1.21
			note("dropped",q.id)
	elif school=="air":
		air_from = origin
	elif school!="fire" and (school=="telekinesis" or energy>=Tuning.f("tether.cut_J")):
		for q: Dictionary in gates:
			var point := origin if origin.is_finite() else at
			if q.at.distance_to(at)<=r+float(q.r) and sees(at,q.at) and sees(point,q.at):
				var d := point.direction_to(q.at)
				_push(q,d if not d.is_zero_approx() else -q.n,0.86)


func _free_hook(id: int,why: String) -> void:
	var entry: Dictionary = hooks[id]
	hooks.erase(id)
	if is_instance_valid(entry.knot) and not entry.knot.done:
		entry.knot.release(why)
	note(why,id)


func upkeep(dt: float) -> void:
	_weather()
	super(dt)
	_tangle()
	for id: int in hooks.keys():
		var q: Dictionary = hooks[id]
		if not is_instance_valid(q.part) or q.part.missing or q.part.severed or not is_instance_valid(q.f) or q.part.fighter!=q.f or not home.can_hit(q.f) or (q.f!=source and not eligible(q.f)):
			_free_hook(id,"escaped")
		elif not gates.has(q.ball) or q.ball.mode=="fall" or not is_instance_valid(q.knot) or q.knot.done:
			_free_hook(id,"released")
		elif q.ball.at.distance_to(q.part.global_position)>float(q.ball.r)+float(cfg.tear_m) or not sees(q.ball.at,q.part.global_position):
			_free_hook(id,"released")


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in gates.duplicate():
		if at.distance_to(q.at)>r+float(q.r) or not sees(at,q.at):
			continue
		if q.mode=="wand":
			coat = 0.0
		gates.erase(q)
		splash(q.at,UP,14,2.12,0.072,[THORN,MOSS,TIP],0.81)
		note("burnt",q.id)
	for id: int in hooks.keys():
		var q: Dictionary = hooks[id]
		if not gates.has(q.ball) or (is_instance_valid(q.part) and q.part.global_position.distance_to(at)<r+0.17 and sees(at,q.part.global_position)):
			_free_hook(id,"scorched")
	if not trap.is_empty() and trap.at.distance_to(at)<=r+0.34 and sees(at,trap.at+UP*0.14):
		trap.clear()
		note("burnt",at)


func extra() -> bool:
	return super() or not hooks.is_empty()


func stop_all() -> void:
	for id: int in hooks.keys():
		_free_hook(id,"spent")
	super()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.071,Color("c6ff98"),1.02)
	var t := 0.0 if quiet else age
	if spec.form=="wall":
		# The burrs unfurl into the parked balls as their actual arming time approaches.
		var row_axis := flat_aim().cross(UP).normalized()
		for mark: Dictionary in marks:
			var opening := clampf((age-float(mark.born))/float(cfg.arm_s),0.0,1.0)
			var seed: Vector3 = mark.at+UP*float(cfg.high_m)*(0.48+0.52*opening)
			out.append(VoxelShape.cube(seed,0.24,MOSS,0.56))
			for tooth in 8:
				var angle := TAU*tooth/8.0+0.46*t
				var spine := row_axis*cos(angle)+UP*sin(angle)
				var tip := seed+spine*(0.22+0.26*opening)
				Ink.line(out,seed,tip,0.075,THORN if tooth%2 else MOSS,0.46)
				Ink.line(out,tip,tip+spine.cross(flat_aim())*0.14-spine*0.061,0.064,TIP,1.0)
	for q: Dictionary in gates:
		var a: Vector3 = q.at
		var r := clampf(float(q.r),0.34,0.91)
		if q.mode=="wand":
			r = 0.29
		var spin := 0.0 if quiet else float(q.get("roll",0.0))
		var axis: Vector3 = q.n if not q.n.is_zero_approx() else UP
		var s := axis.cross(UP).normalized() if absf(axis.y)<0.93 else Vector3.RIGHT
		out.append(VoxelShape.cube(a,0.41*r,LILAC,1.27))
		for j in 4:
			var spoke := s.rotated(axis,j*0.785+0.66*t)
			var prev := a+spoke.rotated(s,spin)*r*0.69
			for i in range(1,10):
				var theta := TAU*i/9.0
				var d := (spoke*cos(theta)+axis*sin(theta)).rotated(s,spin)
				var tip := a+d*r*(0.65+0.067*cos(i+j+t*3.7))
				Ink.line(out,prev,tip,0.064,THORN if (i+j)%2 else MOSS,0.31)
				var thorn := tip+d*r*0.31+axis.cross(d)*r*0.087
				Ink.line(out,tip,thorn,0.047,TIP if (i+j)%3 else LILAC,0.84)
				if i%3==0:
					out.append(VoxelShape.cube(tip,0.11,LILAC,0.72))
				prev = tip
		if q.get("blown",false):
			var v: Vector3 = (q.velocity as Vector3).limit_length(5.44)
			for j in 3:
				var p := a+s.rotated(axis,j*TAU/3.0)*r*0.42
				Ink.line(out,p,p-v*0.156,0.057,LILAC,0.78)
	if not jet.is_empty() and not gates.is_empty() and gates[0].mode=="tow":
		Ink.line(out,jet.from,gates[0].at,0.066,LILAC,0.67)
	if not trap.is_empty():
		for i in 6:
			var d := flat_aim().rotated(UP,TAU*i/6.0)
			var a: Vector3 = trap.at+d*0.21+UP*0.042
			Ink.line(out,a,a+d*0.31+UP*(0.09+0.076*sin(i+t)),0.092,MOSS)
			Ink.line(out,a,a-d*0.18+UP*0.16,0.053,LILAC,0.84)
	for entry: Dictionary in hooks.values():
		if is_instance_valid(entry.part) and gates.has(entry.ball):
			var p: Vector3 = entry.part.global_position
			Ink.line(out,p,entry.ball.at,0.043,TIP,0.67)


func glows() -> Array:
	var lights := []
	for q: Dictionary in gates:
		lights.append({"at":q.at,"e":0.72,"r":1.46,"c":LILAC})
		if lights.size()>=2:
			break
	return lights
