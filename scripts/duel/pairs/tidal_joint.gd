extends "res://scripts/duel/pairs/relay_light.gd"
## A brief differential impulse across one real joint. Attack and
## counter read that elbow or knee, never the owner’s other hand.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbe0")
const DARK := Color("321645")
const LILAC := Color("bf9aff")
const ELBOW := &"ord_tide_elbow"
const KNEE := &"ord_tide_knee"
const GRIP := &"ord_tide_grip"
var reply := {}
var joints := {}
var entries := {}
var _pending_joints: Array[Dictionary] = []
var watch := {}
var quiet := false


const FacetTrace := preload("res://scripts/duel/pairs/gold_inlay.gd")
var _facet_contacts := []


func _facet_strike(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	FacetTrace.inlay_contact(h,f,p,res,self,_facet_contacts)


func start() -> void:
	if DisplayServer.get_name()!="headless" and not has_meta(&"rolled_receipt") and is_instance_valid(court.hits):
		court.hits.landed.connect(_facet_strike)
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(_received)
	super()


func release_look() -> Dictionary:
	return {"chunks":[LILAC,WHITE],"sparks":[WHITE],"light":LILAC,"n":14}


func _light_target(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func imbue() -> void:
	super()
	if not source is Creature and is_instance_valid(ev.caster) and is_instance_valid(ev.caster.held_wand()):
		source.set_meta(GRIP,self)
		watch = {"wand":ev.caster.held_wand(),"side":ev.caster.wand_side()}


func keeps(w: Wizard,wand: Weapon,side: String) -> bool:
	return not retired and coat>0.0 and is_instance_valid(w) and w.f==source and w==ev.caster and not watch.is_empty() and watch.wand==wand and watch.side==side and w.held_wand()==wand


func _unbrace() -> void:
	if is_instance_valid(source) and source.has_meta(GRIP) and source.get_meta(GRIP)==self:
		source.remove_meta(GRIP)
	watch.clear()


func _choose(f: Fighter,at: Vector3,hit: VoxelPart) -> Dictionary:
	if f is Creature:
		return {"p":hit,"above":f.torso,"kind":"beast","side":""}
	var best := {}
	var distance := INF
	for side: String in ["R","L"]:
		for kind: String in ["arm","leg"]:
			if kind=="arm" and spec.form in ["rune","nova"]:
				continue
			if kind=="arm" and not f.arm.has(side):
				continue
			var p: VoxelPart = f.arm[side].fore if kind=="arm" else f.by_name.get("shin"+side)
			var above: VoxelPart = f.arm[side].upper if kind=="arm" else f.by_name.get("thigh"+side)
			if not is_instance_valid(p) or not is_instance_valid(above) or p.missing or p.severed or above.missing or above.severed or p.fractured or above.fractured or p.fighter!=f or above.fighter!=f:
				continue
			var joint := p.global_position.lerp(above.global_position,0.5)
			var gap := joint.distance_to(at) if hit!=p and hit!=above else 0.0
			if gap<distance and sees(at,joint):
				distance = gap
				best = {"p":p,"above":above,"kind":kind,"side":side}
	return best


func focus(hit: Dictionary,at: Vector3,dir: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not _light_target(f) or not is_instance_valid(p) or p.fighter!=f or struck.has(f.get_instance_id()):
		return
	var h := skin_hit(f,p,dir,float(cfg.hit_k)*k,LILAC)
	if h==null:
		return
	h.heat = 0.2
	var id := f.get_instance_id()
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)
	var q := _choose(f,at,p)
	if q.is_empty():
		return
	q.merge({"f":f,"id":id,"trigger":p,"at":at,"d":dir,"k":k,"expire":age+float(cfg.rest_s)})
	if f is Creature:
		if not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0:
			_take(q)
	else:
		entries[h] = q


func _received(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not entries.has(h):
		return
	var q: Dictionary = entries[h]
	entries.erase(h)
	if res.get("cocoon",false) or res.get("stopped",false) or res.get("deflected",false):
		return
	if q.f!=f or p!=q.trigger or not is_instance_valid(p) or p.severed or p.missing or res.is_empty() or res.get("clot",false) or res.get("stone",false) or res.get("blocked",false):
		return
	# HitQueue still holds the burn while emitting landed. Submitting a
	# same-limb bruise here merges it into that already applied contact.
	_pending_joints.append(q)


func _clear(q: Dictionary) -> bool:
	if retired or not is_instance_valid(q.f) or not is_instance_valid(q.p) or not is_instance_valid(q.above) or not Garden.still_opposed(source,q.f):
		return false
	if not q.f.alive or q.p.missing or q.p.severed or q.above.missing or q.above.severed or q.p.fighter!=q.f or q.above.fighter!=q.f or is_instance_valid(q.f.grabbed_by):
		return false
	if not q.f is Creature and (q.p.freeze or q.above.freeze or q.p.stone or q.above.stone or q.p.fractured or q.above.fractured):
		return false
	if q.f.has_meta(&"floor_door_cast") or not home.can_hit(q.f):
		return false
	return q.f.state not in ["down","rising"] and not Knockback.guarded(q.f)


func _joint(q: Dictionary) -> Vector3:
	return q.p.global_position.lerp(q.above.global_position,0.5)


func _braced(q: Dictionary) -> bool:
	var p: VoxelPart = q.p
	var reach: float = float(cfg.brace_m)*q.f.S
	var ahead: Vector3 = q.d.slide(UP).normalized()
	if ahead.is_zero_approx():
		ahead = flat_aim()
	var side := ahead.cross(UP)
	for d: Vector3 in [side,-side,ahead]:
		if not d.is_zero_approx() and not sees(p.global_position,p.global_position+d*reach):
			return true
	if q.kind=="leg" and q.f.feet.has(q.side) and q.f.feet[q.side]!=null and q.f.feet[q.side].swing and q.f.kneeling:
		return true
	return false


func _take(q: Dictionary) -> void:
	if not _clear(q) or joints.has(q.id) or q.p.has_meta(ELBOW) or q.f.has_meta(KNEE) or Tuning.i("combo.zone_control_hits")<1:
		return
	if _braced(q):
		note("braced",q.p)
		return
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	var span := minf(Tuning.f("combo.tidal.duration_s"),Tuning.f("rune.control_max_s"))*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span<=0.05 or not RuneTrap.claim_control(f,span):
		return
	q["born"] = age
	q["end"] = age+span
	joints[q.id] = q
	if q.kind=="arm":
		p.set_meta(ELBOW,self)
	elif q.kind=="leg":
		f.set_meta(KNEE,self)
	elif f is Creature:
		f.stagger = maxf(f.stagger,minf(span,0.22))
	var at := _joint(q)
	var impulse := (Vector3.DOWN+flat_aim().cross(UP)*(0.34 if q.side=="L" else -0.34)).normalized()
	var scale := Tuning.f("combo.payload_share")*clampf(sqrt(spec.power*float(q.k)),0.42,1.0)
	var j := minf(p.mass,float(q.above.mass))*float(cfg.tug_mps)*scale
	if not p.freeze and not q.above.freeze and p!=q.above:
		p.apply_central_impulse(impulse*j)
		q.above.apply_central_impulse(-impulse*j)
	var bruise := blow(f,p,at,impulse,budget*float(cfg.bruise_k)*scale,"gravity","blunt")
	if bruise!=null:
		bruise.set_meta(&"bone_safe",true)
		bruise.set_meta(&"school_trial",true)
		eats(bruise,float(cfg.bruise_m)*scale)
		note("joint_hit",q.id)
	note("joint",p)
	note("kind",q.kind)
	cue("bubble_pop",at)
	splash(at,UP,9,1.83,0.044,[LILAC,DARK,WHITE],0.48)


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==source or not f.alive or not is_instance_valid(f.torso) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not sees(trap.at+UP*0.14,f.torso.global_position):
			continue
		if not _light_target(f):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	return null


func lamp_light(f: Fighter,_dt: float) -> void:
	if age>=_optic_next and _light_target(f) and not struck.has(f.get_instance_id()):
		_optic_next = age+float(cfg.beat_s)
		relay(f,lamp,false)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var owner_f: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(owner_f,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for item: Array in near(reply.at,float(cfg.coat_m)):
		var f: Fighter = item[0]
		if coat_from(f,reply) and _light_target(f):
			relay(f,reply.at,false)
			break
	reply.clear()


func _release(id: int) -> void:
	var q: Dictionary = joints[id]
	joints.erase(id)
	if is_instance_valid(q.f) and q.f.has_meta(KNEE) and q.f.get_meta(KNEE)==self:
		q.f.remove_meta(KNEE)
	if is_instance_valid(q.p) and q.p.has_meta(ELBOW) and q.p.get_meta(ELBOW)==self:
		q.p.remove_meta(ELBOW)
	note("freed",id)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="levitation":
		return
	for id: int in joints.keys():
		var q: Dictionary = joints[id]
		if not _clear(q) or (_joint(q).distance_to(at)<=r+0.23 and sees(at,_joint(q))):
			_release(id)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	# Resolve the accepted contact once, on the next physics update.
	# Recheck the original receiver, not another nearby limb or wizard.
	for pending: Dictionary in _pending_joints:
		if not is_instance_valid(pending.trigger) or not is_instance_valid(pending.f):
			continue
		var trigger: VoxelPart = pending.trigger
		if trigger.fighter==pending.f and not trigger.severed and not trigger.missing:
			_take(pending)
	_pending_joints.clear()
	_answer()
	if coat<=0.0 and not watch.is_empty():
		_unbrace()
	for h: HitEvent in entries.keys():
		if age>=float(entries[h].expire):
			entries.erase(h)
	for id: int in joints.keys():
		var q: Dictionary = joints[id]
		if age>=float(q.end) or not _clear(q) or _braced(q):
			_release(id)


func busy() -> bool:
	return super() or not entries.is_empty() or not _pending_joints.is_empty() or not reply.is_empty() or not joints.is_empty()


func retire() -> void:
	_unbrace()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_received):
		court.hits.landed.disconnect(_received)
	for id: int in joints.keys():
		_release(id)
	entries.clear()
	_pending_joints.clear()
	reply.clear()
	super()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	FacetTrace.facets(self,out,_facet_contacts,4,Color("987fd9"),Color("ebfbff"))
	paint_light(out,LILAC)
	for q: Dictionary in joints.values():
		if not _clear(q):
			continue
		var a := _joint(q)
		var fade := clampf((float(q.end)-age)*6.0,0.0,1.0)
		var phase := 0.0 if quiet else age*5.64
		for i in 6:
			var d := flat_aim().cross(UP).rotated(flat_aim(),TAU*i/6.0+phase)
			var tip := a+d*(0.25-0.07*fade)
			Ink.line(out,tip,tip.lerp(a,0.62)+UP*0.067,0.043,LILAC,0.72)
			Ink.line(out,tip.lerp(a,0.62)+UP*0.067,a,0.047,DARK,0.32)
		out.append(VoxelShape.cube(a,0.123,DARK,0.21))
		Ink.line(out,q.p.global_position,a,0.043,WHITE,0.84)
		Ink.line(out,q.above.global_position,a,0.043,LILAC,0.69)

	var sites := posts.duplicate()
	if not trap.is_empty():
		sites.append(trap.at+UP*0.094)
	if lamp.is_finite():
		sites.append(lamp)
	if halo.is_finite():
		sites.append(halo)
	if coat>0.0 and is_instance_valid(ev.caster):
		sites.append(ev.caster.tip())
	for a: Vector3 in sites:
		var height := 1.71 if not posts.is_empty() else 0.15
		for j in 5:
			var d := flat_aim().rotated(UP,TAU*j/5.0)
			var r := float(trap.r) if not trap.is_empty() else 0.32
			var edge := a+d*r
			var elbow := a+d*0.087+UP*height*0.61
			Ink.line(out,edge,elbow,0.055,LILAC,0.71)
			Ink.line(out,elbow,a+UP*height,0.052,WHITE,1.2)
			out.append(VoxelShape.cube(elbow,0.113,DARK,0.39))
