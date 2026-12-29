extends "res://scripts/duel/pairs/chord_hand.gd"
## The two pieces are real court objects under exclusive leases. If both
## cannot be acquired the original pieces remain free and two palms meet.
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
const Loose := preload("res://scripts/duel/pairs/loose_measure.gd")
var claps := []
var pending := []
var echoes := []


func limb(f: Fighter,point: Vector3,low: bool) -> VoxelPart:
	if f is Creature or low:
		return super(f,point,low)
	if is_instance_valid(f.head) and not f.head.missing and not f.head.severed and f.head.global_position.y-f.ground_level>=float(cfg.duck_m):
		return f.head
	return f.torso


func _stock() -> Array:
	var pieces := []
	var reach := Tuning.f("telekinesis.reach")
	for item: Node in get_tree().get_nodes_in_group(&"ammo"):
		if not Cargo.available(self,item) or not Loose.available(self,item) or not court.is_ancestor_of(item):
			continue
		var body := item as Breakable.Piece
		var gap := body.global_position.distance_to(ev.tip)
		if gap>reach or body.linear_velocity.length()>1.57 or body.has_meta(&"ord_scavenged") or body.has_meta(&"ord_woken_prop") or not Cargo.clear(self,ev.tip,body.global_position,body):
			continue
		pieces.append({"body":body,"gap":gap})
	pieces.sort_custom(func(x,y):return x.gap<y.gap)
	var cargo := []
	if pieces.size()<2:
		return cargo
	for i in 2:
		var lease := Cargo.adopt(self,pieces[i].body)
		if lease.is_empty():
			for held_piece: Dictionary in cargo:
				Cargo.drop(self,held_piece,held_piece.v)
			return []
		cargo.append(lease)
	return cargo


func bolt() -> void:
	pending.append({"tick":age,"k":1.0,"reach":cfg.beam_m})


func burst() -> void:
	for i in 3:
		pending.append({"tick":age+i*0.131,"k":0.59,"reach":cfg.fan_m})


func nova() -> void:
	var a := feet_point()+UP*1.17
	for q: Array in near(a,float(cfg.ring_m)):
		offer(q[0],a,q[2].global_position,0.84)


func _aim(q: Dictionary) -> void:
	var a := ev.tip
	var b: Vector3 = a+ev.aim_dir*q.reach
	var hit := SpellPhysics.beam_contact(a,b,source)
	if hit.get("ward",false):
		var defender: Fighter = hit.get("fighter")
		if valid(defender) and a.distance_to(hit.at)<=float(q.reach):
			warded(defender,ev.aim_dir,hit.at,spec.subject)
	elif is_instance_valid(hit.get("fighter")):
		offer(hit.fighter,a,hit.at,q.k)


func deliver(f: Fighter,p: VoxelPart,from: Vector3,k: float) -> void:
	var cargo := _stock()
	var axis := flat_aim().cross(UP)
	var goal := p.global_position
	var span := maxf(0.041,from.distance_to(goal)/float(cfg.gather_mps))
	var sides := []
	for i in 2:
		var d := axis*(1.0 if i==1 else -1.0)
		var a: Vector3 = cargo[i].where if not cargo.is_empty() else from+d*0.137
		var bend := goal+d*float(cfg.split_m)
		span = maxf(span,a.distance_to(bend)/float(cfg.gather_mps))
		sides.append({"a":a,"at":a,"bend":bend,"d":d})
	claps.append({"cargo":cargo,"sides":sides,"at":goal,"axis":axis,"from":from,"p":p,"f":f,
		"arrive":age+span,"born":age,"k":k,"thin":false,"loaded":cargo.size()==2})
	note("lifted" if not cargo.is_empty() else "palms",f.get_instance_id())
	cue("hand_close",from)


func _unhand(q: Dictionary) -> void:
	for i: int in q.cargo.size():
		var lease: Dictionary = q.cargo[i]
		if Cargo.live(self,lease):
			var side: Dictionary = q.sides[i]
			var home_at: Vector3 = side.bend
			if (lease.where as Vector3).distance_to(home_at)<1.07:
				Cargo.move(self,lease,home_at)
			Cargo.drop(self,lease,side.d*0.83-UP*0.54)
	claps.erase(q)


func _meet(q: Dictionary) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if not valid(f) or p.fighter!=f or p.severed or p.missing or p.global_position.distance_to(q.at)>float(cfg.drift_m):
		note("evaded")
		return
	var direction := (q.from as Vector3).direction_to(p.global_position)
	if warded(f,direction,p.global_position,"telekinesis"):
		return
	var duck := not f is Creature and p==f.torso and spec.form!="rune"
	var k := float(q.k)*(0.53 if duck else 1.0)
	var muscle := float(cfg.empty_k)
	if q.loaded:
		muscle = clampf(sqrt(minf(float(q.cargo[0].mass),float(q.cargo[1].mass))),0.64,1.0)
	var j := minf(left_for(f)*0.5,maxf(Tuning.f("combo.min_body_impact")*0.5,budget*float(cfg.hit_k)*k*muscle))
	if j<0.055:
		return
	for i in 2:
		var side: Dictionary = q.sides[i]
		var d: Vector3 = side.d
		var local := p.to_local(p.global_position+d*0.45).clamp(-p.half_ext,p.half_ext)
		# The queue needs the face before it groups this hit with a prior one.
		set_meta(&"clap_side",i)
		var h := blow(f,p,p.to_global(local),-d,j,"telekinesis","blunt")
		remove_meta(&"clap_side")
		if h==null:
			return
		if q.loaded:
			h.mass_kg = float(q.cargo[i].mass)
			h.velocity = -d*j/h.mass_kg
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		eats(h,float(cfg.bruise_m)*sqrt(k)*muscle*0.73)
	var id := f.get_instance_id()
	var speed := minf(float(home.room.limits().dv_mps),float(cfg.lift_mps)*k*muscle)*clampf(home.room.yields(f),0.0,1.0)
	if not Knockback.guarded(f) and not RuneTrap._roots.has(id):
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
				part.apply_central_impulse(UP*part.mass*maxf(0.0,speed-maxf(part.linear_velocity.y,0.0)))
	pay_off(f,UP,0.0,Hand.print_of(),"sound")
	note("pressure",id)
	note("clapped",p)
	if spec.form=="imbue":
		note("returned",id)
	if not q.thin:
		fragile.strike(self,p.global_position,float(cfg.split_m),false)
		if not controlled.has(id):
			controlled[id] = true
			var full := Tuning.f("combo.tk_sound.clap_mult") if q.loaded else float(cfg.empty_k)
			var span := float(cfg.daze_s)*Tuning.f("combo.payload_share")*full*clampf(home.room.dazes(f),0.0,1.0)
			if span>0.0 and not Knockback.guarded(f) and RuneTrap.claim_control(f,span):
				f.stagger = maxf(f.stagger,span)
				note("daze_s",span)
	echoes.append({"at":p.global_position,"born":age})
	cue("rock_knock" if q.loaded else "impact_air_body",p.global_position)


func _close(q: Dictionary) -> void:
	if not is_instance_valid(q.f) or not is_instance_valid(q.p) or not valid(q.f):
		_unhand(q)
		return
	var approach := clampf((age-float(q.born))/(float(q.arrive)-float(q.born)),0.0,1.0)
	var closing := smoothstep(0.0,float(cfg.close_s),age-float(q.arrive))
	for i in 2:
		var row: Dictionary = q.sides[i]
		var land: Vector3 = q.p.global_position+row.d*0.17
		var at: Vector3 = row.a.lerp(row.bend,approach) if approach<1.0 else row.bend.lerp(land,closing)
		if not sees(row.at,at) or (q.loaded and not Cargo.move(self,q.cargo[i],at)):
			note("blocked_side",i)
			_unhand(q)
			return
		row.at = at
	if closing>=1.0:
		if sees(q.sides[0].at,q.sides[1].at):
			_meet(q)
		_unhand(q)


func advance(_dt: float) -> void:
	for q: Dictionary in pending.duplicate():
		if age>=float(q.tick):
			pending.erase(q)
			_aim(q)
	for q: Dictionary in claps.duplicate():
		_close(q)
	echoes = echoes.filter(func(q):return age-float(q.born)<0.31)


func arcane(at: Vector3,r: float) -> void:
	super(at,r)
	for q: Dictionary in claps.duplicate():
		for row: Dictionary in q.sides:
			if (row.at as Vector3).distance_to(at)<=r+0.28:
				_unhand(q)
				note("broken",at)
				break


func gust(at: Vector3,r: float) -> void:
	for q: Dictionary in claps:
		if (q.at as Vector3).distance_to(at)<=r+0.69:
			q.thin = true
			note("thinned")


func moving() -> bool:
	return not pending.is_empty() or not claps.is_empty() or not echoes.is_empty()


func release_all() -> void:
	for q: Dictionary in claps.duplicate():
		_unhand(q)
	pending.clear()
	echoes.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in claps:
		for row: Dictionary in q.sides:
			Hand.palm(out,row.at+row.d*0.18,-row.d,0.34,1.07)
			Ink.line(out,row.at,row.at+UP*0.16,0.053,Hand.HOT)
	for pulse: Dictionary in echoes:
		var k := clampf((age-float(pulse.born))/0.31,0.0,1.0)
		for i in 15:
			var d := flat_aim().rotated(UP,TAU*i/15.0)
			var a: Vector3 = pulse.at+d*k*0.81
			Ink.line(out,a,a+d.cross(UP)*0.13+UP*(1.0-k)*0.22,0.05,CYAN,1.05)
