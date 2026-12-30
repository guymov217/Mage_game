extends "res://scripts/duel/pairs/shin_roots.gd"
## The standing controller bends its own knees. Turning, looking and
## drawing stay available. Never enter the voluntary surrender state.
const HOLD := &"ord_root_knee"
const PEAR := Color("c8eb75")
const WEIGHT := Color("b581e4")
var knees := {}
var braces: Knockback
var grace := -1.0


const BlossomArt := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _bloom_contacts := []


func _bloom_landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	BlossomArt.bloom_contact(h,f,p,res,self,_bloom_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_bloom_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks":Leaf.BARK,"sparks":[PEAR,WEIGHT],"light":PEAR,"n":15}


func imbue() -> void:
	super()
	braces = Knockback.current
	if is_instance_valid(braces):
		braces.pushed.connect(_brace)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if coat>0.0:
		grace = age+float(cfg.brace_s)
	super(h,p)


func _brace(f: Fighter,info: Dictionary) -> void:
	if retired or f!=source or not f.alive or f.in_air() or not home.live() or (coat<=0.0 and age>grace) or info.get("tk",false) or told.has("braced"):
		return
	var d: Vector3 = info.get("dir",Vector3.ZERO)
	var v := minf(float(info.get("dv",0.0)),float(home.room.limits().dv_mps))
	if v<0.08 or not ground(f.torso.global_position).is_finite():
		return
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			p.apply_central_impulse(-d.slide(UP)*p.mass*v*float(cfg.brace_k))
	note("braced",v)


func _clear(f: Fighter) -> bool:
	if not valid(f) or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or is_instance_valid(f.holding) or f.has_meta(&"ord_braced_knee"):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func bind_root(q: Dictionary) -> void:
	var f: Fighter = q.f
	if not _clear(f) or f.has_meta(HOLD) or RuneTrap.has_status(f,"rooted") or Tuning.i("combo.zone_control_hits")<1:
		return
	var running := float(q.speed)>float(cfg.stride_mps)
	var span := float(cfg.trip_s) if running else Tuning.f("combo.nature_gravity.kneel_s")
	span *= clampf(home.room.dazes(f),0.0,1.0)
	if span<0.055 or not RuneTrap.claim_control(f,span):
		return
	var id := f.get_instance_id()
	if running:
		var v: Vector3 = f.torso.linear_velocity.slide(UP)
		q.p.apply_central_impulse(-v.limit_length(float(cfg.trip_mps))*q.p.mass)
		if f.slow_timer<=0.0:
			f.slow(span,float(cfg.trip_pace))
		note("stumbled",id)
		return
	q["id"] = id
	q["born"] = age
	q["end"] = age+span
	q["until"] = RuneTrap.clock()+span
	if not RuneTrap._status.has(id):
		RuneTrap._status[id] = {}
	RuneTrap._status[id]["rooted"] = q.until
	f.set_meta(HOLD,self)
	knees[id] = q
	note("knelt",id)
	cue("root_snap",q.at)


func knee_depth(f: Fighter) -> float:
	if retired or not is_instance_valid(f) or not knees.has(f.get_instance_id()):
		return 0.0
	var q: Dictionary = knees[f.get_instance_id()]
	return smoothstep(0.0,float(cfg.lower_s),age-float(q.born))*smoothstep(0.0,float(cfg.rise_s),float(q.end)-age)


func _off(q: Dictionary) -> void:
	knees.erase(q.id)
	if RuneTrap._status.has(q.id) and RuneTrap._status[q.id].get("rooted")==q.until:
		RuneTrap._status[q.id].erase("rooted")
	if is_instance_valid(q.f) and q.f.has_meta(HOLD) and q.f.get_meta(HOLD)==self:
		q.f.remove_meta(HOLD)
	note("released",q.id)


func advance(dt: float) -> void:
	super(dt)
	for q: Dictionary in knees.values():
		if age>=q.end or not _clear(q.f) or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.missing or q.p.severed or q.p.stone or q.p.freeze:
			_off(q)
			continue
		var foot: Vector3 = ground(q.at,0.33)
		if not foot.is_finite() or absf(foot.y-q.at.y)>0.15 or q.p.global_position.distance_to(q.at)>float(cfg.snap_m) or not sees(foot+UP*0.13,q.p.global_position) or not RuneTrap.has_status(q.f,"rooted") or not q.f.has_meta(HOLD) or q.f.get_meta(HOLD)!=self:
			_off(q)
			continue
		var depth := knee_depth(q.f)
		var p: VoxelPart = q.p
		var force := float(cfg.weight_a)*depth*sqrt(spec.power*Tuning.f("combo.payload_share"))
		var upright := clampf(1.0+p.linear_velocity.y/2.15,0.0,1.0)
		p.apply_central_impulse(Vector3.DOWN*p.mass*dt*force*upright)
		if q.f is Creature:
			q.f.stagger = maxf(q.f.stagger,minf(0.06,dt*1.34))
			continue
		# Raising a casting forearm adds weight to the lifted limb.
		# The look vector and aim events are untouched.
		for hand: String in ["L","R"]:
			var fore: VoxelPart = q.f.arm[hand].fore
			if not is_instance_valid(fore) or fore.severed or fore.missing or fore.freeze:
				continue
			var d: Vector3 = fore.global_position-q.f.torso.global_position
			if d.y>0.0 and atan2(d.y,d.slide(UP).length())>deg_to_rad(Tuning.f("combo.nature_gravity.aim_deg")):
				fore.apply_central_impulse(Vector3.DOWN*fore.mass*dt*force*0.16)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	if why!="lift":
		super(a,b,r,why)
	for q: Dictionary in knees.values():
		if not is_instance_valid(q.p):
			continue
		var point: Vector3 = q.p.global_position
		var near_ := a if a==b else Geometry3D.get_closest_point_to_segment(point,a,b)
		if near_.distance_to(point)<r+0.28 and sees(near_,point):
			_off(q)
			note(why,point)


func felt(school: String,at: Vector3,r: float,energy: float,_from: Vector3) -> void:
	if not retired and energy>0.0 and school=="levitation":
		_sever(at,at,r,"lift")


func moving() -> bool:
	return super() or not knees.is_empty()


func release_all() -> void:
	for q: Dictionary in knees.values():
		_off(q)
	if is_instance_valid(braces) and braces.pushed.is_connected(_brace):
		braces.pushed.disconnect(_brace)
	super()


func paint(out: Array) -> void:
	BlossomArt.bloom(self,out,_bloom_contacts,0,Color("669341"),Color("d2f7a0"))
	super(out)
	var t := 0.0 if quiet else age
	for q: Dictionary in knees.values():
		if not is_instance_valid(q.p):
			continue
		var centre: Vector3 = q.p.global_position
		for i in 4:
			var side := Vector3.RIGHT.rotated(UP,TAU*i/4.0)
			var high := centre+side*0.16+UP*0.09
			var low: Vector3 = q.at+side*0.49+UP*0.06
			var elbow := low.lerp(high,0.53)+side.cross(UP)*0.17
			Ink.line(out,low,elbow,0.082,Leaf.BARK[i])
			Ink.line(out,elbow,high,0.089,WEIGHT,0.47)
			var u := fposmod(t*2.72+i*0.251,1.0)
			out.append(VoxelShape.cube(high.lerp(elbow,u),0.092,PEAR,1.09))


# Each living root folds towards the shin. A descending weight
# marks the catch point, leaving the space overhead visible.
func _paint_posts(out: Array) -> void:
	if spec.form!="wall":
		super(out)
		return
	var side := flat_aim().cross(UP)
	var beat := 0.0 if quiet else 0.046*sin(age*6.0)
	for foot: Vector3 in posts:
		var knot := foot+UP*(0.34+beat)
		for k: float in [-1.0,1.0]:
			var heel := foot+side*(k*0.42)+UP*0.07
			var hinge := heel+UP*0.44-side*(k*0.11)
			Ink.line(out,heel,hinge,0.112,Leaf.BARK[2])
			Ink.line(out,hinge,knot,0.091,WEIGHT,0.76)
			Ink.line(out,hinge,hinge+side*(0.13*k)+UP*0.13,0.076,Leaf.LEAVES[2])
		out.append(VoxelShape.cube(knot,0.156,PEAR,0.93))
