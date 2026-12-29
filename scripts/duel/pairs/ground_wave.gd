extends "res://scripts/duel/pairs/fire_front.gd"
## Pressure and the stone jolt travel independently. A body takes the
## first real arrival once. A Ward or a gust only stops the airborne path.
const Line := preload("res://scripts/duel/pairs/fault_line.gd")
var tracks := []
var debris := {}


func start() -> void:
	hot_voice = false
	super()


func release_look() -> Dictionary:
	return {"chunks":[Line.CLAY,Line.DARK],"sparks":[MINT,SKY],"light":SKY,"n":12}


func _feed(_q: Dictionary,_old: float,_now: float) -> void: pass
func water(_a: Vector3,_r: float) -> void: pass
func arcane(_a: Vector3,_r: float) -> void: pass


func _inside(at: Vector3,r: float) -> bool:
	# A widening wave is a shell. Empty space and stone cover both
	# matter when deciding whether the other player's gust connected.
	for q: Dictionary in fronts:
		var target: Vector3 = q.at
		if q.ring:
			var d := (at-target).slide(UP).normalized()
			if d.is_zero_approx():
				d = q.dir
			target += d*float(q.radius)
		var width := 0.34 if q.ring else float(q.r)
		if at.distance_to(target)<=r+width and sees(at,target):
			return true
	if not trap.is_empty() and at.distance_to(trap.at)<r+float(trap.r) and sees(at,trap.at+UP*0.16):
		return true
	if coat>0.0 and is_instance_valid(source) and at.distance_to(source.torso.global_position)<=r+0.63 and sees(at,source.torso.global_position):
		return true
	if not jet.is_empty():
		var near_ := Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to)
		if at.distance_to(near_)<=r+0.31 and sees(at,near_):
			return true
	for q: Dictionary in sites:
		var point: Vector3 = q.at+UP*0.54
		if at.distance_to(point)<=r+float(q.r) and sees(at,point):
			return true
	return false


func _floor(a: Vector3,d: Vector3,reach: float,k: float,ring: bool,only := 0) -> void:
	if tracks.size()>=4:
		return
	var base := Line.foot(self,a)
	if not base.is_finite():
		note("insulated")
		return
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	tracks.append({"a":base,"d":flat,"r":reach,"k":k,"w":float(cfg.front_m),"ring":ring,"now":0.0,"seen":{},"only":only,"next":age})
	note("stone",base)


func _wave(a: Vector3,d: Vector3,reach: float,k: float,ring := false,seed := false) -> void:
	if retired or muted:
		return
	var n := fronts.size()
	super(a,d,reach,k,ring,seed)
	if fronts.size()>n and not seed:
		_floor(a,d,reach,k,ring)


func place(at: Vector3,radius: float,k: float,single := 0,along := Vector3.ZERO) -> void:
	super(at,radius,k,single,along)
	if spec.form=="imbue":
		_floor(feet_point(),flat_aim(),float(cfg.coat_m),k,true,single)


func _ring(q: Dictionary) -> void:
	var a: Vector3 = q.at+UP*0.78
	if spec.form=="raise":
		_wave(a,flat_aim(),float(q.r),float(q.k),true)
		_booming(a,float(q.r))
		return
	for f: Fighter in others():
		if not _allowed(f,0) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
			continue
		_wave(a,flat_aim(),float(q.r),float(q.k),true)
		q.beat = age+0.41
		break


func _allowed(f: Fighter,single: int) -> bool:
	if retired or not is_instance_valid(f) or not home.can_hit(f) or f==source or not f.alive or not is_instance_valid(f.torso):
		return false
	if single!=0 and f.get_instance_id()!=single:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _stumble(f: Fighter,k: float) -> void:
	var id := f.get_instance_id()
	if controlled.has(id) or Knockback.guarded(f) or is_instance_valid(f.grabbed_by):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return
	var span := float(cfg.stagger_s)*k*clampf(home.room.dazes(f),0.0,1.0)
	if span>0.04 and RuneTrap.claim_control(f,span):
		f.stagger = maxf(f.stagger,span)
		controlled[id] = true
		note("staggered",id)


func _jolt(f: Fighter,q: Dictionary,at: Vector3) -> void:
	var id := f.get_instance_id()
	if struck.has(id):
		return
	var p := Growth.lowest(f) if f is Creature else leg(f)
	if not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	var d: Vector3 = (at-q.a).slide(UP).normalized()
	if d.is_zero_approx():
		d = q.d
	var way := (d+UP*0.17).normalized()
	var weight := float(q.k)*Tuning.f("combo.payload_share")
	var h := blow(f,p,p.global_position,way,budget*float(cfg.hit_k)*weight,"earth")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(weight))
	var look := {"kind":"plaster","colors":[Line.OCHRE,MINT,SKY],"emit":0.63,"fill":0.18,"climb_s":0.12,"burn_s":0.14,"linger_s":0.33}
	pay_off(f,way,float(cfg.push_mps)*weight/maxf(Tuning.f("knockback.gain_hit"),0.1),look,"earth")
	_stumble(f,float(q.k))
	cue("impact_earth",at)
	note("jolt",id)
	note("pressure",id)
	if spec.form=="imbue":
		note("returned",id)


func _stones(q: Dictionary,old: float) -> void:
	var a: Vector3 = q.a
	var d: Vector3 = q.d
	for f: Fighter in others():
		if not _allowed(f,q.only):
			continue
		var id := f.get_instance_id()
		if q.seen.has(id) or struck.has(id):
			continue
		var offset := (f.torso.global_position-a).slide(UP)
		var gap := flat_gap(f,a) if q.ring else offset.dot(d)
		if gap<old-0.28 or gap>float(q.now)+0.18 or (not q.ring and offset.slide(d).length()>float(q.w)):
			continue
		q.seen[id] = true
		var at := Line.standing(self,f)
		if not at.is_finite() or not Line.linked(self,a,at,Tuning.i("combo.ground_wave.walls"),float(cfg.wall_depth_m)):
			continue
		_jolt(f,q,at)


func _advance_waves(dt: float,read: bool) -> void:
	super(dt,read)
	for q: Dictionary in tracks.duplicate():
		var old := float(q.now)
		q.now = minf(float(q.r),old+dt*float(cfg.floor_mps))
		_stones(q,old)
		if q.now>=q.r or age>=float(q.next):
			q.next = age+0.067
			Line.loose(self,q.a,maxf(0.0,old-1.09),q.now,Vector3.ZERO if q.ring else q.d,q.w,debris)
		if q.now>=q.r:
			tracks.erase(q)


func active() -> bool:
	return super() or not tracks.is_empty()


func retire() -> void:
	tracks.clear()
	super()


func _flame(out: Array,at: Vector3,k: float,t: float,seed: int) -> void:
	var side := flat_aim().cross(UP)
	for j in 5:
		var a := at+UP*(j+0.5)*k*0.195
		out.append(VoxelShape.cube(a,0.19*k,Line.CLAY if j%2 else Line.OCHRE,0.0))
		var rim := a-flat_aim()*k*0.105
		Ink.line(out,rim-side*0.082,rim+side*0.085,0.039,SKY if (j+seed)%2 else MINT,0.88+0.16*sin(t*7.13+j))


func _details(out: Array,t: float) -> void:
	super(out,t)
	for q: Dictionary in tracks:
		Line.track(out,q,t,q.ring)


func glows() -> Array:
	var lamps := []
	for q: Dictionary in tracks:
		var pt: Vector3 = q.a+q.d*float(q.now)
		lamps.append({"at":pt+UP*0.23,"e":0.88,"r":1.61,"c":SKY})
		if lamps.size()>=2:
			break
	return lamps
