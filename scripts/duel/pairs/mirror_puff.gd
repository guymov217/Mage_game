extends "res://scripts/duel/pairs/tone_face.gd"
## The empty pressure front shares Downbeat's propagation and breakage.
## It has no size listener or projectile lease. The first contact seeds
## one acoustic chamber, and later contacts still pay their own impact.
const MistGlass := preload("res://scripts/duel/pairs/mist_glass.gd")
var clouds := []
var veils := {}
var veiled := {}
var next_read := 0.0
const Ear := preload("res://scripts/duel/pairs/acoustic_lens.gd")
var wave := {}
var tick := 0.0
var _placed := false
var _front_momentum := {}


func start() -> void:
	add_to_group(Ear.GROUP)
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks":[MistGlass.DEEP,MistGlass.INK,MINT],"sparks":[AZURE,MINT],"light":MINT,"n":15}


func _puff(at: Vector3, r: float, end_at := Vector3.INF) -> void:
	if not at.is_finite() or _placed:
		return
	_placed = true
	var q := {"at":at,"armed":age,"r":r,"end":age+float(cfg.shade_s)*clampf(spec.power,0.58,1.0),"hush":false}
	if end_at.is_finite():
		q["b"] = end_at
	if spec.form=="imbue":
		q["host"]=source
		q["label"]=Ear.label(self)
		q.end=age+coat
	clouds.append(q)
	note("mirror",at)


func imbue() -> void:
	super()
	_puff(source.torso.global_position,1.33)


func _lane(dt: float) -> void:
	super(dt)
	if not jet.is_empty() and not _placed and blocked.is_empty():
		_puff(jet.from,0.96,jet.to)
		for i in 7:
			brittle(jet.from.lerp(jet.to,(i+1)/7.0),0.82,1.0)


func setup_site(q: Dictionary) -> void:
	if q.single != 0:
		return
	brittle(q.at+UP*0.52,float(q.r),1.0)
	var p: Vector3=q.at+UP*1.03
	match spec.form:
		"raise":
			_puff(p-UP*0.44,1.39,p+UP*1.04)
		"wall":
			var end_at := p
			for m: Dictionary in marks:
				if p.distance_to(m.at+UP)>p.distance_to(end_at) and sees(p,m.at+UP):
					end_at=m.at+UP
			_puff(p,1.27,end_at)
		"nova","burst":
			_puff(p,minf(float(q.peak),2.68))
		_:
			_puff(p,float(cfg.puff_m))


func blow(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind := "blunt", heat := 0.0) -> HitEvent:
	var h := super(f,part,at,way,J,school,kind,heat)
	if h != null:
		_front_momentum[f.get_instance_id()] = h.momentum()
	return h


func rider(f: Fighter, _p: VoxelPart, face: Vector3, _d: Vector3, _k: float) -> void:
	var impulse: float = _front_momentum[f.get_instance_id()]
	_front_momentum.erase(f.get_instance_id())
	var k := clampf(sqrt(spec.power*impulse/maxf(0.1,budget)),0.28,0.96)
	if mobile(f):
		f.stagger=maxf(f.stagger,float(cfg.limp_s)*k*clampf(home.room.dazes(f),0.0,1.0))
	if spec.form=="bolt":
		_puff(face,float(cfg.puff_m))
	ring_note(face,0.76)


func bolt() -> void:
	wave={"a":ev.tip,"b":ev.tip,"d":ev.aim_dir.normalized(),"reach":float(cfg.beam_m)}
	note("launched")
	ring_note(ev.tip,1.0)


func burst() -> void:
	bolt()
	wave.reach=minf(float(cfg.burst_m),maxf(1.21,ev.tip.distance_to(ev.lock_point)))


func _stage(q: Dictionary) -> void:
	super(q)
	if spec.form in ["burst","nova"]:
		q.r=float(q.peak)*lerpf(0.27,1.0,clampf((age-float(q.t))/0.24,0.0,1.0))
		q.radius=q.r


func _bends(a: Vector3, target: Vector3, d: Vector3) -> float:
	if sees(a,target):
		return 1.0
	var shoulder := d.cross(UP).normalized()*float(cfg.bend_m)
	for side: float in [-1.0,1.0]:
		var turn: Vector3=a+side*shoulder
		if sees(a,turn) and sees(turn,target):
			return 0.5
	return 0.0


func _advance_front(dt: float) -> void:
	var d: Vector3=wave.d
	var a: Vector3=wave.b
	var motion := minf(float(wave.reach),dt*float(cfg.speed_mps))
	var b := a+d*motion
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK))
	if not h.is_empty():
		b=h.position-d*0.019
	wave.a=a
	wave.b=b
	wave.reach=float(wave.reach)-motion
	var stop := not h.is_empty() or float(wave.reach)<=0.0
	var radius := float(cfg.front_m)
	for f: Fighter in others():
		if not eligible(f) or struck.has(f.get_instance_id()):
			continue
		var p := brushes(f,b,radius) if f is Creature else f.torso
		if p==null:
			continue
		var at := p.to_global(p.to_local(b).clamp(-p.half_ext,p.half_ext))
		var side := at-b
		if absf(side.dot(d))>motion+0.23 or side.slide(d).length()>radius:
			continue
		var k := _bends(a,at,d)
		if k<=0.0:
			continue
		if spec.form=="burst":
			if warded(f,d,at,"sound"):
				wave.clear()
				return
			stop=true
			break
		_impact(f,p,at,d,k,false)
		if k<1.0 and struck.has(f.get_instance_id()):
			note("bent",f)
	if age>=tick or stop:
		tick=age+0.052
		brittle(b,radius,1.0)
	if stop:
		if spec.form=="burst":
			_point(ground(b),float(cfg.arc_m),0.87)
		elif blocked.is_empty():
			_puff(b,radius)
		wave.clear()



func upkeep(dt: float) -> void:
	if not wave.is_empty():
		_advance_front(dt)
	MistGlass.tick(self)


func stop_all() -> void:
	clouds.clear()
	wave.clear()
	MistGlass.release(self,true)


func extra() -> bool:
	return not wave.is_empty() or not clouds.is_empty()


func gust(at: Vector3, r: float) -> void:
	if not wave.is_empty() and at.distance_to(wave.b) <= r+float(cfg.front_m):
		wave.clear()
		note("broken")
	MistGlass.blocks(self,at,at,r,true)
	super(at,r)


func hides_trace(viewer: Wizard, author: Wizard) -> bool:
	return MistGlass.hides(self,viewer,author)


func obscures(a: Vector3, b: Vector3) -> bool:
	return MistGlass.blocks(self,a,b)


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter) -> void:
	MistGlass.blocks(self,a,b,width,true)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school=="light":
		MistGlass.blocks(self,at,at,r,true)


func details(out: Array) -> void:
	var t := 0.0 if quiet else age
	if not wave.is_empty():
		_fan(out,wave.b,wave.d,float(cfg.front_m),t)
		for i in 11:
			var a := PI*i/10.0
			var pos: Vector3=wave.b+flat_aim().cross(UP)*cos(a)*float(cfg.front_m)-wave.d*0.42+UP*sin(a)*0.44
			out.append(VoxelShape.cube(pos,0.16,MistGlass.DEEP,0.046))
	MistGlass.draw(out,self,t,1)
