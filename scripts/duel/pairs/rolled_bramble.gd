extends "res://scripts/duel/pairs/root_gate.gd"
## The one legitimate Nature double in the floor lottery. This is
## internal to the draw and has no standalone book or pair address.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const ROSE := Color("fd7494")
var mats := []
var soles := {}
var cuts := {}
var last_trail := Vector3.INF
var next_at := 0.0
var spreading := Vector3.INF
var bloom := 0.0


func valid(f: Fighter) -> bool:
	return super(f) and Garden.opponent(self,f)


func start() -> void:
	if get_meta(&"rolled_receipt","")!="chaos+nature" or not ev.has_meta(&"ord_floor_draw"):
		retire()
		return
	court.hits.landed.connect(_land_step)
	super()


func _mat(at: Vector3,r: float) -> void:
	if not at.is_finite() or mats.size()>=int(cfg.cap_n):
		return
	for q: Dictionary in mats:
		if at.distance_to(q.at)<0.39:
			return
	mats.append({"at":at,"r":r,"born":age,"end":age+float(cfg.patch_s)})
	note("bed",at)


func nova() -> void:
	var a := feet_point()
	for i in 9:
		var b := ground(a+flat_aim().rotated(UP,TAU*i/9.0)*float(cfg.ring_m)*0.68+UP*0.17,0.7)
		if b.is_finite() and sees(a+UP*0.17,b+UP*0.17):
			_mat(b,1.06)
	_race(a,ev.lock_point,0.81,false)


func raise() -> void:
	spreading = spot_ahead()
	bloom = age
	_mat(spreading,0.86)


func wall() -> void:
	super()
	for a: Vector3 in posts:
		_mat(a,1.07)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		_thrust(f,p,flat_aim(),k)
	elif spec.form=="beam":
		_race(feet_point(),p.global_position,k,false)
	else:
		super(f,p,from,k)


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var at: Vector3 = q.road[-1]
	if spec.form=="beam":
		for i in range(0,q.road.size(),5):
			_mat(q.road[i],0.81)
	_mat(at,float(cfg.burst_m) if q.full else float(cfg.tip_m))
	for f: Fighter in others():
		if not valid(f) or struck.has(f.get_instance_id()) or flat_gap(f,at)>float(cfg.burst_m if q.full else cfg.tip_m):
			continue
		var p := _shin(f,at)
		if p!=null and sees(at+UP*0.16,p.global_position) and not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)


func _tread(f: Fighter,q: Dictionary) -> void:
	if f.in_air() or flat_gap(f,q.at)>q.r or age<float(q.born)+0.103:
		return
	var p := _shin(f,q.at)
	if not is_instance_valid(p) or not sees(q.at+UP*0.12,p.global_position):
		return
	var id := f.get_instance_id()
	var a := f.torso.global_position
	if not soles.has(id):
		soles[id] = {"at":a,"due":age+0.044,"held":false}
		return
	var foot: Dictionary = soles[id]
	if age<float(foot.due) or (a-foot.at).slide(UP).length()<float(cfg.tread_m):
		return
	foot.at = a
	foot.due = age+float(cfg.step_s)
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := blow(f,p,p.global_position,UP,budget*float(cfg.cut_k),"nature","cut")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"depth_k",0.14)
	eats(h,0.022)
	cuts[h] = {"f":f,"p":p,"before":before,"foot":foot,"patch":q,"end":age+0.21}


func _land_step(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if not cuts.has(h):
		return
	var q: Dictionary = cuts[h]
	cuts.erase(h)
	if q.f!=f or q.p!=p or result.is_empty() or result.get("blocked",false) or result.get("clot",false) or result.get("cocoon",false) or result.get("stone",false) or result.get("stopped",false):
		return
	_confirm_step(h,q)


func _confirm_step(h: HitEvent,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if retired or age>=q.end or not Garden.opponent(self,f) or h.caster_id!=source.slot or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.stone or p.freeze:
		return
	if f is Creature and (f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	note("step",p)
	var foot: Dictionary = q.foot
	if f.in_air() or q.patch not in mats or age>=q.patch.end or flat_gap(f,q.patch.at)>q.patch.r or not sees(q.patch.at+UP*0.12,p.global_position):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	if foot.held or Knockback.guarded(f) or Tuning.i("combo.zone_control_hits")<1:
		return
	var span := float(cfg.snag_s)*clampf(float(home.room.dazes(f)),0.0,1.0)
	if span>0.055 and RuneTrap.claim_control(f,span):
		foot.held = true
		if f is Creature:
			f.stagger = maxf(f.stagger,minf(0.19,span))
		else:
			f.slow(span,float(cfg.hold_k))
		note("hooked",p)


func advance(dt: float) -> void:
	for h: HitEvent in cuts.keys():
		var q: Dictionary = cuts[h]
		if age>=q.end or not is_instance_valid(q.f):
			cuts.erase(h)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<int(q.before):
			cuts.erase(h)
			_confirm_step(h,q)
	for q: Dictionary in races.duplicate():
		_run(q,dt)
	if age<next_at:
		return
	next_at = age+float(cfg.read_s)
	if spreading.is_finite() and age-bloom<float(cfg.spread_s):
		var radius := 0.87+1.83*(age-bloom)/float(cfg.spread_s)
		var b := ground(spreading+flat_aim().rotated(UP,age*8.1)*radius+UP*0.16,0.62)
		if b.is_finite() and sees(spreading+UP*0.17,b+UP*0.17):
			_mat(b,0.78)
	if coat>0.0 and not source.in_air():
		var a := feet_point()
		if not last_trail.is_finite() or a.distance_to(last_trail)>0.61:
			_mat(a,0.68)
			last_trail = a
	for q: Dictionary in mats.duplicate():
		if age>=q.end:
			mats.erase(q)
			continue
		for f: Fighter in others():
			if valid(f):
				_tread(f,q)


func flame(at: Vector3,r: float) -> void:
	super(at,r)
	if spreading.is_finite() and spreading.distance_to(at)<=r+0.57:
		spreading = Vector3.INF
	# One flame races across the contiguous mat only. A stone divide
	# or a gap breaks the run. Removing before enqueue bounds it by cap_n.
	var front := [{"at":at+UP*0.068,"r":r}]
	while not front.is_empty():
		var flame_tip: Dictionary = front.pop_back()
		for q: Dictionary in mats.duplicate():
			var tip: Vector3 = q.at+UP*0.068
			if tip.distance_to(flame_tip.at)>float(flame_tip.r)+float(q.r) or not sees(flame_tip.at,tip):
				continue
			mats.erase(q)
			front.append({"at":tip,"r":q.r})
			if spreading.is_finite() and q.at.distance_to(spreading)<float(q.r)+0.57:
				spreading = Vector3.INF
			note("burnt",q.at)


func moving() -> bool:
	return not races.is_empty() or not mats.is_empty()


func release_all() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_land_step):
		court.hits.landed.disconnect(_land_step)
	cuts.clear()
	super()
	mats.clear()
	soles.clear()
	spreading = Vector3.INF


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in mats:
		var u := clampf((age-float(q.born))*6.67,0.0,1.0)
		for i in 6:
			var d := flat_aim().rotated(UP,TAU*i/6.0)
			var a: Vector3 = q.at+UP*0.071
			var elbow: Vector3 = a+d*q.r*0.49+d.cross(UP)*0.15
			var t: Vector3 = a+d*q.r
			Ink.line(out,a,elbow,0.079,Leaf.BARK[i%4])
			Ink.line(out,elbow,t,0.071,Leaf.LEAVES[i%4])
			Ink.line(out,elbow,elbow+UP*0.211*u-d*0.043,0.046,ROSE,0.53)
