extends "res://scripts/duel/pairs/red_shutter.gd"
## Blood supplies the wet dart, coat and curtain. The dog follows real
## wounds, not aim locks, copies or visibility labels. Stone still blocks.
const Dog := preload("res://scripts/duel/pairs/field_runner.gd")
const GateTrail := preload("res://scripts/duel/pairs/scent_gate.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const FANG := Color("ffdcad")
var pets := []
var born := false
const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")
var pending_scents := []
var red_marks := {}
var pending_hunt := {}


func start() -> void:
	lasting = true
	super()


func can_bite(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(f) or not f.alive or f==source or not eligible(f) or Suture.friendly(self,f):
		return false
	if single!=0 and f.get_instance_id()!=single:
		return false
	return left_for(f)>0.09 and (not f is Creature or int(f.memory.get("summoner",-1))!=source.slot)


func supports(f: Fighter) -> bool:
	return can_bite(f) and not struck.has(f.get_instance_id())


func _needle(dir: Vector3,k: float) -> void:
	var count := thrown.size()
	super(dir,k)
	if thrown.size()>count:
		var p: SolidPieces.Piece = thrown.back()
		p.wet = float(Grammar.element("blood").wet)


func _land(p: SolidPieces.Piece,hit: Dictionary) -> void:
	super(p,hit)
	if not retired and not born and told.has("spent") and not told.has("ward"):
		_call(told.spent+hit.normal*0.12)


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Wizard and supports(source.grabbed_by.f):
		counters.append(coat_grab(source.grabbed_by.f,source.torso.global_position))
		coat = 0.0
		note("shed")
	super()


func _call(a: Vector3,only := 0) -> void:
	if born or retired or not a.is_finite() or not pending_hunt.is_empty():
		return
	pending_hunt = {"at":a,"id":only}


func _unfold() -> void:
	var a: Vector3 = pending_hunt.at
	var single: int = pending_hunt.id
	pending_hunt.clear()
	var foot := ground(a)
	if not foot.is_finite() or not sees(a+UP*0.053,foot+UP*0.116):
		return
	var body := Dog.new()
	if not body.unfold(self,foot,flat_aim(),float(cfg.pet_s),single,false,float(cfg.hp)*Tuning.f("combo.payload_share")):
		body.free()
		return
	born = true
	body.ready_at = age+float(cfg.sniff_s)
	body.route = {"door":{},"tracking":0,"last":Vector3.INF,"stamp":-1.0,"turn":0.0,"scent":0}
	if told.has("sealed"):
		body.retire("sealed")
		return
	cue("rain_blown",foot)
	note("hound",body.get_instance_id())


func nova() -> void:
	_call(feet_point()+flat_aim()*0.83)
	super()


func raise() -> void:
	_call(feet_point()+flat_aim().cross(UP)*0.86)
	super()


func spray(dt: float) -> void:
	super(dt)
	if not jet.is_empty() and not is_instance_valid(jet.hit.get("fighter")) and blocked.is_empty():
		_call(jet.to)


func receive(f: Fighter,p: VoxelPart,at: Vector3,dir: Vector3) -> void:
	if not supports(f) or not is_instance_valid(p) or p.fighter!=f:
		return
	var look := {"kind":"plaster","colors":INK,"fill":0.138,"size":0.064,"emit":0.13,"climb_s":0.11,"burn_s":0.23,"linger_s":0.42}
	var h := point(f,p,at,dir,look)
	if h==null:
		return
	h.set_meta(&"depth_k",minf(0.48,by_size("depth")*Tuning.f("blood.power")))
	h.set_meta(&"hound_cut",get_instance_id())
	SpellHits.set_edge(h,h.velocity.normalized().cross(UP).normalized()*0.135)
	note("pressure",f.get_instance_id())
	note("cut",p)
	if f is Creature and trial_id>0:
		pending_scents.append(Arrival.ticket(self,h,f,p))
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
		note("sender",f)
	if spec.form!="wall":
		_call(at,f.get_instance_id() if spec.form=="imbue" else 0)


func _confirmed(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	if retired or h.get_meta(&"hound_cut",-1)!=get_instance_id() or not can_bite(f) or not is_instance_valid(p):
		return
	if Tissue.tissue(result,p) and f is Creature:
		red_marks[f.get_instance_id()] = age+float(cfg.track_s)
	if spec.form=="wall" and not born and _bleeds(f):
		_call(p.global_position)


func _bleeds(f: Fighter) -> bool:
	if float(red_marks.get(f.get_instance_id(),0.0))>age:
		return true
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.stone or SpellHits.cauterized(p) or p.has_meta(&"rime_stump"):
			continue
		if p.bleed>0.0 or p.artery>0.0:
			return true
	return false


func _trace(body: Dog) -> Fighter:
	var best := float(cfg.seek_m)
	var goal: Fighter
	for f: Fighter in others():
		if not can_bite(f,body.prey) or not _bleeds(f):
			continue
		var floor_book := home.get_node_or_null("PairedBlood") as Node
		if is_instance_valid(floor_book) and not floor_book.ruby_beds.is_empty() and floor_book.sealed_spill(ground(f.torso.global_position)):
			continue
		var gap := body.global_position.distance_to(f.torso.global_position)
		if gap<best:
			best = gap
			goal = f
	return goal


func _tear(body: Dog,q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not can_bite(f,body.prey) or p.missing or p.severed or p.fighter!=f:
		return
	var d := ((q.at as Vector3)-body.global_position).slide(UP).normalized()
	if d.is_zero_approx():
		d = body.face
	if warded(f,d,q.at,"beasts"):
		body.retire("repelled")
		return
	var k := Tuning.f("combo.payload_share")/Tuning.f("blood.power")
	var h := blow(f,p,q.at,d,budget*float(cfg.bite_k)*k,"beasts","cut")
	if h==null:
		return
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.bite_pit_m)*sqrt(clampf(spec.power*k,0.28,1.04)))
	if spec.form!="imbue":
		var look := Etch.pay(false)
		look.colors = INK
		pay_off(f,d,float(cfg.bite_push_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	note("bite",p)
	note("pressure",f.get_instance_id())
	cue("impact_air_body",q.at)
	splash(q.at,UP,11,2.32,0.074,INK,0.19)
	body.retire("spent")


func _prowl(body: Dog,dt: float) -> void:
	if not is_instance_valid(body) or body.dead:
		return
	if age>=body.until:
		body.retire("expired")
		return
	var f := _trace(body)
	var id := f.get_instance_id() if is_instance_valid(f) else 0
	if id!=body.route.scent:
		body.route.scent = id
		body.route.door.clear()
		body.route.tracking = 0
		note("lost" if id==0 else "scent",id)
	if id!=0:
		GateTrail.observe(self,body,f)
	if age<body.ready_at:
		return
	var at := body.global_position
	# Only the tracked body can take a hunting lunge. A healthy
	# bystander beside the trail should not hide the intended ankle.
	var owner_lock := body.prey
	if id!=0:
		body.prey = id
	var q := body.target(float(cfg.bite_m) if id!=0 else float(cfg.bump_m),false)
	body.prey = owner_lock
	if not q.is_empty():
		_tear(body,q)
		return
	var goal := GateTrail.step(self,body)
	if not goal.is_finite():
		if id!=0:
			goal = f.torso.global_position
		else:
			body.route.turn += dt*1.57
			goal = body.origin+flat_aim().rotated(UP,body.route.turn)*0.96
	var delta := (goal-body.global_position).slide(UP)
	if delta.length()<0.062:
		return
	body.face = delta.normalized()
	var stride := float(cfg.run_mps if id!=0 else cfg.wander_mps)*dt
	var next := body.floor_at(at+delta.limit_length(stride))
	if not next.is_finite() or absf(next.y-at.y)>0.142 or not body.clear_line(at+UP*0.13,next+UP*0.13):
		return
	body.move_and_collide(next-at)
	body.path += (at-body.global_position).slide(UP).length()
	body.trace(0.31)


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	for mark: Dictionary in pending_scents.duplicate():
		var landed := Arrival.outcome(self,mark)
		if landed == 0:
			continue
		pending_scents.erase(mark)
		if landed > 0 and can_bite(mark.f):
			red_marks[mark.f.get_instance_id()] = age+float(cfg.track_s)
	if spec.form=="wall" and not born and age>=float(cfg.arm_s):
		for q: Dictionary in line:
			for item: Array in near(q.at+UP*0.681,q.r):
				if can_bite(item[0]) and _bleeds(item[0]):
					_call(q.at)
	if not pending_hunt.is_empty():
		_unfold()
	for body: Dog in pets.duplicate():
		_prowl(body,dt)


func repel(body: Dog) -> void:
	body.retire("scared")


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired:
		return
	if school=="life":
		if is_instance_valid(casting_arm()):
			close_price(at,r,"sealed")
		if told.has("sealed"):
			if spec.form=="beam" and ev.held_fn.is_valid():
				var pen := ev.held_fn.get_object() as Caster
				if pen!=null and pen.beam_state().get("ev")==ev:
					pen.beam_state().clear()
			if not born:
				retire()
				return
		for f: Fighter in others():
			if brushes(f,at,r)!=null:
				red_marks.erase(f.get_instance_id())
	elif school=="psychic":
		for body: Dog in pets.duplicate():
			var a := body.global_position+UP*0.256
			if at.distance_to(a)<=r and body.clear_line(a,at):
				repel(body)


func busy() -> bool:
	return super() or not pets.is_empty() or not pending_hunt.is_empty()


func retire() -> void:
	super()
	pending_hunt.clear()
	for body: Dog in pets.duplicate():
		if is_instance_valid(body):
			body.retire()


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if calm else age
	if held>=0.0 and not jet.is_empty():
		# A fine pulsing edge traces the dark scent trail.
		var edge: Vector3 = jet.dir.cross(UP).normalized()*0.069
		for band: int in 9:
			var a0: Vector3 = jet.from.lerp(jet.to,band/9.0)+edge
			var a1: Vector3 = jet.from.lerp(jet.to,(band+1)/9.0)+edge
			Etch.line(out,a0,a1,0.081,INK[3],1.21)
			out.append(VoxelShape.cube(a0.lerp(a1,fposmod(t*1.9,1.0)),0.094,Color("ffefc9"),1.05))
	for body: Dog in pets:
		var d := body.face
		var side := d.cross(UP)
		var beat := 0.0 if calm else sin(body.path*6.73)
		var a := body.global_position+UP*(0.301+absf(beat)*0.053)
		for i in range(6):
			var rib := a+d*(0.223-i*0.094)
			out.append(VoxelShape.cube(rib,0.258 if i in [1,2,3,4] else 0.193,INK[1],0.0))
			out.append(VoxelShape.cube(rib+UP*0.078,0.152,INK[2],0.0))
		var head := a+d*0.279-UP*(0.071+sin(t*9.71)*0.041)
		out.append(VoxelShape.cube(head,0.246,INK[2],0.0))
		var snout := head+d*0.178-UP*0.055
		Etch.line(out,head,snout,0.137,INK[1])
		out.append(VoxelShape.cube(snout,0.116,INK[0],0.0))
		for s: float in [-1.0,1.0]:
			var eye := head+side*0.081*s+d*0.091+UP*0.047
			out.append(VoxelShape.cube(eye,0.052,FANG,0.93))
			Etch.line(out,eye-d*0.139,eye+side*s*0.081-d*0.247-UP*0.173,0.101,INK[0])
			for j: int in [-1,1]:
				var hip := a+side*s*0.119+d*j*0.153
				Etch.line(out,hip,hip+d*j*s*beat*0.156-UP*0.269,0.079,INK[1])
		Etch.line(out,a-d*0.239,a-d*0.56+UP*0.234+side*beat*0.121,0.077,INK[3])
		for i: int in body.wake.size():
			out.append(VoxelShape.cube(body.wake[i]+UP*0.061,0.036+i*0.004,INK[2],0.39))
