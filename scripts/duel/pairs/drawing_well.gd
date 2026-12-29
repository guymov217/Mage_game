extends "res://scripts/duel/pairs/cast_lens.gd"
## A moving radius, not a blast. Each body is won by one sink per step.
## A caster can be pulled in but never earns damage for hitting themselves.
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const Roof := preload("res://scripts/duel/pairs/press_lift.gd")
const INK := [Color("251334"),Color("ab76ff"),Color("ffbd43"),Color("ffe9bb")]
var lease := {}
var spared := {}
var rubble := []
var grazed := {}
var study_at := 0.0
var from_field := {}
var accepted_sinks := {}


func burst() -> void:
	_point(feet_point(),float(cfg.burst_m)*0.56,0.86)


func imbue() -> void:
	super()
	_point(feet_point(),float(cfg.coat_m)*0.66,0.51)


func _lane(dt: float) -> void:
	super(dt)
	if jet.is_empty() or told.has("lane"):
		return
	var end := ground(jet.to-jet.dir*0.08)
	var foot := ground(jet.from)
	if end.is_finite() and foot.is_finite():
		_point(foot,float(cfg.well_m)*0.56,0.64)
		if not marks.is_empty():
			marks.back()["target"]=end
			note("lane",end)


func rider(f: Fighter, _p: VoxelPart, face: Vector3, d: Vector3, k: float) -> void:
	var id := f.get_instance_id()
	accepted_sinks[id] = true
	if spec.form=="bolt" and not from_field.has(id):
		var a := face-d*0.39
		_point(ground(a if sees(face,a) else face),float(cfg.well_m),load_k(k))


func on_surface(hit: Dictionary, k: float) -> void:
	if spec.form=="bolt":
		_point(ground(hit.at+hit.normal*0.11),float(cfg.well_m),load_k(k))


func _open(q: Dictionary) -> void:
	q.t=age
	q["end"]=age+float(cfg.well_s)
	q["aura"]=spec.form=="imbue" and q.single==0
	q["peak"]=float(q.r)
	q["target"]=q.get("target",q.at)
	fields.append(q)
	_stage(q)
	note("well",q.at)


func _stage(q: Dictionary) -> void:
	q["measure"]=ratio((age-float(q.t))/float(cfg.well_s))
	q.r=float(q.peak)*float(q.measure)
	q.radius=q.r
	if q.aura:
		q.at=feet_point()
		q.target=q.at


func refresh(q: Dictionary, _dt: float, _read: bool) -> void:
	if q.aura and coat<=0.0:
		finish(q)
	else:
		_stage(q)


func _foot(q: Dictionary, at: Vector3) -> Vector3:
	if q.at.is_equal_approx(q.target):
		return q.at
	return Geometry3D.get_closest_point_to_segment(at,q.at,q.target)


func _centre(at: Vector3, id: int, own: bool) -> Dictionary:
	var best := {}
	var distance := INF
	for q: Dictionary in fields:
		if q.single!=0 and int(q.single)!=id:
			continue
		var centre := _foot(q,at)
		var d := (at-centre).slide(UP).length()
		if d>float(q.r)+0.13 or d>=distance or absf(at.y-centre.y)>(3.28 if spec.form=="raise" else 2.14):
			continue
		if own and q.aura:
			continue
		if not sees(centre+UP*0.19,at):
			continue
		distance=d
		best={"at":centre,"q":q}
	return best


func _tug(f: Fighter, dt: float) -> void:
	var own := f==source
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or DuelDodge.passing(f) or (not own and not eligible(f)):
		return
	var id := f.get_instance_id()
	if spared.has(id):
		return
	var at := f.torso.global_position
	var sink := _centre(at,id,own)
	if sink.is_empty():
		return
	var q: Dictionary=sink.q
	var to: Vector3=(sink.at-at).slide(UP)
	var d := to.normalized() if to.length()>0.04 else flat_aim()
	if not own and not struck.has(id) and not q.aura:
		var p := brushes(f,sink.at,float(q.r)+1.26) if f is Creature else leg(f)
		if not is_instance_valid(p):
			p=f.torso
		level=q.measure
		from_field[id] = true
		var surface := p.to_global(p.to_local(sink.at).clamp(-p.half_ext,p.half_ext))
		if not _impact(f,p,surface,d,float(q.k),false):
			return
	elif q.aura and DuelWard.covers(f,-d):
		return
	# A queued damaging pulse is only a reservation. A rejected pulse
	# must not acquire a lasting pull. Self-risk and a pure coat remain.
	if not own and (f.untouchable or (not q.aura and not accepted_sinks.has(id))):
		return
	if not mobile(f) or f.in_air() or to.length()<0.12:
		return
	if not lease.has(id):
		var span := control(f,float(cfg.haul_s)*clampf(spec.power*Tuning.f("combo.payload_share"),0.42,1.0))
		if span<=0.0:
			return
		lease[id]={"f":f,"end":age+span}
	if age>=float(lease[id].end) or not sees(at,at+d*0.34):
		return
	var speed := minf(float(cfg.haul_mps),Tuning.f("combo.max_push"))*clampf(float(q.measure),0.5,1.0)
	var now := f.torso.linear_velocity.slide(UP)
	if now.dot(d)<speed and carry(f,now+d*(minf(speed,to.length()*4.5)-now.dot(d)),9.8,dt):
		var tag := "own_pull" if own else "pull"
		if not told.has(tag):
			note(tag,id)


func _rubble(dt: float) -> void:
	if age>=study_at:
		study_at=age+0.11
		rubble.clear()
		for item: Variant in Breakable.pieces:
			if not is_instance_valid(item) or not item is Breakable.Piece or not Loose.available(self,item):
				continue
			if not _centre(item.global_position+UP*0.17,0,false).is_empty():
				rubble.append(item)
				if rubble.size()>=int(cfg.loose_n):
					break
	for node: Variant in rubble:
		if not is_instance_valid(node) or not Loose.available(self,node) or node not in Breakable.pieces:
			continue
		var p := node as Breakable.Piece
		var a := p.global_position
		var sink := _centre(a+UP*0.17,0,false)
		if sink.is_empty():
			continue
		var v: Vector3=(sink.at-a).slide(UP)
		if v.length()<0.1:
			continue
		if p.freeze:
			if not Debris.room():
				continue
			p.freeze=false
			p.age=0.0
			p.still=0.0
			p.set_physics_process(true)
			if is_instance_valid(Debris.current) and p not in Debris.current.live:
				Debris.current.live.append(p)
		var d := v.normalized()
		var speed := p.linear_velocity.dot(d)
		p.sleeping=false
		p.apply_central_impulse(d*clampf(float(cfg.haul_mps)-speed,0.0,13.3*dt)*p.mass)
		if not told.has("gather"):
			note("gather",p.get_instance_id())
		if speed<0.93 or grazed.has(p.get_instance_id()):
			continue
		for f: Fighter in others():
			if not eligible(f) or grazed.has(f.get_instance_id()) or DuelWard.covers(f,d):
				continue
			var limb := brushes(f,a,0.16)
			if limb==null or (limb.global_position-a).dot(d)<0.0 or not sees(a+UP*0.17,limb.global_position):
				continue
			var contact := limb.to_global(limb.to_local(a).clamp(-limb.half_ext,limb.half_ext))
			var h := blow(f,limb,contact,d,minf(budget*float(cfg.chunk_k),speed*p.mass),"gravity")
			if h!=null:
				h.set_meta(&"bone_safe",true)
				h.set_meta(&"school_trial",true)
				grazed[f.get_instance_id()]=true
				grazed[p.get_instance_id()]=true
				note("grazed",limb)
				break


func upkeep(dt: float) -> void:
	if fields.is_empty():
		return
	for f: Fighter in others()+[source]:
		_tug(f,dt)
	_rubble(dt)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school,at,r,energy,from)
	if retired or school!="levitation":
		return
	for id: int in lease.keys():
		var q: Dictionary=lease[id]
		if not is_instance_valid(q.f) or not q.f.alive or age>=float(q.end) or spared.has(id):
			continue
		var f: Fighter=q.f
		if not is_instance_valid(f.torso) or f.torso.global_position.distance_to(at)>r+0.68:
			continue
		spared[id]=true
		note("free",id)
		if not mobile(f) or f.in_air() or float(Roof.room_above(self,f,0.47).space)<0.32:
			continue
		var dv := clampf(float(cfg.hop_mps)-f.torso.linear_velocity.y,0.0,float(cfg.hop_mps))
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(UP*dv*p.mass)
		note("updraft",id)
		flare(f.torso.global_position-UP*0.42,0.72)


func release_look() -> Dictionary:
	return {"chunks":INK,"sparks":[INK[2],INK[1]],"light":INK[1],"n":15}


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	var out := []
	_jewel(out,Vector3.ZERO,float(lens.k),0.0 if quiet else t*3.5)
	return out


func _jewel(out: Array, at: Vector3, k: float, turn: float) -> void:
	out.append(VoxelShape.cube(at,0.16*k,INK[0],0.08))
	for i in 11:
		var a := turn+TAU*i/11.0
		var v := Vector3(cos(a),sin(a)*0.43,sin(a))
		out.append(VoxelShape.cube(at+v*k*0.119,k*0.058,INK[2] if i%4 else INK[1],1.22))


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		var at: Vector3=q.at+UP*0.075
		var r := float(q.r)
		var armed := q.has("peak")
		_jewel(out,at+UP*0.14,1.31 if armed else 0.71,t)
		for arm in 3:
			for i in 12:
				var u := (i+1)/12.0
				var a := arm*TAU/3.0+u*2.92-t*0.54
				var x := Vector3(cos(a),0,sin(a))
				var y := u*u*(2.11 if spec.form=="raise" and armed else 0.16)
				var pos := at+x*r*u+UP*y
				out.append(VoxelShape.cube(pos,0.054+0.067*u,INK[2] if i>9 else INK[1],0.78))
				if armed and i%3==1:
					var phase := fposmod(0.33*i-t,1.0)
					out.append(VoxelShape.cube(at+x*r*phase+UP*0.26,0.069,INK[3],1.25))
		if q.has("target") and not q.at.is_equal_approx(q.target):
			for side in [-1.0,1.0]:
				var delta: Vector3=flat_aim().cross(UP)*side*r
				Etch.line(out,at+delta,q.target+UP*0.075+delta,0.068,INK[1])
	if not jet.is_empty():
		Etch.line(out,jet.from,jet.to,0.066,INK[2])
	for pop: Dictionary in pops:
		_jewel(out,pop.at,maxf(0.06,1.0-(age-float(pop.born))*2.07),t)


func glows() -> Array:
	var ls := []
	for q: Dictionary in fields:
		ls.append({"at":q.at+UP*0.36,"e":1.06,"r":1.83,"c":INK[1]})
		if ls.size()>=2:
			break
	return ls
