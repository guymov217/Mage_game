extends "res://scripts/duel/pairs/flight_cast.gd"
## A front hits the real surface. Its passenger pursues heard positions,
## never the current location of a silent body or a visual decoy.
const Cry := preload("res://scripts/duel/pairs/cry_fold.gd")
var voice := Cry.new()
var front := {}
var ear := []
var pecked := {}
var wake := []
var released := false
var next_step := 0.0
var next_break := 0.0


func start() -> void:
	for pen: Caster in home.room.hands():
		if not is_instance_valid(pen):
			continue
		pen.cast.connect(_cast_sound)
		if is_instance_valid(pen.input):
			pen.input.stroke_started.connect(_tell.bind(pen))
	court.solid.contacted.connect(_crash)
	super()


func release_look() -> Dictionary:
	return {"chunks":[Cry.DARK,Cry.FOLD],"sparks":[Cry.SKY,Cry.MINT],"light":Cry.MINT,"n":12}


func _sound(f: Fighter,at: Vector3,score: float,kind: String) -> void:
	if not valid(f) or not at.is_finite() or score<=0.0:
		return
	ear.append({"who":f.get_instance_id(),"at":at,"loud":score,"kind":kind,"t":age})
	if ear.size()>32:
		ear.pop_front()


func _tell(_side: int,_aim: Vector3,pen: Caster) -> void:
	if not retired and is_instance_valid(pen) and is_instance_valid(pen.wizard) and valid(pen.wizard.f):
		_sound(pen.wizard.f,pen.wizard.f.torso.global_position,0.81,"tell")


func _cast_sound(e: CastEvent) -> void:
	if retired or e==null or not is_instance_valid(e.caster) or not valid(e.caster.f) or not home.room.spent(e):
		return
	var pen: Caster = home.room.hand(e.slot)
	if not is_instance_valid(pen) or pen.last_event!=e:
		return
	_sound(e.caster.f,e.caster.f.torso.global_position,1.21,"cast")
	if coat>0.0 and e.tip.distance_to(_shoulder())<=float(cfg.hearing_m):
		reply = coat_grab(e.caster.f,source.torso.global_position)
		coat = 0.0
		note("shed")


func _crash(p: SolidPieces.Piece,h: Dictionary) -> void:
	if retired or p.ward_hit or not h.get("first",false) or not is_instance_valid(p.caster):
		return
	if p.caster is Fighter and valid(p.caster):
		_sound(p.caster,h.at,clampf(float(h.get("J",0.0))/11.0,0.42,1.16),"crash")


func _shoulder() -> Vector3:
	return source.torso.global_position+source.torso.global_basis.x*0.4+UP*0.43


func _roost(at: Vector3,life: float,single := 0) -> Bird:
	if not at.is_finite() or not sees(ev.tip,at):
		return null
	var body := hatch(at,flat_aim(),life,single,spec.form=="imbue")
	if body!=null:
		body.mode = "roost"
		body.route = {"listen":age,"heard":0,"event":-1.0,"pulse":false}
		if spec.form=="rune":
			body.ready_at = age+float(cfg.arm_s)
		note("roost",at)
	return body


func bolt() -> void:
	front = {"at":ev.tip,"d":ev.aim_dir.normalized(),"left":float(cfg.beam_m)}
	cue("snow_wind",ev.tip)


func burst() -> void:
	bolt()
	front.left = minf(float(cfg.burst_m),maxf(1.07,ev.tip.distance_to(ev.lock_point)))


func open_beam() -> void:
	# A roost stays solid. Keep the resting bat clear of its own sound ray.
	var axis: Vector3 = jet.dir
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var rise := side.cross(axis).normalized()
	var perch_point: Vector3 = jet.from+axis*0.59
	for offset: Vector3 in [rise*0.69,side*0.68,-side*0.68]:
		if _roost(perch_point+offset,float(cfg.flight_s))!=null:
			break
	_pulse(jet.to,jet.dir,float(cfg.front_m),false)


func wall() -> void:
	for foot: Vector3 in row(2,float(cfg.half_m)):
		var body := _roost(foot+UP*1.81,float(cfg.flight_s))
		if body!=null:
			body.ready_at = age+float(cfg.wall_s)


func nova() -> void:
	for side: int in [-1,1]:
		_roost(launch_at+UP*1.37+flat_aim().cross(UP)*side*0.77,float(cfg.flight_s))


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite():
		_roost(a+UP*1.91,INF)


func rune() -> void:
	super()
	if not trap.is_empty() and _roost(trap.at+UP*1.78,spec.duration_s)==null:
		trap.clear()


func intercept(f: Fighter,at: Vector3) -> void:
	if spec.form=="rune":
		if not birds.is_empty():
			_cry(birds[0],f)
		return
	var body := _roost(_shoulder(),1.4,f.get_instance_id())
	if body!=null:
		body.mode = "hunt"
		body.route.heard = f.get_instance_id()
		body.route.listen = age+1.0
		body.destination = f.torso.global_position
		body.route.event = age
		note("heard",f.get_instance_id())


func _answer() -> void:
	if reply.is_empty():
		super()
		return
	# The shoulder familiar recognizes the paying cast over its full
	# hearing range. A contact with no attacker still spends the coat.
	for f: Fighter in others():
		if not valid(f) or not coat_from(f,reply):
			continue
		if f.torso.global_position.distance_to(_shoulder())<=float(cfg.hearing_m):
			intercept(f,_shoulder())
		break
	reply.clear()


func _route(a: Vector3,b: Vector3,d: Vector3) -> float:
	if sees(a,b):
		return 1.0
	for s: float in [-1.0,1.0]:
		var bend := a+d.cross(UP).normalized()*float(cfg.bend_m)*s
		if sees(a,bend) and sees(bend,b):
			return 0.5
	return 0.0


func _push(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> bool:
	if k<=0.0 or struck.has(f.get_instance_id()):
		return false
	if not hit_body(f,p,at,d,budget*0.53*k,d*float(cfg.push_mps)*sqrt(k)):
		return false
	if k<1.0:
		note("bent",f)
	return true


func _pulse(a: Vector3,d: Vector3,r: float,radial: bool) -> void:
	voice.brittle(self,a,r)
	for f: Fighter in others():
		if not valid(f):
			continue
		var p := brushes(f,a,r)
		if not is_instance_valid(p):
			continue
		var q := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
		var way := a.direction_to(q) if radial else d
		if way.is_zero_approx():
			way = flat_aim()
		_push(f,p,q,way,_route(a,q,way))
	wake.append({"at":a,"d":d,"t":age})


func _travel(dt: float) -> void:
	var a: Vector3 = front.at
	var d: Vector3 = front.d
	var move := minf(float(front.left),dt*float(cfg.front_mps))
	var b := a+d*move
	var ray := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK))
	if not ray.is_empty():
		b = ray.position-d*0.023
	front.at = b
	front.left -= move
	var stop: bool = not ray.is_empty() or front.left<=0.0
	var width := float(cfg.front_m)
	var planted := false
	for f: Fighter in others():
		if not valid(f) or struck.has(f.get_instance_id()):
			continue
		var p := brushes(f,b,width) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		var q := p.to_global(p.to_local(b).clamp(-p.half_ext,p.half_ext))
		if (q-b).slide(d).length()>width or absf((q-b).dot(d))>move+0.19:
			continue
		var k := _route(a,q,d)
		if k<=0.0:
			continue
		if warded(f,d,q,"sound"):
			front.clear()
			return
		if spec.form=="burst":
			stop = true
			break
		planted = _push(f,p,q,d,k) or planted
	if age>=next_break or stop:
		next_break = age+0.047
		voice.brittle(self,b,width)
	if stop and spec.form=="burst":
		_pulse(b,d,float(cfg.blast_m),true)
	if (planted or stop) and not released and blocked.is_empty():
		released = true
		_roost(b-d*0.58+UP*0.53,float(cfg.flight_s))
	if stop:
		front.clear()


func _cry(body: Bird,f: Fighter) -> void:
	if body.route.pulse or not valid(f):
		return
	var q := target_piece(body,f,false)
	if q.is_empty() or not body.clear(body.global_position,q.at):
		return
	body.route.pulse = true
	var d: Vector3 = (q.at-body.global_position).slide(UP).normalized()
	if d.is_zero_approx():
		d = flat_aim()
	_push(f,q.p,q.at,d,1.0)
	voice.brittle(self,body.global_position,1.11,body)
	wake.append({"at":body.global_position,"d":d,"t":age})


func _listen(body: Bird) -> void:
	var best := Tuning.f("combo.bat.quiet")
	var chosen := {}
	var a := body.global_position
	for event: Dictionary in ear:
		if age-float(event.t)>=1.0 or float(event.t)<=float(body.route.event) or pecked.has(event.who):
			continue
		if body.prey!=0 and event.who!=body.prey:
			continue
		if spec.form=="nova" and event.kind!="cast":
			continue
		var emitter := instance_from_id(event.who) as Fighter
		if not valid(emitter,body.prey):
			continue
		var gap := a.distance_to(event.at)
		if gap>float(cfg.hearing_m):
			continue
		if spec.form in ["wall","rune"] and body.origin.distance_to(event.at)>float(cfg.wake_m):
			continue
		var score := float(event.loud)*(1.0-0.44*gap/float(cfg.hearing_m))
		if spec.form=="beam" and held>=0.0 and not jet.is_empty():
			score *= clampf((jet.dir as Vector3).dot((jet.from as Vector3).direction_to(event.at)),0.15,1.0)
		if score>best:
			chosen = event
			best = score
	if chosen.is_empty():
		if body.mode=="hunt":
			note("quiet",body.route.heard)
			body.mode = "roost"
			body.route.heard = 0
			body.destination = Vector3.INF
		return
	body.mode = "hunt"
	body.route.heard = chosen.who
	body.route.event = chosen.t
	body.destination = chosen.at
	body.route.listen = age+1.0
	note("heard",chosen.who)
	note("tracking",chosen.kind)
	if spec.form=="rune":
		trap.clear()
		body.until = age+float(cfg.flight_s)
	cue("prism_ray",body.global_position)


func advance(body: Bird,dt: float) -> void:
	if not body.route.pulse and spec.form in ["wall","raise","nova"]:
		var r := float(cfg.ring_m) if spec.form=="nova" else float(cfg.wake_m)
		for f: Fighter in others():
			if valid(f) and body.global_position.distance_to(skin_at(f,body.global_position))<=r:
				_cry(body,f)
				break
	if age>=body.route.listen:
		body.route.listen = age+0.067
		_listen(body)
	if body.mode=="roost":
		body.fly(body.origin,3.72,dt)
		return
	var here := body.global_position
	for f: Fighter in others():
		if not valid(f,body.route.heard) or pecked.has(f.get_instance_id()):
			continue
		var q := target_piece(body,f,false)
		if q.is_empty() or q.gap>float(cfg.beak_m) or not body.clear(here,q.at):
			continue
		if here.distance_to(body.destination)>0.98:
			break
		var d := here.direction_to(q.at)
		if d.is_zero_approx():
			d = body.axis
		if hit_body(f,q.p,q.at,d,budget*float(cfg.wing_k)*Tuning.f("combo.payload_share"),d*1.41,true):
			pecked[f.get_instance_id()] = true
			note("bat_bite",f.get_instance_id())
		body.retire("spent")
		return
	body.fly(body.destination,float(cfg.hunt_mps),dt)


func flock(dt: float) -> void:
	if not front.is_empty():
		_travel(dt)
	if age>=next_step:
		next_step = age+0.137
		for f: Fighter in others():
			if valid(f) and not f.in_air() and f.torso.linear_velocity.slide(UP).length()>=float(cfg.run_mps):
				_sound(f,f.torso.global_position,0.73,"step")
	ear = ear.filter(func(e):return age-float(e.t)<1.0)
	wake = wake.filter(func(e):return age-float(e.t)<0.19)
	if birds.is_empty() and spec.form=="rune":
		trap.clear()


func felt(school: String,at: Vector3,r: float,energy: float,from_at: Vector3) -> void:
	super(school,at,r,energy,from_at)
	# The perched familiar has no flight body until the deferred reply.
	if retired or school!="psychic" or spec.form!="imbue" or (coat<=0.0 and reply.is_empty()):
		return
	if is_instance_valid(source) and is_instance_valid(source.torso):
		var perch := _shoulder()
		if at.distance_to(perch)<=r and sees(at,perch):
			coat = 0.0
			reply.clear()
			note("unperched")


func gust(at: Vector3,r: float) -> void:
	if not front.is_empty() and at.distance_to(front.at)<=r:
		front.clear()
		note("dispersed")


func busy() -> bool:
	return super() or not front.is_empty() or not wake.is_empty()


func paint(out: Array) -> void:
	var t := 0.0 if quiet else age
	if not front.is_empty():
		Cry.arcs(out,front.at,front.d,float(cfg.front_m))
	for body: Bird in birds:
		var perch := body.mode=="roost"
		Cry.wings(out,body.global_position,body.face,t,perch,0.79 if body.small else 1.0)
		if not perch:
			Cry.arcs(out,body.global_position+body.face*0.68,body.face,0.287)
		elif spec.form in ["wall","rune","raise"]:
			var a := body.global_position
			var side := body.face.cross(UP)
			for i in 5:
				var d := side.rotated(UP,i*TAU/5.0)
				Line.line(out,a-UP*1.65+d*0.67,a-UP*1.14+d*0.36,0.089,Cry.MINT)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
		Cry.wings(out,_shoulder(),flat_aim(),t,true,0.67)
	if held>=0.0 and not jet.is_empty():
		Line.line(out,jet.from,jet.to,0.087,Cry.SKY,1.09)
	for p: Dictionary in wake:
		Cry.arcs(out,p.at,p.d,0.37+3.4*(age-float(p.t)))
