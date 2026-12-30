extends "res://scripts/duel/pairs/hanging_lens.gd"
## One seed, one recipient. The wound count chooses a route, but actual
## travel and first contact decide who keeps the pod.
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const LILAC := Color("d4b1ff")
const FERN := Color("5ab16d")
const DEW := Color("c3ff88")
const PLUM := Color("814896")
var knots := {}
var patched := {}
var baseline := {}
var fresh_cut := false
var dressed := false


func start() -> void:
	super()
	if is_instance_valid(watch):
		watch.blade_walls.erase(self)


func release_look() -> Dictionary:
	return {"chunks":[FERN,PLUM,DEW],"sparks":[LILAC,DEW],"light":LILAC,"n":14}


func cross_piece(_p: SolidPieces.Piece,_motion: Vector3) -> Dictionary:
	return {}


func intercept(_p: SolidPieces.Piece,_cut: Dictionary) -> bool:
	return false


func measure(_f: Fighter,_p: VoxelPart) -> float:
	return 1.0


func _patient(a: Vector3,reserved := {},reach := INF) -> Fighter:
	var best: Fighter
	var count := 0
	var distance := Tuning.f("combo.seeking_pod.range_m")
	for f: Fighter in Growth.bodies():
		if f==source or not Suture.friendly(self,f) or not is_instance_valid(f.torso) or not court.is_ancestor_of(f) or f.is_queued_for_deletion():
			continue
		var id := f.get_instance_id()
		if reserved.has(id) or patched.has(id):
			continue
		var delta := f.torso.global_position.distance_to(a)
		if delta>reach or delta>Tuning.f("combo.seeking_pod.range_m") or not Suture.has_wound(f) or not sees(a,f.torso.global_position):
			continue
		var n := Suture.wounds(f).size()
		if n>count or (n==count and delta<distance):
			count = n
			distance = delta
			best = f
	return best


func _select(q: Dictionary) -> void:
	var booked := {}
	for other: Dictionary in gates:
		if other.id!=q.id and is_instance_valid(other.get("target")):
			booked[other.target.get_instance_id()] = true
	var f := _patient(q.at,booked)
	q["scan"] = age+0.16
	if not is_instance_valid(f):
		q.erase("target")
		return
	q["target"] = f
	q.mode = "seek"
	q.end = minf(float(q.born)+float(cfg.range_m)/float(cfg.orb_mps)+Tuning.f("levitation.hang_s"),float(cfg.life_s))
	note("patient",f.get_instance_id())


func _send_pod(a: Vector3,b: Vector3,way: Vector3,k: float,seek: bool) -> Dictionary:
	var q := _gate(a,b,way,float(cfg.orb_m),"train",k)
	q["seek"] = seek
	q["travel"] = 0.0
	if seek:
		_select(q)
	return q


func bolt() -> void:
	_send_pod(ev.tip,ev.tip+ev.aim_dir*float(cfg.range_m),ev.aim_dir,1.0,true)


func burst() -> void:
	for i: int in [0,-1,1]:
		var d := ev.aim_dir.rotated(UP,i*float(cfg.fan_rad))
		_send_pod(ev.tip,ev.tip+d*float(cfg.burst_m),d,0.72,true)


func nova() -> void:
	var a := feet_point()+UP*float(cfg.high_m)
	for point: Vector3 in ring(6,float(cfg.ring_m)):
		var b := point+UP*float(cfg.high_m)
		var q := _send_pod(a,b,a.direction_to(b),0.78,true)
		q.r = float(cfg.nova_m)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if not jet.is_empty() and serial==0:
		_send_pod(jet.from,jet.to,jet.dir,0.91,false)


func _stepper() -> void:
	if age>=float(trap.arm):
		var a: Vector3 = trap.at+UP*float(cfg.high_m)
		var buddy := _patient(a)
		if is_instance_valid(buddy):
			_send_pod(a,buddy.torso.global_position,a.direction_to(buddy.torso.global_position),0.91,true)
			trap.clear()
			note("sprung",buddy)
			return
	super()


func _open(q: Dictionary) -> void:
	if spec.form=="raise":
		var a: Vector3 = q.at+UP*float(cfg.high_m)
		var mother := _gate(a,a,UP,0.47,"mother")
		mother.end = age+maxf(float(cfg.fruit_s)+0.42,spec.duration_s)
		mother["next"] = age
		note("mother",a)
		return
	super(q)


func imbue() -> void:
	for p: VoxelPart in Suture.wounds(source):
		baseline[p.get_instance_id()] = p.bleed+p.artery
	super()


func _shed(h: HitEvent,part: VoxelPart) -> void:
	var before := coat
	super(h,part)
	if before>0.0 and coat<=0.0:
		fresh_cut = true


func _stitch_wearer() -> void:
	if dressed or (coat<=0.0 and not fresh_cut):
		return
	for p: VoxelPart in Suture.wounds(source):
		if p.bleed+p.artery<=float(baseline.get(p.get_instance_id(),0.0))+0.0001:
			continue
		if Suture.close(p):
			dressed = true
			coat = 0.0
			note("stitched",p)
			_flash(p.global_position,UP,1.0)
			break
	fresh_cut = false


func _move_gate(q: Dictionary,dt: float) -> void:
	if q.mode=="mother":
		if age>=float(q.next):
			q.next = age+float(cfg.fruit_s)
			patched.clear()
			_send_pod(q.at,q.at+flat_aim()*1.27,flat_aim(),0.68,true)
			note("fruit",serial)
		return
	if q.mode=="wand":
		if coat<=0.0:
			gates.erase(q)
			return
		var d := flat_aim().rotated(UP,age*2.5)
		q.at = source.torso.global_position+d*float(cfg.hand_m)+UP*0.29
		q.n = d
		return
	if q.mode in ["fall","park"] or not q.get("seek",false):
		super(q,dt)
		return
	if age>=float(q.get("scan",0.0)):
		_select(q)
	if not q.has("target"):
		if q.mode=="seek":
			_park(q)
		else:
			super(q,dt)
		return
	if not is_instance_valid(q.target):
		q.erase("target")
		_park(q)
		return
	var f: Fighter = q.target
	if not is_instance_valid(f) or not Suture.friendly(self,f) or not is_instance_valid(f.torso) or not Suture.has_wound(f) or not sees(q.at,f.torso.global_position):
		q.erase("target")
		_park(q)
		return
	var a: Vector3 = q.at
	var toward := a.direction_to(f.torso.global_position)
	if float(q.travel)<0.01:
		q.n = toward
	else:
		q.n = (q.n as Vector3).lerp(toward,clampf(dt*float(cfg.turn_hz),0.0,1.0)).normalized()
	var b: Vector3 = a+q.n*float(cfg.orb_mps)*dt
	if not sees(a,b+q.n*0.082) or float(q.travel)>=float(cfg.range_m):
		q.erase("target")
		_park(q)
		return
	q.at = b
	q.travel = float(q.travel)+a.distance_to(b)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float,frozen: bool) -> bool:
	if not super(f,p,at,d,k,frozen):
		return false
	var id := f.get_instance_id()
	if knots.has(id) or not mobile(f) or Tuning.i("combo.zone_control_hits")<1:
		return true
	var foot := ground(f.torso.global_position)
	if not foot.is_finite() or absf(f.torso.global_position.y-foot.y)>2.04 or not sees(foot+UP*0.17,at):
		return true
	var span := float(cfg.hold_s)*Tuning.f("combo.payload_share")*clampf(float(home.room.dazes(f)),0.0,1.0)
	var knot := hold(f,foot,span,{"colors":[PLUM,FERN,DEW],"slow":0.0,"turns":2.16,"width_m":0.057,"emit":0.51})
	if knot!=null:
		knots[id] = {"f":f,"knot":knot,"at":foot}
		note("intercepted",id)
	return true


func _touch_gate(q: Dictionary) -> void:
	if q.mode=="mother":
		return
	var axis: Vector3 = q.n
	for foe: Fighter in others():
		var id := foe.get_instance_id()
		if not eligible(foe,q.single) or struck.has(id):
			continue
		var p := brushes(foe,q.at,float(q.r))
		if not is_instance_valid(p) or p.freeze or p.missing or p.severed or p.fighter!=foe:
			continue
		var at := p.to_global(p.to_local(q.at).clamp(-p.half_ext,p.half_ext))
		if not sees(q.at,at):
			continue
		var way := flat_aim() if absf(axis.y)>0.96 else axis
		if _impact(foe,p,at,way,float(q.k),false) or blocked.has(id):
			gates.erase(q)
			return
	if q.single!=0:
		return
	var f: Fighter = q.target if is_instance_valid(q.get("target")) else null
	if q.mode=="park" or spec.form=="beam":
		f = _patient(q.at,{},float(q.r)+0.61)
	if not is_instance_valid(f) or not Suture.friendly(self,f) or not is_instance_valid(f.torso) or patched.has(f.get_instance_id()):
		return
	if brushes(f,q.at,float(q.r))==null or not sees(q.at,f.torso.global_position):
		return
	var cuts := Suture.wounds(f)
	if not cuts.is_empty() and Suture.close(cuts[0]):
		patched[f.get_instance_id()] = true
		gates.erase(q)
		_flash(cuts[0].global_position,q.n,1.0)
		note("mended",cuts[0])


func _release(id: int,why: String) -> void:
	var q: Dictionary = knots[id]
	knots.erase(id)
	if is_instance_valid(q.knot) and not q.knot.done:
		q.knot.release(why)
	note(why,id)


func upkeep(dt: float) -> void:
	_stitch_wearer()
	super(dt)
	for id: int in knots.keys():
		var q: Dictionary = knots[id]
		if not is_instance_valid(q.f) or not eligible(q.f) or not is_instance_valid(q.knot) or q.knot.done:
			_release(id,"released")


func flame(at: Vector3,r: float) -> void:
	if retired:
		return
	for q: Dictionary in gates.duplicate():
		if q.at.distance_to(at)>r+float(q.r) or not sees(at,q.at):
			continue
		if q.mode=="wand":
			coat = 0.0
		gates.erase(q)
		note("burnt",q.id)
		splash(q.at,UP,9,1.57,0.064,[PLUM,FERN,DEW],0.68)
	for id: int in knots.keys():
		var p: Vector3 = knots[id].at+UP*0.28
		if p.distance_to(at)<=r+0.31 and sees(at,p):
			_release(id,"burnt")
	if not trap.is_empty() and at.distance_to(trap.at)<=r+0.32 and sees(at,trap.at+UP*0.13):
		trap.clear()
		note("burnt",at)


func felt(school: String,at: Vector3,r: float,energy: float,origin: Vector3) -> void:
	if school=="gravity":
		super(school,at,r,energy,origin)


func extra() -> bool:
	return super() or not knots.is_empty()


func stop_all() -> void:
	for id: int in knots.keys():
		_release(id,"spent")
	super()


func paint(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.071,Color("ffc1e8"),1.02)
	var t := 0.0 if quiet else age
	if spec.form=="wall":
		# A pair of sepals opens around the seed at each real emergence point.
		var row_axis := flat_aim().cross(UP).normalized()
		for mark: Dictionary in marks:
			var opening := clampf((age-float(mark.born))/float(cfg.arm_s),0.0,1.0)
			var base: Vector3 = mark.at+UP*0.08
			var bud := base+UP*float(cfg.high_m)*(0.34+0.61*opening)
			Ink.line(out,base,bud,0.084,FERN,0.42)
			out.append(VoxelShape.cube(bud,0.20,DEW,1.05))
			for hand: int in [-1,1]:
				var wing := row_axis*float(hand)
				var leaf := bud+wing*(0.17+0.21*opening)-UP*0.13
				Ink.line(out,bud-UP*0.32,leaf,0.096,FERN)
				Ink.line(out,leaf,bud+UP*0.34+wing*0.11,0.076,PLUM,0.8)
				Ink.line(out,bud+UP*0.34+wing*0.11,bud+UP*0.53,0.071,LILAC,0.9)
	for q: Dictionary in gates:
		var axis: Vector3 = q.n if not q.n.is_zero_approx() else UP
		var u := 1.44 if q.mode=="mother" else 1.0
		var side := flat_aim() if absf(axis.y)>0.91 else axis.cross(UP).normalized()
		var a: Vector3 = q.at
		out.append(VoxelShape.cube(a,0.225*u,DEW,1.27))
		for j in 7:
			var d := side.rotated(axis,TAU*j/7.0+t*1.51)
			var tip := a+d*0.16*u+axis*0.09*u
			Ink.line(out,a-axis*0.26*u,tip,0.091*u,PLUM)
			Ink.line(out,tip,tip+axis*0.139*u-d*0.099*u,0.073*u,LILAC,0.88)
			Ink.line(out,tip,tip+d*0.087*u-axis*0.18*u,0.053*u,FERN)
		var last := a
		for j in 8:
			var p := a-axis*(j+1)*0.089+side*sin(t*5.2+j*0.71)*(0.044+0.013*j)
			Ink.line(out,last,p,0.047,FERN)
			if j%3==2:
				out.append(VoxelShape.cube(p+side*0.057,0.061,DEW,0.84))
			last = p
	if not trap.is_empty():
		for i in 8:
			var d := flat_aim().rotated(UP,TAU*i/8.0)
			var a: Vector3 = trap.at+UP*0.053
			Ink.line(out,a+d*0.16,a+d*0.64+UP*(0.13+0.078*sin(i+t)),0.089,FERN if i%2 else LILAC)
	for q: Dictionary in flashes:
		var u := clampf((age-float(q.born))/0.27,0.0,1.0)
		for i in 9:
			var d := flat_aim().rotated(UP,TAU*i/9.0)
			out.append(VoxelShape.cube(q.at+d*u*0.51+UP*u*0.39,0.08*(1.0-u),DEW,0.98))


func glows() -> Array:
	var lights := []
	for q: Dictionary in gates:
		lights.append({"at":q.at,"e":0.74,"r":1.47,"c":LILAC})
		if lights.size()>=2:
			break
	return lights
