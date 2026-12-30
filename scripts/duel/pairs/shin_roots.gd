extends "res://scripts/duel/pairs/root_gate.gd"
## The root must run over actual, joined ground. Its only secondary
## contact belongs to the delivered event and original live shin.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
var pending := {}


func start() -> void:
	court.hits.landed.connect(_reached)
	super()


func valid(f: Fighter) -> bool:
	return Garden.opponent(self,f) and super(f)


func raise() -> void:
	var a := feet_point()
	_race(a,ev.lock_point,0.78,true)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	if spec.form=="imbue":
		var point := ground(p.global_position)
		var foot := _shin(f,point) if point.is_finite() else null
		_thrust(f,foot if is_instance_valid(foot) else p,flat_aim(),k)
	elif spec.form=="beam":
		_race(feet_point(),p.global_position,k,false)
	else:
		super(f,p,from,k)


func _lift(q: Dictionary) -> void:
	races.erase(q)
	var a: Vector3 = q.road[-1]
	if spec.form=="raise" and posts.is_empty():
		posts.append(a)
		next_post = age+float(cfg.arm_s)
	for f: Fighter in others():
		if q.restrict!=0 and f.get_instance_id()!=int(q.restrict):
			continue
		if struck.has(f.get_instance_id()) or flat_gap(f,a)>float(cfg.burst_m if q.full else cfg.tip_m):
			continue
		var p := _shin(f,a)
		if p!=null and sees(a+UP*0.16,p.global_position) and not warded(f,q.d,p.global_position,"nature"):
			_thrust(f,p,q.d,q.k)


func _thrust(f: Fighter,p: VoxelPart,d: Vector3,k: float) -> void:
	if not valid(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	var at := ground(p.global_position)
	if not at.is_finite() or not sees(at+UP*0.11,p.global_position):
		return
	var way := (d+UP*0.37).normalized()
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var speed := f.torso.linear_velocity.slide(UP).length()
	var h := blow(f,p,p.global_position,way,budget*float(cfg.body_k)*k,"nature")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.bruise_m)*k)
	var q := {"f":f,"p":p,"at":at,"lp":p.to_local(h.point),"way":way,"k":k,"before":before,"speed":speed,"until":age+0.21}
	record(q)
	pending[h.get_instance_id()] = q
	note("thorn",p)
	_tell(f,way,float(cfg.lift_mps)*k/maxf(0.1,Tuning.f("knockback.gain_hit")))


func record(_q: Dictionary) -> void: pass
func bind_root(_q: Dictionary) -> void: pass


func _reached(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	var id := h.get_instance_id()
	if not pending.has(id):
		return
	var q: Dictionary = pending[id]
	pending.erase(id)
	if retired or age>=float(q.until) or not valid(f) or h.caster_id!=source.slot or q.f!=f or q.p!=p or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed or p.stone or p.freeze:
		return
	if result.is_empty() or result.get("blocked",false) or result.get("clot",false) or result.get("cocoon",false) or result.get("stopped",false):
		return
	# A creature can return a populated but zero-loss result. A paid
	# attempt is not enough to bind it or change an old limb.
	if f is Creature and (f.visual.cell_count()>=int(q.before) or (trial_id>0 and f.last_spell_id!=trial_id)):
		return
	bind_root(q)


func advance(dt: float) -> void:
	super(dt)
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		if retired or age>=q.until or not valid(q.f) or not is_instance_valid(q.p) or q.p.fighter!=q.f or q.p.missing or q.p.severed or q.p.stone or q.p.freeze:
			pending.erase(id)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<int(q.before):
			pending.erase(id)
			bind_root(q)


func _sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for q: Dictionary in races.duplicate():
		for j in range(1,q.road.size()):
			var nearest := Geometry3D.get_closest_points_between_segments(a,b,q.road[j-1]+UP*0.057,q.road[j]+UP*0.057)
			if nearest[0].distance_to(nearest[1])<=r+0.078 and sees(nearest[0],nearest[1]):
				races.erase(q)
				note(why,nearest[1])
				break


func moving() -> bool:
	return super() or not pending.is_empty()


func release_all() -> void:
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_reached):
		court.hits.landed.disconnect(_reached)
	pending.clear()
	super()
