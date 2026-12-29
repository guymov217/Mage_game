extends "res://scripts/duel/pairs/night_draw.gd"
## Chaos chooses the approach, Shadow the landing. The player's position
## changes the odds. A moving light cannot reroll a released missile.
const Mist := preload("res://scripts/duel/pairs/mist_glass.gd")
const Forms := preload("res://scripts/duel/pairs/pair_forms.gd")
var clouds := []
var veils := {}
var veiled := {}
var next_read := 0.0
var sampled := Vector3.INF
var reply := {}
var puffs := {}
var scale_foot := Vector3.INF


static func opening(config: Dictionary,cast: int,seed_: int,lux: float,wearing := false) -> Dictionary:
	var die := VfxSeed.rng(cast,"dusk_draw",seed_)
	var dark := lux<Tuning.f("combo.chaos.shadow_lux")
	var from_dark := dark if die.randf()<float(config.bias) else not dark
	var dark_ids: Array = config.dark.duplicate()
	var lit_ids: Array = config.lit.duplicate()
	# The adaptive eye coat must be worn before an exposure. A gaze
	# on a turning attacker and a slow falling mark cannot guarantee
	# the same close, immediate sender reply as the other mantles.
	if wearing:
		dark_ids.erase("psychic")
		dark_ids.erase("gravity")
		lit_ids.erase("light")
	var id := Die.pick(dark_ids if from_dark else lit_ids,die)
	var hint_ := id if die.randf()<float(config.tell) else Die.pick(dark_ids+lit_ids,die,id)
	return {"id":id,"hint":hint_,"dark":from_dark,"lux":lux}


func _seed() -> void:
	if spec.form!="imbue" and ticket.is_empty():
		var point := source.torso.global_position
		if spec.form=="rune":
			var foot := ground(ev.lock_point+UP*0.2)
			if foot.is_finite():
				point = foot + UP*0.12
		_roll(point)


func _roll(at: Vector3) -> void:
	sampled = at
	ticket = opening(cfg,cast_id,home.room.seed_of(),Plot.lux(self,at),spec.form=="imbue")
	hint = ticket.hint


func release_look() -> Dictionary:
	_seed()
	var tint := PINK if hint.is_empty() else Die.color(hint)
	return {"chunks":[PINK,Night.INK[0],tint],"sparks":[],"light":Color.BLACK,"n":13}


func start() -> void:
	add_to_group(&"pair_conceals_trace")
	_setup()
	if spec.form=="wall":
		scale_foot = ground(ev.lock_point+UP*0.2)
	if spec.form=="imbue":
		set_meta(&"unrolled_coat",spec.duration_s)
		court.hits.landed.connect(_on_coat)
		cue("orb_seat",ev.tip)
	else:
		_open()


func _open() -> void:
	note("sampled_lux",ticket.lux)
	note("dark_draw",ticket.dark)
	cue("mud_out",sampled)
	_delegate(ticket.id)


func _on_coat(h: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
	if retired or awake or coat<=0.0 or f!=source or not is_instance_valid(part) or not f.alive or h.kind=="burn" or h.momentum()<=0.0:
		return
	if h.caster_id==source.slot and not h.has_meta(&"attacking_creature"):
		return
	# Remember the actual impact and the light now. Start the chosen
	# actor only outside the contact queue. No synthetic second hit.
	set_meta(&"unrolled_coat",0.0)
	note("shed",part)
	var sender := Forms.coat_hit(h,part.global_position)
	for foeman: Fighter in others():
		if not Forms.coat_from(foeman,sender) or (foeman is Creature and int(foeman.memory.get("summoner",-1))==source.slot) or (not foeman is Creature and friend(foeman)):
			continue
		_roll(f.torso.global_position)
		reply = {"hit":h,"part":part,"source":foeman.get_instance_id()}
		break


func _travel(dt: float) -> void:
	if spec.form!="imbue" or awake or retired:
		return
	if not reply.is_empty():
		var saved := reply
		reply = {}
		if not is_instance_valid(saved.part) or not source.alive or not is_instance_id_valid(int(saved.source)):
			return
		note("tell",hint)
		_open()
		if is_instance_valid(actor):
			var answer: Callable = actor.get_meta(&"dusk_reply",Callable())
			if answer.is_valid():
				actor.remove_meta(&"dusk_reply")
				answer.call(saved.hit,saved.part)
			actor.coat = 0.0
		return
	if coat<=0.0:
		return
	if is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		set_meta(&"unrolled_coat",0.0)
		_roll(source.torso.global_position)
		note("tell",hint)
		_open()
		# The live holder reaches the native sleeve's normal grab path.
		# It cannot turn into a blow from an unrelated bystander.
		if is_instance_valid(actor):
			actor.coat = minf(actor.coat,dt*2.5)
	else:
		set_meta(&"unrolled_coat",maxf(0.0,coat-dt))


func caught(q: Dictionary,gate: bool) -> bool:
	# The rolled marker or mouth has its own cue. A Ward pointed at
	# either the approach or the exit can close this one Bolt.
	if retired or spec.form!="bolt":
		return retired
	var at: Vector3 = q.at
	var centre: Vector3 = q.exit if gate else at+UP*1.94
	var reach := float(q.span if gate else q.r)
	for f: Fighter in others():
		if f is Creature or friend(f) or DuelDodge.passing(f) or not is_instance_valid(f.torso):
			continue
		var p := f.torso.global_position
		if flat_gap(f,at)>reach or not sees(centre,p):
			continue
		if gate:
			var delta := p-centre
			if delta.dot(q.dir)<=0.11 or absf(delta.y)>1.73 or absf(delta.dot(q.axis))>reach or delta.slide(UP).normalized().dot(q.dir)<0.47:
				continue
		elif not actor._clear(q,p):
			continue
		if warded(f,ev.tip.direction_to(p),p,"chaos") or (gate and warded(f,centre.direction_to(p),p,"chaos")):
			note("caught_roll",f.get_instance_id())
			return true
	return false


func _landed(f: Fighter) -> void:
	if not retired and is_instance_valid(f) and is_instance_valid(f.torso) and struck.has(f.get_instance_id()) and not puffs.has(f.get_instance_id()):
		var at := f.torso.global_position
		if f is Creature:
			at = skin_at(f,ev.tip)
		puffs[f.get_instance_id()] = true
		clouds.append({"at":at,"armed":age,"r":float(cfg.puff_m),"end":age+float(cfg.puff_s)})
		note("puff",at)
		# Existing controls on the selected actor take precedence. Only
		# damage-only rolls can spend the immunity gate on this dimming.
		if ticket.id not in ["earth","gravity"]:
			veiled[f.get_instance_id()] = true
	super(f)


func _matches(at: Vector3,r: float) -> bool:
	for q: Dictionary in clouds:
		if Mist.near(self,q,at,r):
			return true
	return super(at,r)


func step(dt: float) -> void:
	super(dt)
	if retired:
		return
	if not clouds.is_empty():
		for f: Fighter in others():
			if not struck.has(f.get_instance_id()):
				veiled[f.get_instance_id()] = true
	Mist.tick(self)


func over() -> bool:
	return reply.is_empty() and coat<=0.0 and clouds.is_empty() and veils.is_empty() and super()


func hides_trace(viewer: Wizard,author: Wizard) -> bool:
	return Mist.hides(self,viewer,author)


func obscures(a: Vector3,b: Vector3) -> bool:
	return Mist.blocks(self,a,b) or super(a,b)


func lit_segment(a: Vector3,b: Vector3,width: float,skin: Fighter) -> void:
	Mist.blocks(self,a,b,width,true)
	super(a,b,width,skin)


func felt(school: String,at: Vector3,r: float,energy: float,from: Vector3) -> void:
	if school=="light":
		Mist.blocks(self,at,at,r,true)
	super(school,at,r,energy,from)


func gust(at: Vector3,r: float) -> void:
	Mist.blocks(self,at,at,r,true)
	# Wind can scatter a landed roll. The travelling Chaos body keeps
	# its course even when a native stone would turn in a crosswind.
	var paths := []
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.school=="chaos":
			paths.append([p,p.vel])
	super(at,r)
	for row: Array in paths:
		if row[0].in_flight():
			row[0].vel = row[1]


func retire() -> void:
	set_meta(&"unrolled_coat",0.0)
	reply.clear()
	clouds.clear()
	Mist.release(self,true)
	super()


func _exit_tree() -> void:
	Mist.release(self,true)


func _marks(out: Array) -> void:
	var x := flat_aim().cross(UP)
	if coat>0.0 and ticket.is_empty() and is_instance_valid(source.torso):
		for i in 20:
			var a := TAU*i/20.0
			var axis := flat_aim()*cos(a)+x*sin(a)
			var at := source.torso.global_position + axis*0.42 + UP*0.16*cos(a*3.0)
			out.append(VoxelShape.cube(at,0.117,Night.INK[1] if i%4 else PINK,0.0))
	if ticket.is_empty():
		return
	if age < end_at:
		var span := clampf(age/float(cfg.fade_s),0.0,1.0)
		for i in 29:
			var u := i/28.0
			var ink := Die.color(hint).lerp(Night.INK[0],smoothstep(1.0-u,1.27-u,span))
			var at := ev.tip+ev.aim_dir*(0.51+u*1.83)+UP*sin(u*TAU)*0.11
			out.append(VoxelShape.cube(at,0.114*(1.0-0.69*u),ink,0.19))
	if spec.form=="wall" and is_instance_valid(actor) and not actor.retired:
		var centre := scale_foot
		if centre.is_finite():
			# A tilted balance arm. The lower weight identifies the
			# chosen family even in monochrome and with motion reduced.
			var sign_ := -1.0 if ticket.dark else 1.0
			for i in range(-20,21):
				var u := i/20.0
				var at := centre + UP*(2.69+0.56*u*sign_) + x*2.33*u
				out.append(VoxelShape.cube(at,0.157,Night.INK[0] if i%3 else PINK,0.12))
				if absi(i)==20:
					for j in 7:
						out.append(VoxelShape.cube(at-UP*j*0.102,0.102,Night.INK[1],0.0))
					out.append(VoxelShape.cube(at-UP*0.74,0.44 if u*sign_<0.0 else 0.21,Die.color(ticket.id),0.24))
	Mist.draw(out,self,0.0 if quiet else age,0)
