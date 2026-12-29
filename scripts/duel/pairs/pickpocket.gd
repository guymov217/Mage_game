extends "res://scripts/duel/pairs/pair_forms.gd"
## Telekinesis picks a single wrist. Space moves its actual weapon,
## never the person. A new owner, a switched hand or Arcane wins the race.
const Claim := preload("res://scripts/duel/pairs/pick_claim.gd")
const Pin := preload("res://scripts/duel/pairs/wand_fastener.gd")
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const Line := preload("res://scripts/duel/pairs/wing_etch.gd")
const VIOLET := Color("bd83ff")
const PALM := Color("6b3f9a")
var pulls := {}
var trails := []
var posts := []
var jet := {}
var reply := {}
var gate := Vector3.INF
var guard := {}
var next_read := 0.0
var moved := {}
var quiet := false


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[VIOLET,Lip.JADE],"sparks":[Lip.SALT],"light":VIOLET,"n":9}


func _eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or not f.alive or f==source or not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func _held(f: Fighter) -> Dictionary:
	var wiz := Pin.wizard_of(self,f)
	if not is_instance_valid(wiz):
		return {}
	var side := wiz.wand_side()
	var wand := wiz.held_wand()
	if not is_instance_valid(wand) or wand.holder!=f or wand.freeze or wand.chain_links.size()>0 or is_instance_valid(wand.chain_parent):
		return {}
	var fore: VoxelPart = f.arm[side].fore
	if not is_instance_valid(fore) or fore.severed or fore.missing or fore.freeze:
		return {}
	return {"w":wand,"f":f,"side":side,"wiz":wiz,"p":fore,"own":wand==wiz._wand}


func _free(w: Weapon) -> bool:
	if not is_instance_valid(w) or not w.is_inside_tree() or not court.is_ancestor_of(w) or w.is_queued_for_deletion() or w.freeze or is_instance_valid(w.holder):
		return false
	if w.stuck!=null or w.welded or w.chain_links.size()>0 or is_instance_valid(w.chain_parent):
		return false
	for key: StringName in [&"ord_scavenged",&"pinch_transit",&"slip_recall",&"hour_debris",&"ord_loose_measure",&"mixed_throw",&"catcher_hold",&"volley"]:
		if w.has_meta(key):
			return false
	return true


func _drop(at: Vector3,number := 0) -> Vector3:
	var toward := source.torso.global_position
	var direction := flat_aim()
	var length := float(cfg.pile_m) if spec.form=="nova" else Tuning.f("combo.pickpocket.drop_m")
	var side := (0.24 if number%2==0 else -0.24)*float(ceili(number*0.5))
	var point := toward+direction*length+direction.cross(UP)*side
	var delta := (point-at).slide(UP)
	# Only a transfer back towards the caster can exceed the ordinary cap.
	if delta.dot((toward-at).slide(UP))<=0.0 or point.distance_to(toward)>at.distance_to(toward):
		point = at+delta.limit_length(Tuning.f("combo.disarm_max_m"))
	var spot := ground(point)
	if not spot.is_finite():
		return Vector3.INF
	var out := spot+UP*0.59
	if not sees(toward,out):
		return Vector3.INF
	var q := PhysicsShapeQueryParameters3D.new()
	var orb := SphereShape3D.new()
	orb.radius = 0.34
	q.shape = orb
	q.collision_mask = MASK
	q.transform = Transform3D(Basis.IDENTITY,out)
	return out if get_world_3d().direct_space_state.intersect_shape(q,1).is_empty() else Vector3.INF


func _warning(f: Fighter,side: String,p: VoxelPart,wet: bool) -> float:
	if wet or not f.hand_works(side) or p.hanging or p.fractured:
		return 0.0
	# An actual dry two-hand brace buys a longer Arcane / swap window.
	var braced := f.two_handed and f.two_side==side and f.hand_works(f.two_off())
	return Tuning.f("combo.pickpocket.pull_s")*(1.45 if braced else 1.0)


func _attempt(f: Fighter,p: VoxelPart,from: Vector3,way: Vector3,number := 0) -> void:
	if not _eligible(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return
	var id := f.get_instance_id()
	if pulls.has(id) or (struck.has(id) and spec.form!="beam"):
		return
	var d := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f,d,p.global_position,"telekinesis"):
		return
	var item := _held(f)
	if not item.is_empty():
		var hand: VoxelPart = item.p
		if hand.global_position.distance_to(p.global_position)<=Tuning.f("telekinesis.reach") and sees(from,hand.global_position):
			p = hand
		else:
			item.clear()
	if not sees(from,p.global_position):
		return
	var at := p.global_position
	var old := struck.has(id)
	var h: HitEvent
	if not old:
		var kg := float(item.w.mass) if not item.is_empty() else 0.0
		var amount := maxf(Tuning.f("combo.min_body_impact"),budget*float(cfg.hit_k)+minf(kg*2.0,budget*0.08))
		h = blow(f,p,at,d,amount,"telekinesis")
		if h==null:
			return
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		# Grip the wand only. A full-body grip would give its owner
		# recovery immunity before this wrist ring can finish.
		var motion := "telekinesis" if item.is_empty() else "space"
		if not item.is_empty():
			h.set_meta(&"mark_motion",motion)
		eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power),0.55,1.09))
		var style := {"kind":"plaster","colors":[VIOLET,PALM,Lip.JADE],"emit":0.62,"fill":0.13,"climb_s":0.12,"burn_s":0.17,"linger_s":0.35}
		var flat := d.slide(UP).normalized()
		pay_off(f,flat if not flat.is_zero_approx() else flat_aim(),float(cfg.push_mps)*clampf(sqrt(spec.power),0.63,1.0)/maxf(0.1,Tuning.f("knockback.gain_hit")),style,motion)
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)
		_flash(at,at,d)
	if item.is_empty() or f.fixed_hand[item.side] or item.wiz.hauled.has(item.side):
		return
	if old and not moved.has(item.w.get_instance_id()):
		return
	var exit := _drop(at,number)
	if not exit.is_finite():
		note("blocked_exit")
		return
	var wet := is_instance_valid(Matter.current) and float(Matter.current.read(p).wet)>=float(cfg.wet_grip)
	var window := _warning(f,item.side,p,wet)
	item.merge({"h":h,"paid":old,"from":from,"dir":d,"at":at,"exit":exit,"born":age,"end":age+window})
	pulls[id] = item
	cue("hand_close",at)
	note("ring",item.w)


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not pulls.has(f.get_instance_id()):
		return
	var q: Dictionary = pulls[f.get_instance_id()]
	if q.h==h and q.p==p:
		q.paid = not res.get("blocked",false) and not res.get("cocoon",false) and float(res.get("dmg",0.0))>0.0
		if not q.paid:
			pulls.erase(f.get_instance_id())


func _flash(a: Vector3,b: Vector3,d: Vector3) -> void:
	trails.append({"a":a,"b":b,"d":d,"born":age})
	if trails.size()>19:
		trails.pop_front()


func _pass(w: Weapon,at: Vector3,dest: Vector3) -> void:
	w.global_position = dest
	w.linear_velocity = -UP*0.47
	w.angular_velocity = flat_aim().cross(UP)*1.82
	w.sleeping = false
	w.reset_physics_interpolation()
	moved[w.get_instance_id()] = true
	_flash(at,dest,flat_aim())
	cue("brand_clang",dest)
	note("deposited",w)
	note("deposit",dest)


func _pull(id: int) -> void:
	var q: Dictionary = pulls[id]
	if not is_instance_valid(q.f) or not _eligible(q.f) or not is_instance_valid(q.w) or not is_instance_valid(q.p) or not is_instance_valid(q.wiz):
		pulls.erase(id)
		return
	var f: Fighter = q.f
	var w: Weapon = q.w
	var p: VoxelPart = q.p
	if f.weapons.get(q.side)!=w or w.holder!=f or f.fixed_hand[q.side] or w.freeze or p.severed or p.missing or q.wiz.hauled.has(q.side):
		pulls.erase(id)
		note("slipped",id)
		return
	if (spec.form=="beam" and held<0.0) or p.global_position.distance_to(q.at)>float(cfg.tear_m) or not sees(q.from,p.global_position) or warded(f,q.dir,p.global_position,"telekinesis"):
		pulls.erase(id)
		note("escaped",id)
		return
	if age<float(q.end) or not q.paid:
		if age>float(q.end)+float(cfg.receipt_s):
			pulls.erase(id)
		return
	pulls.erase(id)
	if Knockback.guarded(f) or not sees(source.torso.global_position,q.exit) or not ground(q.exit).is_finite():
		return
	if not RuneTrap.claim_control(f,float(cfg.immunity_s)):
		note("immune")
		return
	var point := w.global_position
	if f.release(q.side)!=w:
		return
	if q.own:
		Claim.lease(f,w,q.side)
	_pass(w,point,q.exit)
	note("plucked",id)


func _ray(a: Vector3,d: Vector3,number := 0) -> void:
	var h := SpellPhysics.beam_contact(a,a+d*float(cfg.beam_m),source)
	if h.is_empty() or a.distance_to(h.at)>float(cfg.beam_m):
		return
	var f: Fighter = h.get("fighter")
	if not _eligible(f) or warded(f,d,h.at,"telekinesis") or h.get("ward",false):
		return
	_attempt(f,h.get("part"),a,d,number)


func bolt() -> void:
	_ray(ev.tip,ev.aim_dir)


func burst() -> void:
	for i: int in [0,1,-1]:
		_ray(ev.tip,ev.aim_dir.rotated(UP,i*deg_to_rad(float(cfg.fan_deg))),abs(i)+(1 if i<0 else 0))


func nova() -> void:
	var from := source.torso.global_position
	var count := 0
	for item: Array in near(from,float(cfg.nova_m)):
		if not _eligible(item[0]):
			continue
		var p: VoxelPart = item[2]
		_attempt(item[0],p,from,from.direction_to(p.global_position),count)
		count += 1


func wall() -> void:
	posts = row(int(cfg.wall_n),float(cfg.half_m))


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite() and sees(ev.tip,spot+UP*0.17):
		set_trap(spot,float(cfg.rune_m))


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP):
		gate = at+UP*1.04
		cue("charge_hum_rise",gate)


func imbue() -> void:
	guard = _held(source)
	set_coat(_shed)


func _shed(h: HitEvent,_p: VoxelPart) -> void:
	reply = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if not guard.is_empty():
		if not is_instance_valid(guard.w) or not guard.own or not is_instance_valid(guard.wiz):
			guard.clear()
		elif guard.w.holder!=source:
			var w: Weapon = guard.w
			if _free(w) and Claim.catch_wand(source,w,guard.side):
				_flash(guard.at if guard.has("at") else source.torso.global_position,w.global_position,flat_aim())
				note("recalled",w)
			guard.clear()
			coat = 0.0
		elif coat<=0.0:
			guard.clear()
		else:
			guard.at = guard.w.global_position
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for item: Array in near(reply.at,float(cfg.coat_m)):
		if _eligible(item[0]) and coat_from(item[0],reply):
			var point: Vector3 = item[2].global_position
			_attempt(item[0],item[2],reply.at,reply.at.direction_to(point))
			break
	reply.clear()


func _loose() -> bool:
	if trap.is_empty() or age<float(trap.arm):
		return false
	for f: Fighter in others():
		if not _eligible(f) or f is Creature:
			continue
		var wiz := Pin.wizard_of(self,f)
		if not is_instance_valid(wiz) or not _free(wiz._wand):
			continue
		var w := wiz._wand
		var pos := w.global_position
		if pos.distance_to(trap.at)>float(cfg.rune_m) or not sees(trap.at+UP*0.11,pos):
			continue
		var exit := _drop(pos)
		if not exit.is_finite():
			continue
		Claim.lease(f,w,w.last_side if w.last_side in ["L","R"] else "R")
		_pass(w,pos,exit)
		trap.clear()
		note("swallowed",w)
		return true
	return false


func _catch(dt: float) -> void:
	if is_instance_valid(Combat.current):
		for item: Variant in Combat.current.loose_weapons.duplicate():
			if not item is Weapon or not _free(item):
				continue
			var w: Weapon = item
			var at := w.global_position
			if w.linear_velocity.length()<1.33 or Geometry3D.get_closest_point_to_segment(gate,at-w.linear_velocity*dt,at).distance_to(gate)>float(cfg.catch_m):
				continue
			var exit := _drop(at)
			if not exit.is_finite() or not sees(gate,at):
				continue
			var own := Pin.wizard_of(self,source)
			if is_instance_valid(own) and w==own._wand and Claim.catch_wand(source,w,own.wand_side()):
				_flash(at,w.global_position,flat_aim())
				note("caught",w)
			else:
				var owner_: Wizard
				for caster: Wizard in court.wizards:
					if is_instance_valid(caster) and caster._wand==w:
						owner_ = caster
						break
				if owner_!=null:
					if not _eligible(owner_.f):
						continue
					Claim.lease(owner_.f,w,w.last_side if w.last_side in ["L","R"] else "R")
					_pass(w,at,exit)
				elif own!=null and own.wand_side()=="R" and own.held_wand()==own._wand and source.weapons.get("L")==null and source.pick_up("L",w):
					_flash(at,w.global_position,flat_aim())
					note("caught",w)
				else:
					_pass(w,at,exit)
			gate = Vector3.INF
			return
	for piece: SolidPieces.Piece in court.solid.live():
		if not piece.in_flight() or piece.energy or piece.caster==source or piece.mass_kg>float(cfg.limit_kg) or piece.has_meta(&"pick_return"):
			continue
		var pos := Geometry3D.get_closest_point_to_segment(gate,piece.prev,piece.pos)
		if pos.distance_to(gate)>float(cfg.catch_m)+piece.radius or not sees(gate,pos):
			continue
		var out := source.torso.global_position+flat_aim()*0.87+flat_aim().cross(UP)*0.38
		if not sees(source.torso.global_position,out):
			return
		piece.set_meta(&"pick_return",true)
		piece.pos = out
		piece.prev = out
		piece.state = SolidPieces.LOOSE
		piece.vel = flat_aim()*0.39-UP*0.51
		piece.g = 9.8
		piece.g_after = 0.0
		_flash(pos,out,flat_aim())
		note("caught",piece.id)
		gate = Vector3.INF
		return


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	_answer()
	jet = stream(dt) if held>=0.0 else {}
	if age>spec.duration_s:
		gate = Vector3.INF
		posts.clear()
	if gate.is_finite() and age>=float(cfg.arm_s):
		_catch(dt)
	if age>=next_read:
		next_read = age+float(cfg.scan_s)
		if not jet.is_empty():
			_ray(jet.from,jet.dir)
		if not trap.is_empty() and not _loose():
			var f := sprung(true)
			if _eligible(f):
				var foot: Vector3 = trap.at
				_attempt(f,leg(f),foot+UP*0.11,flat_aim())
				if struck.has(f.get_instance_id()):
					trap.clear()
		if not posts.is_empty() and age>=float(cfg.arm_s):
			for post: Vector3 in posts:
				for item: Array in near(post+UP,float(cfg.wall_m)):
					_attempt(item[0],item[2],post+UP,flat_aim())
		if gate.is_finite() and age>=float(cfg.arm_s):
			for item: Array in near(gate,float(cfg.raise_m)):
				_attempt(item[0],item[2],gate,flat_aim())
	for id: int in pulls.keys():
		_pull(id)
	trails = trails.filter(func(q):return age-float(q.born)<float(cfg.flash_s))


func arcane(at: Vector3,r: float) -> void:
	if retired:
		return
	for id: int in pulls.keys():
		var q: Dictionary = pulls[id]
		if q.at.distance_to(at)<=r+0.21 or q.exit.distance_to(at)<=r+0.21 or Geometry3D.get_closest_point_to_segment(at,q.from,q.at).distance_to(at)<=r:
			pulls.erase(id)
			note("sealed",id)
			if spec.form=="beam":
				held = -1.0
	if gate.is_finite() and gate.distance_to(at)<=r+float(cfg.catch_m):
		gate = Vector3.INF
		note("sealed")
	if not trap.is_empty() and trap.at.distance_to(at)<=r+0.31:
		trap.clear()
		note("sealed")
	for post: Vector3 in posts.duplicate():
		if (post+UP).distance_to(at)<=r+0.36:
			posts.erase(post)
			note("sealed")
	if coat>0.0 and source.torso.global_position.distance_to(at)<=r+0.76:
		guard.clear()
		coat = 0.0
		note("sealed")


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at,trap.at,trap.r):
		return trap.at
	for post: Vector3 in posts:
		if near_flat(at,post,float(cfg.wall_m)):
			return post
	return Vector3.INF


func busy() -> bool:
	return not pulls.is_empty() or not posts.is_empty() or not reply.is_empty() or gate.is_finite() or not trails.is_empty()


func retire() -> void:
	super()
	held = -1.0
	coat = 0.0
	guard.clear()
	trap.clear()
	pulls.clear()
	trails.clear()
	reply.clear()
	posts.clear()
	gate = Vector3.INF


func _exit_tree() -> void:
	retire()
	super()


func _palm(out: Array,at: Vector3,axis: Vector3,u: float,k: float) -> void:
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	var up := side.cross(axis)
	var mid := at+axis*(0.11+u*0.063)*k
	for i in range(-2,3):
		Line.line(out,mid+side*i*0.044*k,mid+(side*i*0.047+up*0.11)*k,0.057*k,PALM,0.47)
	for j in range(-2,2):
		var h := 0.096+0.017*(2-absi(j))
		var root := mid+side*(j+0.5)*0.061*k+up*0.11*k
		var tip := root+(up*h+axis*0.071*u)*k
		Line.line(out,root,tip,0.048*k,VIOLET,0.78)
		var claw := tip+(axis*(0.061+u*0.052)+up*(0.049-u*0.14))*k
		Line.line(out,tip,claw,0.043*k,VIOLET,0.71)
		out.append(VoxelShape.cube(claw,0.047*k,Lip.SALT,0.83))
	Line.line(out,mid+side*0.108*k,mid+(side*0.193+up*0.081+axis*0.068)*k,0.061*k,VIOLET,0.91)


func paint(out: Array) -> void:
	if not jet.is_empty() and held>=0.0:
		Line.line(out,jet.from,jet.to,0.093,VIOLET,0.98)
		Line.line(out,jet.from+UP*0.069,jet.to+UP*0.069,0.047,Lip.JADE,0.81)
	var t := 0.0 if quiet else age
	var d := flat_aim()
	for id: int in pulls:
		var q: Dictionary = pulls[id]
		var u := clampf((age-float(q.born))/maxf(0.01,float(q.end)-float(q.born)),0.0,1.0)
		var seat: Vector3 = q.p.global_position if is_instance_valid(q.p) else q.at
		Lip.lip(out,seat-q.dir*0.17,q.dir,0.247,t,1.0)
		_palm(out,seat-q.dir*0.19,q.dir,u,0.88)
		Lip.lip(out,q.exit,UP,0.27,t,u)
	for q: Dictionary in trails:
		var u := clampf((age-float(q.born))/float(cfg.flash_s),0.0,1.0)
		var width := 0.258*(1.08-u)
		Lip.lip(out,q.a,q.d,width,t,1.0)
		_palm(out,q.a-q.d*0.16,q.d,u,1.0-u*0.74)
		if q.a!=q.b:
			Lip.lip(out,q.b,UP,width,t,1.0)
	for post: Vector3 in posts:
		for j in 3:
			var p := post+UP*(0.37+0.57*j)
			Lip.lip(out,p,d,0.247,t,1.0)
			_palm(out,p,d,0.28,0.81)
	if not trap.is_empty():
		Lip.lip(out,trap.at+UP*0.063,UP,0.51,t,1.0)
		for i in 4:
			var offset := d.rotated(UP,PI*i*0.5)
			_palm(out,trap.at+offset*0.22,UP,0.57+0.27*sin(5.1*t+i),0.94)
	if gate.is_finite():
		Lip.lip(out,gate,d,float(cfg.catch_m),t,1.0)
		_palm(out,gate,d,0.28,1.8)
	if not guard.is_empty() and is_instance_valid(guard.w):
		Lip.lip(out,guard.w.grip_world(),d,0.147,t,1.0)
