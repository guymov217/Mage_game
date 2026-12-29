extends "res://scripts/duel/pairs/shadow_bound.gd"
## Bone hands are summoned from a projected shadow. A high lamp erases
## the projection, and the moving edge may be cut off by a real wall.
const PALE := [Fingers.IVORY,Fingers.BONE,Fingers.JOINT]
var pending := []
var _own := false


func release_look() -> Dictionary:
	return {"chunks":PALE,"sparks":[],"light":Color.BLACK,"n":9}


func bolt() -> void:
	_spear(ev.aim_dir,1.0)


func burst() -> void:
	for i: int in [-1,0,1]:
		_spear(ev.aim_dir.rotated(UP,0.23*float(i)),1.0/3.0)


func _spear(dir: Vector3,k: float) -> void:
	var p := throw_body("necromancy",budget*k,_arrived.bind(k),_point,ev.tip,dir,by_size("wisp_mps"))
	if p != null:
		p.g = 0.0
		p.can_sever = false
		p.hits = p.bounces + 1


func _point(t: float,speed: float) -> Array:
	var out := []
	var turn := 0.0 if _quiet else t*4.06
	for i in 15:
		var a := Vector3.BACK*(i*0.074-0.34)
		out.append(VoxelShape.cube(a,0.062+0.069*sin(i/14.0*PI),PALE[i%3],0.0))
		if i in [4,6,8,10]:
			for s: float in [-1.0,1.0]:
				var finger := Vector3(s*0.19,0,0.14).rotated(Vector3.BACK,turn)
				Night.LINE.line(out,a,a+finger,0.067,Fingers.BONE,0.0)
	Skull.draw(out,Vector3.ZERO,Vector3.FORWARD,0.67,0.0,minf(1.0,t*speed),Night.INK[0])
	return out


func busy() -> bool:
	return super() or not pending.is_empty()


func projection(f: Fighter) -> Dictionary:
	var foot := sole(f)
	if not foot.is_finite():
		return {}
	var lamp := Plot.sample(self, foot)
	if float(lamp.peak) < Tuning.f("combo.night_vine.max_lux"):
		return {}
	var a: Vector3 = lamp.at
	var dir := (foot-a).slide(UP)
	if dir.length() < float(cfg.side_m):
		return {}
	var body := clampf(f.torso.global_position.y-foot.y,0.42,1.51)
	var reach := minf(float(cfg.project_m), dir.length()*body/maxf(0.3,a.y-foot.y-body))
	if reach < float(cfg.min_length):
		return {}
	dir = dir.normalized()
	var tip := foot
	for i in range(1,10):
		var probe := ground(foot+dir*(reach*i/9.0)+UP*0.13)
		if not probe.is_finite() or absf(probe.y-tip.y)>0.23 or not sees(tip+UP*0.077,probe+UP*0.077):
			break
		tip = probe
	if tip.distance_to(foot)<float(cfg.min_length):
		return {}
	return {"a":foot,"b":tip,"d":dir,"owner":f}


func plume(q: Dictionary) -> void:
	if q.kind in ["touch","floor","nova"]:
		q.end = age+0.58


func nova() -> void:
	super()
	_own = true


func _call(f: Fighter,owner: Fighter) -> void:
	if not eligible(f,f==source) or not is_instance_valid(owner):
		return
	var shadow := projection(owner)
	if shadow.is_empty():
		note("short",f.get_instance_id())
		return
	if Fingers.buried(self, shadow.b):
		return
	var slot := take_slot()
	if not is_instance_valid(slot):
		return
	pending.append({"f":f,"shadow":shadow,"slot":slot,"due":age+float(cfg.pin_s)})
	note("reaching",shadow.b)
	cue("hand_out",shadow.b)


func touch_body(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k: float) -> void:
	if retired or not targetable(f) or not is_instance_valid(part) or part.fighter!=f or part.missing or part.severed or part.freeze or part.stone:
		return
	var axis := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,axis,at,"necromancy"):
		return
	var h := blow(f,part,at,axis,budget*k*float(cfg.impact),"necromancy")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial",true)
	eats(h, float(cfg.pit_m)*sqrt(k))
	_watch_wisp(h,f,part,{"at":h.point,"dir":axis,"k":k})


func _deliver_wisp(f: Fighter,part: VoxelPart,_h: HitEvent,at: Vector3,axis: Vector3,k: float) -> void:
	var d := axis.slide(UP).normalized()
	var speed := maxf(Tuning.f("shadow.impact_floor"),float(cfg.shove_mps)*sqrt(k*spec.power))
	note("pressure",f.get_instance_id())
	pay_off_at(f,flat_aim() if d.is_zero_approx() else d,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),
		{"kind":"plaster","colors":PALE,"cold":[Night.INK[1],Fingers.JOINT],"emit":0.0,"size":0.049,"fill":0.13,"climb_s":0.14,"burn_s":0.25,"linger_s":0.53},"necromancy",part,at)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	_call(f,source if spec.form=="imbue" else f)


func on_ground(at: Vector3,k: float) -> void:
	super(at,k)
	if spec.form != "bolt":
		return
	for f: Fighter in others():
		if not targetable(f):
			continue
		var q := projection(f)
		if q.is_empty():
			continue
		var spot := Geometry3D.get_closest_point_to_segment(at,q.a,q.b)
		if at.distance_to(spot)<0.24 and sees(at+UP*0.09,q.a+UP*0.09):
			_call(f,f)
			break


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not targetable(f):
			continue
		var shadow := projection(f)
		if shadow.is_empty():
			continue
		var near_pt := Geometry3D.get_closest_point_to_segment(trap.at,shadow.a,shadow.b)
		if near_pt.distance_to(trap.at) < float(trap.r):
			note("shadow_step",near_pt)
			return f
	# A foot can still snap the spear. The hands require a long shadow.
	return super(settle)


func evicted(slot: Node) -> void:
	for q: Dictionary in pending.duplicate():
		if q.slot == slot:
			pending.erase(q)
	super(slot)


func keep(q: Dictionary) -> bool:
	var owner: Fighter = source if spec.form=="imbue" else q.f
	if not is_instance_valid(owner) or not owner.alive:
		return false
	var moved := projection(owner)
	if moved.is_empty() or not sees(q.at+UP*0.13,moved.a+UP*0.13):
		return false
	q["shadow"] = moved
	return (q.at as Vector3).distance_to(Geometry3D.get_closest_point_to_segment(q.at,moved.a,moved.b))<float(cfg.ankle_m)


func work(dt: float) -> void:
	super(dt)
	if _own and age > float(cfg.sweep_s):
		_own = false
		_call(source,source)
	for q: Dictionary in pending.duplicate():
		if not is_instance_valid(q.f) or not is_instance_valid(q.slot) or not is_instance_valid(q.shadow.owner):
			if is_instance_valid(q.slot):
				release_slot(q.slot)
			pending.erase(q)
			continue
		var moving := projection(q.shadow.owner)
		if moving.is_empty() or not eligible(q.f,q.f==source):
			release_slot(q.slot)
			pending.erase(q)
			continue
		q.shadow = moving
		if age < float(q.due):
			continue
		var foot := sole(q.f)
		var touching := foot.is_finite() and foot.distance_to(Geometry3D.get_closest_point_to_segment(foot,moving.a,moving.b)) < float(cfg.ankle_m)
		if touching and sees(moving.a+UP*0.11,foot+UP*0.11) and tether(q.f,foot,Tuning.f("combo.shadow_hands.s"),PALE,q.slot,q.f==source):
			bound.back()["shadow"] = moving
		else:
			release_slot(q.slot)
		pending.erase(q)


func _erase(at: Vector3,r: float,high: bool) -> void:
	for q: Dictionary in (pending+bound):
		if not q.has("shadow"):
			continue
		var shadow: Dictionary = q.shadow
		var p := Geometry3D.get_closest_point_to_segment(at,shadow.a,shadow.b)
		if high:
			if at.y-float(shadow.a.y)<0.62 or not near_flat(at,shadow.a,r):
				continue
		elif at.distance_to(p)>r:
			continue
		if not sees(at,p+UP*0.08):
			continue
		if q in bound:
			_free(q,"lit" if high else "life")
		else:
			pending.erase(q)
			release_slot(q.slot)
		note("dusted",p)


func lit_segment(a: Vector3,b: Vector3,width: float,_skin: Fighter) -> void:
	if absf(a.y-b.y)<0.46:
		return
	for q: Dictionary in (pending+bound):
		if q.has("shadow"):
			var at: Vector3 = q.shadow.a+UP*1.38
			_erase(Geometry3D.get_closest_point_to_segment(at,a,b),width+0.31,true)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school in ["light","life"] and not retired:
		_erase(at,r,school=="light")


func retire() -> void:
	_own = false
	pending.clear()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in mounts:
		var base: Vector3 = q.foot
		var dir := flat_aim().cross(UP)
		for i in 5:
			var at := base+dir*((i-2)*0.105)
			var reach := 0.26 if q.kind!="raise" else 1.73
			var u := 0.32 if age < float(q.armed) else 1.0
			Night.LINE.line(out,at,at+UP*reach*(1.0-absf(i-2.0)*0.17)*u,0.083,PALE[i%3],0.0)
	for q: Dictionary in (pending+bound):
		if not q.has("shadow"):
			continue
		var s: Dictionary = q.shadow
		var side: Vector3 = s.d.cross(UP)
		var closing := 1.0 if q.has("hold") else smoothstep(0.0,1.0,1.0-(float(q.due)-age)/float(cfg.pin_s))
		var foot: Vector3 = q.at if q.has("hold") else s.a
		for k in 17:
			var p: Vector3 = (s.a as Vector3).lerp(s.b,k/16.0)
			var size := 0.23+0.09*sin(k*PI/16.0)
			out.append(VoxelShape.cube(p+UP*0.01,size,Night.INK[0],0.0))
		for sign_: float in [-1.0,1.0]:
			var root: Vector3 = (s.b as Vector3).lerp(foot,0.41+0.51*closing)+side*0.22*sign_
			var wrist := root+UP*(0.04+0.23*closing)
			Night.LINE.line(out,root,wrist,0.087,Fingers.JOINT,0.0)
			Fingers.hand(out,wrist,UP,-side*sign_,0.84,closing,sign_)
