extends "res://scripts/duel/pairs/pair_forms.gd"
## One travelling acoustic front carries its fog with it. The same moving
## capsules feed contact, the sight test, the overlay and the visible spray.
const Breaks := preload("res://scripts/duel/pairs/timbre_break.gd")
const Mist := preload("res://scripts/duel/pairs/mist_glass.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GRAY := Color("768ba3")
const SKY := Color("9fbfcf")
const MINT := Color("8afedf")
const WHITE := Color("e8fdff")
const BLUE := Color("3a9ae3")
var brittle := Breaks.new()
var waves := []
var clouds := []
var veils := {}
var veiled := {}
var next_read := 0.0
var rime := []
var tower := Vector3.INF
var pulse_at := 0.0
var jet := {}
var pen: Caster
var seen_casts := 0
var quiet := false
var damp := {}
var heard := 0
var reply := {}


func start() -> void:
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	lasting = true
	add_to_group(&"pair_conceals_trace")
	super()


func release_look() -> Dictionary:
	return {"chunks":[GRAY,SKY,MINT],"sparks":[BLUE,MINT],"light":MINT,"n":11}


func valid(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f==source or blocked.has(f.get_instance_id()) or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	return int(f.memory.get("summoner",-1))!=source.slot if f is Creature else not friend(f)


func _wave(a: Vector3,d: Vector3,length: float,half: float,ring := false,who := {}) -> void:
	if not a.is_finite() or waves.size()>=int(cfg.cloud_cap) or retired:
		return
	var speed := float(cfg.wall_mps) if spec.form=="wall" else Tuning.f("combo.fogbank.speed_mps")
	var direction := d.normalized() if not d.is_zero_approx() else flat_aim()
	var side := direction.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	heard += 1
	var wave := {"origin":a,"at":a,"d":direction,"side":side,"length":length,"travel":0.0,"speed":speed,
		"r":float(cfg.front_m),"half":half,"ring":ring,"serial":heard,"id":{},"sample":age,"who":who}
	waves.append(wave)
	_bank(wave)
	note("front",heard)
	cue("rain_blown",a)


func bolt() -> void:
	_wave(ev.tip,ev.aim_dir,float(cfg.beam_m),float(cfg.lane_m))


func burst() -> void:
	var reach := minf(ev.tip.distance_to(ev.lock_point),float(cfg.fan_m))
	var hit := SpellPhysics.beam_contact(ev.tip,ev.tip+ev.aim_dir*reach,source)
	var at: Vector3 = hit.get("at",ev.tip+ev.aim_dir*reach)
	if hit.get("ward",false):
		var defender: Fighter = hit.get("fighter")
		if valid(defender) and ev.tip.distance_to(at)<=reach:
			warded(defender,ev.aim_dir,at,spec.subject)
		return
	_wave(at-ev.aim_dir*0.23,flat_aim(),float(cfg.fan_m)*0.77,0.0,true)


func wall() -> void:
	var foot := spot_ahead()
	if foot.is_finite() and sees(ev.tip,foot+UP*0.93):
		_wave(foot+UP*0.97,flat_aim(),minf(spec.duration_s*float(cfg.wall_mps),5.3),float(cfg.wall_m))


func nova() -> void:
	_wave(feet_point()+UP*0.94,flat_aim(),float(cfg.nova_m),0.0,true)


func raise() -> void:
	tower = spot_ahead()
	if tower.is_finite() and not sees(ev.tip,tower+UP*0.5):
		tower = Vector3.INF
	pulse_at = age+float(cfg.arm_s)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip,a+UP*0.13):
		set_trap(a,float(cfg.rune_m))
		cue("rune_carve",a)


func _douse(f: Fighter) -> void:
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and Matter.douse_part(part):
			note("doused",part)


func imbue() -> void:
	set_coat(_coat_hit)
	_douse(source)
	for hand: Caster in home.room.hands():
		if is_instance_valid(hand) and is_instance_valid(hand.wizard) and hand.wizard.f==source:
			pen = hand
			seen_casts = hand.events.size()
			break


func _coat_hit(h: HitEvent,p: VoxelPart) -> void:
	if coat<=0.0 or retired or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func _coat_step() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by):
		var gripper: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(gripper,source.torso.global_position)
		coat = 0.0
		note("shed")
	if not reply.is_empty():
		for f: Fighter in others():
			if not valid(f) or not coat_from(f,reply):
				continue
			var p := brushes(f,reply.at,float(cfg.reach_m))
			if is_instance_valid(p) and sees(reply.at,p.global_position):
				_wave(reply.at,(reply.at as Vector3).direction_to(p.global_position),float(cfg.reach_m),0.29,false,reply.duplicate())
			break
		reply.clear()
	if coat>0.0 and is_instance_valid(pen):
		while seen_casts<pen.events.size():
			var event: CastEvent = pen.events[seen_casts]
			seen_casts += 1
			if event!=ev and event.spec!=null and event.spec.power>0.0 and not event.spec.backfire and age>=pulse_at:
				_douse(source)
				_wave(source.torso.global_position,event.aim_dir,float(cfg.fan_m),0.52)
				pulse_at = age+float(cfg.coat_s)


func _bank(w: Dictionary) -> void:
	var radius := float(w.r)
	var center: Vector3 = w.at
	if w.ring:
		for i in 12:
			var a: Vector3 = center+w.d.rotated(UP,TAU*i/12.0)*w.travel
			var b: Vector3 = center+w.d.rotated(UP,TAU*(i+1)/12.0)*w.travel
			if sees(center,a) and sees(center,b):
				clouds.append({"at":a,"b":b,"end":age+0.125,"r":radius,"wave":w.serial})
	else:
		var a: Vector3 = center-w.side*w.half
		var b: Vector3 = center+w.side*w.half
		if not sees(center,a):
			a = center
		if not sees(center,b):
			b = center
		clouds.append({"at":a,"b":b,"end":age+0.125,"r":radius,"wave":w.serial})


func _through(w: Dictionary,point: Vector3) -> float:
	var a: Vector3 = w.origin
	if sees(a,point):
		return 1.0
	var offset: Vector3 = w.side*float(cfg.bend_m)
	for shift: Vector3 in [offset,-offset]:
		var elbow := a.lerp(point,0.52)+shift
		if sees(a,elbow) and sees(elbow,point):
			return 0.5
	return 0.0


func _soak(f: Fighter,p: VoxelPart,at: Vector3) -> void:
	var k := Tuning.f("combo.payload_share")*clampf(spec.power,0.31,1.0)
	if is_instance_valid(Matter.current):
		Matter.current.wet_part(p,k)
	if not f is Creature:
		ClothLayer.soak(f,p,at,k)
	_douse(f)
	damp[f.get_instance_id()] = p
	note("soaked",p)


func _body(w: Dictionary,f: Fighter) -> void:
	if not valid(f) or w.id.has(f.get_instance_id()) or (not w.who.is_empty() and not coat_from(f,w.who)):
		return
	var center: Vector3 = w.at
	var at := f.torso.global_position
	var point: Vector3 = center
	if w.ring:
		var radial := (at-center).slide(UP).normalized()
		point += radial*float(w.travel)
	else:
		point += w.side*clampf((at-center).dot(w.side),-float(w.half),float(w.half))
	var p := brushes(f,point,float(w.r)) if f is Creature else f.torso
	if not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return
	var skin := p.to_global(p.to_local(point).clamp(-p.half_ext,p.half_ext))
	if point.distance_to(skin)>float(w.r):
		return
	var k := _through(w,skin)
	if k<=0.0:
		return
	var d: Vector3 = (at-center).slide(UP).normalized() if w.ring else w.d
	if d.is_zero_approx():
		d = flat_aim()
	w.id[f.get_instance_id()] = true
	if warded(f,d,skin,"sound"):
		return
	var first := not struck.has(f.get_instance_id())
	var j := budget*float(cfg.hit_k)*k*(1.0 if first else 0.19)
	var h := blow(f,p,skin,d,j,"sound")
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.bruise_m)*sqrt(k)*(1.0 if first else 0.42))
	_soak(f,p,skin)
	if not first or h==null:
		return
	var look := {"kind":"plaster","colors":[MINT,SKY,GRAY],"size":0.061,"fill":0.132,"climb_s":0.156,"burn_s":0.19,"linger_s":0.58}
	pay_off(f,d,float(cfg.kick_mps)*sqrt(k)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"sound")
	note("pressure",f.get_instance_id())
	if k<1.0:
		note("bent",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())


func _fixtures(w: Dictionary) -> void:
	if age<float(w.sample):
		return
	w.sample = age+0.069
	for q: Dictionary in clouds:
		if q.wave!=w.serial:
			continue
		var at: Vector3 = q.at.lerp(q.b,0.5)
		var width := float(q.r)+minf(0.72,at.distance_to(q.at))
		brittle.strike(self,at,width,false)
		for c: Node in home._alive():
			if c!=self and not c.retired:
				c.water(at,width)


func _advance(w: Dictionary,dt: float) -> void:
	var step := float(w.speed)*dt
	w.travel = minf(float(w.length),float(w.travel)+step)
	if not w.ring:
		var a: Vector3 = w.at
		var end: Vector3 = w.origin+w.d*w.travel
		if not sees(a,end):
			waves.erase(w)
			return
		w.at = end
	_bank(w)
	for f: Fighter in others():
		_body(w,f)
	_fixtures(w)
	if float(w.travel)>=float(w.length):
		waves.erase(w)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	_coat_step()
	if held>=0.0:
		jet = stream(dt)
		if not jet.is_empty() and age>=pulse_at:
			pulse_at = age+float(cfg.beat_s)
			_wave(jet.from,jet.dir,float(cfg.beam_m),float(cfg.lane_m)*0.67)
	if tower.is_finite() and age<spec.duration_s and age>=pulse_at:
		pulse_at = age+float(cfg.pulse_s)
		_wave(tower+UP*0.97,flat_aim(),float(cfg.tower_m),0.0,true)
	if age>=spec.duration_s:
		tower = Vector3.INF
	if not trap.is_empty():
		var f := sprung(true)
		if f!=null and valid(f):
			_wave(trap.at+UP*0.66,flat_aim(),float(cfg.nova_m),0.0,true)
			trap.clear()
	clouds.clear()
	for w: Dictionary in waves.duplicate():
		_advance(w,dt)
	Mist.tick(self)
	for id: int in veils:
		var q: Dictionary = veils[id]
		if q.has("colored"):
			continue
		q["colored"] = true
		if is_instance_valid(q.veil):
			(q.veil.material_override as ShaderMaterial).set_shader_parameter("rime",GRAY)
		# The veil already claimed this victim's control window.
		if is_instance_valid(q.f) and struck.has(id):
			q.f.stagger = maxf(q.f.stagger,float(cfg.reel_s)*home.room.dazes(q.f))
	rime = rime.filter(func(q):return age-float(q.birth)<float(cfg.drip_s))


func _clear(at: Vector3,r: float,freeze_it: bool) -> void:
	if retired:
		return
	var gone := {}
	for q: Dictionary in clouds:
		if Mist.near(self,q,at,r):
			gone[q.wave] = true
	for w: Dictionary in waves.duplicate():
		if gone.has(w.serial):
			waves.erase(w)
			note("frozen" if freeze_it else "scattered",w.at)
	for q: Dictionary in clouds.duplicate():
		if gone.has(q.wave):
			clouds.erase(q)
			if freeze_it:
				rime.append({"at":q.at,"b":q.b,"birth":age})
	Mist.release(self)
	if tower.is_finite() and tower.distance_to(at)<r+0.8:
		tower = Vector3.INF


func gust(at: Vector3,r: float) -> void:
	_clear(at,r,false)


func cold(at: Vector3,r: float) -> void:
	_clear(at,r,true)


func hides_trace(viewer: Wizard,author: Wizard) -> bool:
	return Mist.hides(self,viewer,author)


func obscures(a: Vector3,b: Vector3) -> bool:
	return not retired and Mist.blocks(self,a,b)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at,at,trap.r):
		return trap.at
	for q: Dictionary in clouds:
		if Mist.near(self,q,at+UP*0.88):
			return Mist.Lens.closest(q,at)
	return Vector3.INF


func busy() -> bool:
	return not retired and (not waves.is_empty() or not clouds.is_empty() or not rime.is_empty() or not veils.is_empty() or tower.is_finite() or not reply.is_empty())


func retire() -> void:
	if retired:
		return
	Mist.release(self,true)
	clouds.clear()
	waves.clear()
	rime.clear()
	reply.clear()
	trap.clear()
	coat = 0.0
	held = -1.0
	tower = Vector3.INF
	super()


func _exit_tree() -> void:
	Mist.release(self,true)
	super()


func paint(out: Array) -> void:
	if retired:
		return
	const BeamInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not jet.is_empty():
		var beam_a: Vector3 = jet.from
		var beam_b: Vector3 = jet.to
		for strip in 9:
			BeamInk.line(out,beam_a.lerp(beam_b,strip/9.0),beam_a.lerp(beam_b,(strip+1)/9.0),0.086,Color("d4faff"),1.02)
	var t := 0.0 if quiet else age
	for q: Dictionary in clouds:
		var count := 7 if q.at.distance_to(q.b)<2.3 else 21
		var center: Vector3 = q.at.lerp(q.b,0.5)
		var forward := (center-feet_point()).slide(UP).normalized()
		if forward.is_zero_approx():
			forward = flat_aim()
		for i: int in count:
			var k := float(i)/(count-1)
			var a: Vector3 = q.at.lerp(q.b,k)
			var p := a+UP*(0.39*sin(i*1.79+t*2.83))+forward*(0.24*cos(i*3.11+t))
			out.append(VoxelShape.cube(p,0.48,GRAY if i%2 else SKY,0.038))
			out.append(VoxelShape.cube(p+UP*0.33-forward*0.16,0.31,SKY,0.11))
		for j in 3:
			var last: Vector3 = q.at
			for i in 7:
				var k := float(i+1)/7.0
				var point: Vector3 = q.at.lerp(q.b,k)+forward*(0.56+0.2*sin(PI*k)-0.13*j)+UP*(j-1)*0.159
				Ink.line(out,last,point,0.061,WHITE if j==1 else MINT)
				last = point
	for q: Dictionary in rime:
		var u := (age-float(q.birth))/float(cfg.drip_s)
		for i in 8:
			var a: Vector3 = q.at.lerp(q.b,i/7.0)-UP*minf(0.92,2.29*u*u)
			Ink.line(out,a,a-UP*0.12,0.08,WHITE)
	if tower.is_finite():
		for i in 17:
			var a := tower+side_axis(t+i*0.69)*0.39+UP*(0.12*i)
			out.append(VoxelShape.cube(a,0.237,SKY,0.12))
	if not trap.is_empty():
		for i in 6:
			var d := side_axis(i*TAU/6.0)
			Ink.line(out,trap.at+d*0.48+UP*0.085,trap.at+d*0.37+UP*0.21,0.092,MINT)
	if coat>0.0 and is_instance_valid(source):
		for i in 12:
			var a := source.torso.global_position+side_axis(t+i*TAU/12.0)*0.46
			Ink.line(out,a,a-UP*(0.19+0.16*sin(t*5.0+i)),0.071,SKY)


func side_axis(a: float) -> Vector3:
	return Vector3(cos(a),0.0,sin(a))
