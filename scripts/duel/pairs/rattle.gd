extends "res://scripts/duel/pairs/tone_face.gd"
## Sound then Necromancy. The wave can exploit a single existing crack.
## Only an accepted blow starts the countdown. The candidate at that
## instant is the only one that can break even if another bone cracks.
const Bells := preload("res://scripts/duel/pairs/chime_wall.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
var line := Bells.new()
var wave := {}
var tick := 0.0
var tremors := {}
var sounded := {}
var quiet_lane := false
var beam_tick := 0.0


func start() -> void:
	line.bind(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Rib.Hands.IVORY,AZURE,MINT],"sparks":[MINT,DOT],"light":MINT,"n":11}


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
			flare(b,1.0)
		wave.clear()


func setup_site(q: Dictionary) -> void:
	if spec.form=="wall":
		line.hang(q)
	brittle(q.at+UP*0.72,float(q.r),1.0)


func closed(q: Dictionary) -> void:
	line.remove(q)


func wall_reply(a: Vector3,f: Fighter) -> void:
	if quiet_lane or not eligible(f) or struck.has(f.get_instance_id()):
		return
	var p := brushes(f,a,Tuning.f("combo.rattle.radius_m"))
	if not is_instance_valid(p) or not sees(a,p.global_position):
		return
	var d := a.direction_to(p.global_position)
	if _impact(f,p,p.global_position,d,0.69,false):
		note("replied",f.get_instance_id())


func _lane(dt: float) -> void:
	if quiet_lane:
		held = -1.0
		jet.clear()
		return
	super(dt)
	if jet.is_empty() or age<beam_tick:
		return
	beam_tick = age+float(cfg.beat_s)
	for i in 6:
		brittle(jet.from.lerp(jet.to,(i+1)/6.0),0.79,1.0)
	var f := jet.hit.get("fighter") as Fighter
	var p := jet.hit.get("part") as VoxelPart
	if f==null or p==null or not sounded.has(f.get_instance_id()) or not eligible(f) or p.fighter!=f or p.severed or p.missing or warded(f,jet.dir,jet.to,"sound"):
		return
	var h := blow(f,p,jet.to,jet.dir,budget*float(cfg.beat_k),"sound")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.pit_m)*0.44)
		note("beat",int(told.get("beat",0))+1)


func _candidate(f: Fighter,at: Vector3) -> VoxelPart:
	var near_ := INF
	var chosen: VoxelPart
	if f is Creature:
		return null
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.fighter!=f or part.severed or part.missing or part.hp<=0.0 or part.fracture!=1 or part.fractured or not f.can_break_open(part):
			continue
		var dist := part.global_position.distance_squared_to(at)
		if dist<near_:
			near_ = dist
			chosen = part
	return chosen


func _watch_section(h: HitEvent,f: Fighter,p: VoxelPart,cells: int,data: Dictionary) -> void:
	var pressure := clampf(h.momentum()/maxf(0.1,budget*float(cfg.impact)),0.0,1.0)
	data.merge({"limb":_candidate(f,h.point),"power":spec.power*Tuning.f("combo.payload_share")*pressure,"sealed":false})
	super(h,f,p,cells,data)
	data.until = minf(float(data.until),age+float(cfg.receipt_s))


func _measure_reply(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not f is Creature and float(res.get("dmg",0.0))<=0.0:
		_measure_hits.waiting.erase(h)
		return
	super(h,f,p,res)


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var p := _accepted_section(q)
		if p==null or q.f.untouchable or not BodyStep.hostile(self,q.f):
			continue
		q["hit"] = p
		q["seat"] = p.to_local(q.at)
		_lens_contact(q.f,p,q.at,q.flat,q.k,q.push)
		ring_note(q.at,0.81)
		_begin(q)


func _begin(q: Dictionary) -> void:
	var f: Fighter = q.f
	var id := f.get_instance_id()
	if sounded.has(id):
		return
	sounded[id] = true
	q["due"] = age+float(cfg.life_window_s)
	q["end"] = float(q.due)+0.19
	q["resolved"] = false
	q["drag"] = false
	tremors[id] = q
	note("rattled",id)
	cue("bone_click",q.hit.global_position)
	if f is Creature:
		q.resolved = true
		if mobile(f):
			var span := control(f,float(cfg.swing_s))
			if span>0.0:
				f.stagger = maxf(f.stagger,span)
				f.reactor().reel_t = maxf(f.reactor().reel_t,span)
				note("flinched",id)
	elif not is_instance_valid(q.limb) or float(q.power)<Tuning.f("combo.rattle.min_power"):
		_bruise(q)


func _bruise(q: Dictionary) -> void:
	q.resolved = true
	var p: VoxelPart = q.hit
	if is_instance_valid(p) and not p.severed and not p.missing:
		p.wound(q.seat,float(cfg.bruise_m),"bruise")
		note("ached",p)


func _break_one(q: Dictionary) -> void:
	q.resolved = true
	var f: Fighter = q.f
	var p: VoxelPart = q.limb if is_instance_valid(q.limb) else null
	if q.sealed or p==null or p.severed or p.missing or p.fighter!=f or p.fracture!=1 or p.fractured or not f.can_break_open(p):
		_bruise(q)
		return
	var at: Vector3 = q.hit.to_global(q.seat)
	var local := p.to_local(at).clamp(-p.half_ext*0.6,p.half_ext*0.6)
	var report := {}
	# The native break path preserves sturdy-arm grace and joint rules.
	# Level two is closed. No opening or sever is requested here.
	f._fracture(p,local,q.h.momentum(),report,2,q.h.velocity.normalized())
	if p.fracture!=2 or not p.fractured or report.get("fractured")!=p:
		_bruise(q)
		return
	note("broken_limb",p)
	cue("bone_crack",p.global_position)
	var span := control(f,float(cfg.limp_s))
	if span>0.0:
		q.drag = true
		q.end = age+span
		note("limp",f.get_instance_id())


func upkeep(dt: float) -> void:
	if not wave.is_empty():
		_advance_front(dt)
	for id: int in tremors.keys():
		var q: Dictionary = tremors[id]
		if age>=float(q.end) or not is_instance_valid(q.f) or not home.can_hit(q.f) or not is_instance_valid(q.hit) or q.hit.missing or q.hit.severed:
			tremors.erase(id)
			continue
		if not q.resolved and age>=float(q.due):
			_break_one(q)
		if not q.drag:
			continue
		var p: VoxelPart = q.limb if is_instance_valid(q.limb) else null
		if p==null or p.missing or p.severed or not p.fractured or p.fighter!=q.f or not mobile(q.f):
			tremors.erase(id)
			continue
		if not p.freeze:
			p.apply_central_impulse(Vector3.DOWN*p.mass*float(cfg.limp_pull)*dt)
		if not q.f.is_arm_part(p):
			q.f.slow(dt*2.0,maxf(0.79,Tuning.f("combo.min_move_mult")))


func gust(at: Vector3,r: float) -> void:
	if not wave.is_empty() and wave.b.distance_to(at)<=r+float(cfg.front_m):
		wave.clear()
		note("broken",at)
	if not jet.is_empty() and Geometry3D.get_closest_point_to_segment(at,jet.from,jet.to).distance_to(at)<=r+float(cfg.beam_width):
		quiet_lane = true
		note("broken",at)
	super(at,r)


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school!="life":
		return
	for q: Dictionary in _measure_hits.waiting.values()+tremors.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.limb) or q.limb.severed or q.limb.missing or q.limb.fighter!=q.f:
			continue
		if at.distance_to(q.limb.global_position)>r+0.31 and brushes(q.f,at,r)==null:
			continue
		q.sealed = true
		if q.limb.fracture==1 and not q.limb.fractured:
			q.f._unbreak(q.limb)
			note("mended",q.limb)
		q["drag"] = false


func extra() -> bool:
	return not wave.is_empty() or not _measure_hits.waiting.is_empty() or not tremors.is_empty()


func stop_all() -> void:
	wave.clear()
	_measure_hits.waiting.clear()
	tremors.clear()
	sounded.clear()
	line.clear()


func _arc_bones(out: Array,a: Vector3,d: Vector3,scale_: float,t: float) -> void:
	_fan(out,a,d,scale_,t)
	var x := d.cross(UP).normalized()
	if x.is_zero_approx():
		x = Vector3.RIGHT
	for i in 7:
		var u := i/3.0-1.0
		var mid := a+x*u*scale_*0.89+d*scale_*(0.07-u*u*0.31)
		var tip := UP.rotated(d,i*1.37+5.3*t)*0.137
		Rib.bone(out,mid-tip,mid+tip,0.069)


func _show_bones(out: Array,q: Dictionary,t: float) -> void:
	if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
		return
	var f: Fighter = q.f
	var pulse := 0.71+0.24*sin(t*28)
	var view := (source.torso.global_position-f.torso.global_position).normalized()
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var mid := p.global_position+view*(p.half_ext.length()*0.86)
		var axis := p.global_basis.y*p.half_ext.y*0.73
		var chosen: bool = is_instance_valid(q.limb) and p==q.limb
		var color := RIM if chosen else Rib.Hands.IVORY
		Rib.bone(out,mid-axis,mid+axis,0.079 if chosen else 0.047,color)
		if chosen:
			for i in 6:
				var d := Vector3.RIGHT.rotated(UP,TAU*i/6.0)
				out.append(VoxelShape.cube(mid+d*0.18,0.078,MINT,pulse))


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if not wave.is_empty():
		_arc_bones(out,wave.b,wave.d,float(cfg.front_m),t)
	if not jet.is_empty():
		Nib.line(out,jet.from,jet.to,0.058,MINT,1.07)
		for i in 5:
			_arc_bones(out,jet.from.lerp(jet.to,(i+1)/5.0),jet.dir,0.44,t)
	for q: Dictionary in marks+fields+([] if trap.is_empty() else [trap]):
		if is_instance_valid(q.get("chime")):
			line.draw(out,q,flat_aim(),t)
			continue
		var mid: Vector3 = q.at+UP*0.077
		var height := 1.38 if spec.form=="raise" else 0.21
		Rib.bone(out,mid,mid+UP*height,0.101)
		Rib.Skull.draw(out,mid+UP*height,flat_aim(),0.86,0.69,0.51+0.41*cos(11.0*t),MINT)
		for i in 5:
			var d := flat_aim().rotated(UP,TAU*i/5.0)
			_arc_bones(out,mid+d*float(q.r)*0.68,d,minf(float(q.r)*0.42,0.57),t)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		_arc_bones(out,source.torso.global_position+flat_aim()*0.37,flat_aim(),0.54,t)
	if is_instance_valid(source) and is_instance_valid(source.torso):
		for q: Dictionary in tremors.values():
			_show_bones(out,q,t)
