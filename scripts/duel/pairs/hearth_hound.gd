extends "res://scripts/duel/pairs/ember_litter.gd"
## Birth on the paid impact is separate from the hunt. A dry crate
## can divert the bite. Its real matter is consumed once before growth.
const Reserved := preload("res://scripts/duel/pairs/dance_foot.gd")
const Coal := preload("res://scripts/duel/pairs/coal_well_art.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
var arrivals := {}
var eaten := {}
# Markings and cast-local presentation only. Hounds share the spell MultiMesh.
const HOUND_COAL := Color("322132")
const HOUND_RUST := Color("ae3922")
const HOUND_COPPER := Color("f47727")
const HOUND_CREAM := Color("ffdfa1")
const HOUND_SCARF := Color("148593")
var _hound_bite := {}


func release_look() -> Dictionary:
	return {"chunks":[OCHRE,FLARE,CHAR],"sparks":[GOLD,HOT],"light":FLARE,"n":16}


func bolt() -> void:
	var p := throw_body("fire",budget*float(cfg.ball_k),_arrive,Coal.flight.bind(quiet),ev.tip,ev.aim_dir,float(cfg.ball_mps))
	if p!=null:
		p.hits = p.bounces+1
		p.g = 0.0
		p.can_sever = false
	cue("fire_wave",ev.tip)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if retired or not hit.get("first",false) or hit.get("curtain",false) or not is_instance_valid(source) or not source.alive or p.caster!=source or p.cast!=cast_id or p.has_meta(&"catcher_hold"):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward",false):
		note("ward")
		return
	var d: Vector3 = hit.dir
	var at: Vector3 = hit.at
	var origin: Vector3 = at+hit.normal*0.37
	var f: Fighter = hit.get("fighter")
	if f==null:
		_birth(origin,d)
		return
	var limb: VoxelPart = hit.part
	if not can_bite(f) or not is_instance_valid(limb) or limb.fighter!=f or limb.missing or limb.severed or warded(f,d,at,"fire"):
		return
	var before: int = (f as Creature).visual.cell_count() if f is Creature else 0
	var h := blow(f,limb,at,d,budget*float(cfg.ball_k)*(0.58 if limb==f.head else 1.0),"fire")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.ball_m))
	var push := d.slide(UP).normalized()
	pay_off(f,flat_aim() if push.is_zero_approx() else push,float(cfg.ball_push)/maxf(0.1,Tuning.f("knockback.gain_hit")),{"kind":"plaster","colors":[GOLD,FLARE,CHAR],"fill":0.19,"emit":0.53},"fire")
	arrivals[h.get_instance_id()] = {"at":origin,"d":d,"f":f,"p":limb,"before":before,"end":age+0.26}
	note("pressure",f.get_instance_id())
	note("contact",limb)


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	var id := h.get_instance_id()
	if not arrivals.has(id):
		super(h,f,p,res)
		return
	if f is Creature:
		return
	var q: Dictionary = arrivals[id]
	arrivals.erase(id)
	if retired or age>=q.end or not is_instance_valid(source) or not source.alive or q.f!=f or q.p!=p or h.caster_id!=source.slot or res.get("stone",false) or res.is_empty() or res.get("blocked",false) or res.get("clot",false) or res.get("stopped",false) or res.get("cocoon",false):
		return
	if can_bite(f) and is_instance_valid(p) and p.fighter==f and not p.severed and not p.missing and not p.stone and not p.freeze:
		_birth(q.at,q.d)


func _birth(at: Vector3,d: Vector3) -> void:
	if retired or sent or not Slots.enough(self):
		return
	var p := ground(at)
	if not p.is_finite() or not sees(at,p+UP*0.09):
		return
	splash(at,UP,11,2.24,0.054,[FLARE,GOLD,CHAR])
	introduce(p,d,float(cfg.pet_s))


func burst() -> void:
	introduce(start_at+flat_aim()*0.74,flat_aim(),float(cfg.rush_s))


func nova() -> void:
	introduce(start_at+flat_aim()*0.91,flat_aim(),float(cfg.pet_s))


func raise() -> void:
	var p := spot_ahead()
	if p.is_finite():
		introduce(p,flat_aim(),float(cfg.pet_s))


func _open_fuel(pet: Cinder,b: Breakable,at: Vector3) -> bool:
	if not is_instance_valid(b) or not b.is_inside_tree() or not court.is_ancestor_of(b) or b.broken or b.is_queued_for_deletion() or b.kind!="wood" or b.masonry or not Stock._accept(b,false):
		return false
	if not Reserved.free_item({"body":b}) or b.has_meta(&"ord_living_pier") or b.has_meta(&"ord_grabbed") or b.has_meta(&"ord_woken_prop") or eaten.has(b.get_instance_id()):
		return false
	if is_instance_valid(court.matter) and float(court.matter.prop_state(b).wet)>=Tuning.f("matter.douse_wet"):
		return false
	var skip := pet.ignored()
	skip.append(b.get_rid())
	var a := pet.global_position+pet.hull.position
	var ray := PhysicsRayQueryParameters3D.create(a,at,MASK,skip)
	ray.hit_from_inside = true
	return a.distance_to(at)<0.01 or get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _within(pet: Cinder,p: Vector3) -> bool:
	var gap := (p-center).slide(UP)
	match spec.form:
		"wall":
			return absf(gap.dot(flat_aim()))<=float(cfg.wall_m) and absf(gap.dot(across))<=float(cfg.half_m)+0.78
		"nova":
			return (p-source.torso.global_position).slide(UP).length()<float(cfg.ring_m)
		"burst":
			return gap.length()<float(cfg.guard_m) and gap.normalized().dot(flat_aim())>0.24
		"beam":
			if target_point.is_finite():
				return p.distance_to(Geometry3D.get_closest_point_to_segment(p,start_at,target_point))<1.72
		"raise":
			return p.distance_to(pet.origin)<float(cfg.guard_m)
	return true


func _fuel(pet: Cinder) -> Dictionary:
	var a := pet.global_position+pet.hull.position
	var best := float(cfg.seek_m)
	var found := {}
	for f: Fighter in others():
		if not can_bite(f,pet.prey) or not _within(pet,f.torso.global_position):
			continue
		var part := brushes(f,a,best)
		if not is_instance_valid(part) or part.severed or part.missing or part.fighter!=f or _wet(f,part):
			continue
		var at := part.to_global(part.to_local(a).clamp(-part.half_ext,part.half_ext))
		var gap := at.distance_to(a)
		if gap<best and pet.clear_line(a,at):
			found = {"at":at,"f":f,"p":part,"gap":gap}
			best = gap
	if pet.fuel>=int(cfg.feeds) or pet.prey!=0:
		return found
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.kind!="wood" or not b.is_inside_tree() or b.is_queued_for_deletion() or not court.is_ancestor_of(b):
			continue
		var box := Growth.box_of(b)
		var at := a.clamp(box.position,box.end)
		var gap := at.distance_to(a)
		if gap<best and _within(pet,at) and _open_fuel(pet,b,at):
			best = gap
			found = {"at":at,"b":b,"gap":gap}
	return found


func _eat(pet: Cinder,item: Dictionary) -> void:
	var b: Breakable = item.b
	if pet.dead or pet.fleeing or pet.fuel>=int(cfg.feeds) or not _open_fuel(pet,b,item.at):
		return
	var box := Growth.box_of(b)
	var jaw := pet.global_position+pet.hull.position
	var where := jaw.clamp(box.position,box.end)
	if jaw.distance_to(where)>float(cfg.bite_m)*sqrt(pet.amount) or where.distance_to(item.at)>0.16:
		return
	var id := b.get_instance_id()
	if not Stock.take({"body":b}):
		return
	eaten[id] = true
	# Per-pet art timestamp. A later attack can also set ready_at.
	if DisplayServer.get_name()!="headless":
		pet.set_meta(&"ord_wood_meal",age)
		pet.set_meta(&"ord_hound_wood_point",where)
	pet.fuel += 1
	pet.snap = age
	pet.ready_at = age+float(cfg.chew_s)
	pet.until += float(cfg.feed_s)
	pet.fit(minf(Tuning.f("combo.fire_beasts.max_growth"),pet.amount+float(cfg.step_k)))
	pet.hp = minf(pet.max_hp,pet.hp+float(cfg.feed_hp))
	cue("coal_out",where)
	note("ate",id)
	note("larger",pet.amount)


func strike_pet(body: Pet,q: Dictionary,squeeze := false) -> bool:
	if not is_instance_valid(q.p) or _wet(q.f,q.p):
		return false
	return super(body,q,squeeze)


func advance(body: Pet,dt: float) -> void:
	var pet := body as Cinder
	if _flight(pet,dt):
		return
	var row := _fuel(pet)
	if not row.is_empty():
		if row.gap<=float(cfg.bite_m)*sqrt(pet.amount):
			if row.has("b"):
				_eat(pet,row)
			else:
				strike_pet(pet,row)
		else:
			pet.walk(row.at,dt,float(cfg.step_mps))
		return
	pet.orbit += dt*3.16
	if spec.form=="nova" or spec.form=="raise":
		var a := source.torso.global_position if spec.form=="nova" else pet.origin
		pet.walk(a+across.rotated(UP,pet.orbit)*1.4,dt,float(cfg.step_mps))
	elif spec.form=="wall":
		pet.walk(center-across*float(cfg.half_m)*cos(pet.orbit),dt,float(cfg.step_mps))
	elif target_point.is_finite():
		pet.walk(target_point,dt,float(cfg.step_mps))


func water(at: Vector3,r: float) -> void:
	super(at,r)
	for p: SolidPieces.Piece in thrown:
		if p.caster==source and not p.has_meta(&"catcher_hold") and p.in_flight() and p.pos.distance_to(at)<r+p.radius and sees(at,p.pos):
			p.state = SolidPieces.GONE
			note("doused",at)
	for id: int in arrivals.keys():
		if at.distance_to(arrivals[id].at)<=r+0.17 and sees(at,arrivals[id].at):
			arrivals.erase(id)
			note("doused",at)


func maintain(dt: float) -> void:
	super(dt)
	for id: int in arrivals.keys():
		var q: Dictionary = arrivals[id]
		if age>=q.end or not can_bite(q.f) or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.freeze or q.p.stone or q.p.fighter!=q.f:
			arrivals.erase(id)
		elif q.f is Creature and trial_id>0 and q.f.last_spell_id==trial_id and q.f.visual.cell_count()<int(q.before):
			arrivals.erase(id)
			_birth(q.at,q.d)


func extra() -> bool:
	return super() or not arrivals.is_empty()


func leave() -> void:
	arrivals.clear()
	for p: SolidPieces.Piece in thrown:
		if p.caster==source and not p.has_meta(&"catcher_hold") and p.in_flight():
			p.state = SolidPieces.GONE
	super()


# The contact has already been accepted by AmberPack. Remember only the
# surface for the closing jaws. No query, change to the strike, or hitbox.
func landed(q: Dictionary) -> void:
	super(q)
	if DisplayServer.get_name()=="headless" or not q.get("paid",false) or not is_instance_valid(q.pet) or not is_instance_valid(q.p):
		return
	var part := q.p as VoxelPart
	if not is_instance_valid(part) or part.severed or part.missing:
		return
	var local_point: Vector3 = part.to_local(q.h.point) if q.f is Creature else q.bite_lp
	_hound_bite = {"id":q.pet.get_instance_id(),"part":part,"lp":local_point}


func paint(out: Array) -> void:
	super(out)
	for pet: Cinder in pets:
		if is_instance_valid(pet) and not pet.dead:
			_hound_draw(out,pet)


func _hound_draw(out: Array,pet: Cinder) -> void:
	var k := pet.amount
	var base := pet.global_position
	var pivot := base+pet.hull.position
	var face := pet.face
	var contact := Vector3.INF
	var bite_age := age-pet.snap
	var since_meal := age-float(pet.get_meta(&"ord_wood_meal",-INF))
	var chewing := pet.fuel>0 and since_meal>=0.0 and since_meal<float(cfg.chew_s)
	var chew := 1.0-since_meal/float(cfg.chew_s) if chewing else 0.0
	if pet.strikes>0 and _hound_bite.get("id",-1)==pet.get_instance_id() and bite_age<0.20 and is_instance_valid(_hound_bite.part):
		var part: VoxelPart = _hound_bite.part
		if not part.severed and not part.missing:
			contact = part.to_global(_hound_bite.lp)
	elif chewing and since_meal<0.15:
		contact = pet.get_meta(&"ord_hound_wood_point",Vector3.INF)
	# A receding victim can take its own fire mark away. The dog stays at
	# the real hull, and never grows an indefinitely stretching muzzle.
	var reaching := contact.is_finite() and pivot.distance_to(contact)<=float(cfg.bite_m)*sqrt(k)+0.12
	var lunge := 0.0
	if reaching:
		var flat := (contact-pivot).slide(UP)
		if flat.length_squared()>0.001:
			face = flat.normalized()
		lunge = 1.0 if quiet else 1.0-smoothstep(0.075,0.19,bite_age)
	var side := face.cross(UP)
	# Travel advances the gait, not a free-running clock. A perched, armed,
	# chewing or reduced-motion animal keeps its feet still.
	var trotting := not quiet and not pet.waiting and pet.strikes==0 and not chewing and pet.path>0.001
	var phase := fposmod(pet.path*TAU/(2.82*k),TAU) if trotting else 0.0
	var bounce := absf(sin(phase))*0.024
	var wag := 0.0 if quiet else sin(age*7.6)*0.08
	var back := pivot+UP*((0.019+bounce)*k)
	var hip := back-face*(0.174*k)
	var chest := back+(face*0.079+UP*0.032)*k
	var skull := chest+(face*0.155+UP*0.136)*k
	var jaw_axis := face
	if lunge>0.0:
		var delta := contact-chest
		var low := clampf(delta.y/maxf(0.12*k,delta.length()),-0.81,0.82)
		jaw_axis = (face*sqrt(1.0-low*low)+UP*low).normalized()
		var normal := side.cross(jaw_axis)
		var close_at := contact+(-jaw_axis*0.235+normal*0.067)*k
		skull = skull.lerp(close_at,lunge)
		chest += (skull-chest-(face*0.155+UP*0.136)*k)*0.48
		jaw_axis = face.slerp(jaw_axis,lunge)
	# Deep brisket, red saddle, lighter shoulders and separated rear quarters.
	var saddle := hip.lerp(chest,0.47)
	if hip.distance_squared_to(chest)>0.41*0.41*k*k:
		Ink.line(out,hip,chest,0.193*k,HOUND_RUST,0.66)
	else:
		out.append(VoxelShape.cube(saddle,0.227*k,HOUND_RUST,0.66))
	out.append(VoxelShape.cube(hip,0.204*k,OCHRE,0.61))
	out.append(VoxelShape.cube(chest,0.255*k,HOUND_COPPER,0.83))
	out.append(VoxelShape.cube(chest+(face*0.072-UP*0.084)*k,0.155*k,HOUND_CREAM,0.79))
	_hound_legs(out,base,hip,chest,face,side,k,phase,trotting)
	_hound_plume(out,hip,saddle,face,side,k,wag,pet.fleeing)
	_hound_head(out,chest,skull,jaw_axis,side,k,lunge,chew,pet.fleeing)


func _hound_legs(out: Array,base: Vector3,hip: Vector3,chest: Vector3,d: Vector3,side: Vector3,k: float,phase: float,moving: bool) -> void:
	for flank: float in [-1.0,1.0]:
		for end_: float in [-1.0,1.0]:
			var fore := end_>0.0
			var root := (chest if fore else hip)+side*(flank*0.102*k)
			var step := flank*end_
			var reach := sin(phase)*step*0.103
			var lift := maxf(0.0,cos(phase)*step)*0.077 if moving else 0.0
			var paw := root+d*(reach+(0.042 if fore else -0.027))*k
			paw.y = base.y+(0.044+lift)*k
			# Hind knee points forward, hock back. Front elbows fold the other way.
			var knee := root.lerp(paw,0.30)+d*k*(-0.029 if fore else 0.045)
			var wrist := root.lerp(paw,0.71)-d*k*(0.022 if fore else 0.076)
			out.append(VoxelShape.cube(knee,k*(0.128 if fore else 0.158),HOUND_COPPER if fore else HOUND_RUST,0.69))
			Ink.line(out,wrist,knee,0.091*k,Color("ae4929"),0.83)
			Ink.line(out,paw,wrist,0.079*k,Color("d86532"),0.84)
			out.append(VoxelShape.cube(paw,0.078*k,HOUND_CREAM,0.76))
			out.append(VoxelShape.cube(paw+d*0.038*k,0.088*k,HOUND_CREAM,0.76))


func _hound_plume(out: Array,hip: Vector3,saddle: Vector3,d: Vector3,side: Vector3,k: float,wag: float,fleeing: bool) -> void:
	# A swept brush, dark at the root and white-hot only at the tip.
	var tuck := -0.56 if fleeing else 1.0
	var tail := hip+UP*(0.042*k)
	for i in 6:
		var u := i*0.2
		var sweep := -d*(0.091+0.265*u-0.041*u*u)+side*(wag*u)
		var arc := UP*((0.017+0.071*u+0.166*u*u)*tuck)
		var width := 0.103+0.047*sin(PI*u)-0.034*u
		var dye := HOUND_RUST if i<2 else (HOUND_COPPER if i<4 else (GOLD if i==4 else HOT))
		out.append(VoxelShape.cube(tail+(sweep+arc)*k,width*k,dye,0.67+0.36*u))
	# Low flames hug the spine. Leave the ears and the player's sightline clear.
	for i in 3:
		var tuft := saddle+(-d*(i*0.072)+UP*(0.112+0.012*i))*k
		out.append(VoxelShape.cube(tuft,0.086*k,FLARE,0.97))
		out.append(VoxelShape.cube(tuft+(-d*0.045+UP*(0.046+wag*0.12))*k,0.05*k,GOLD,1.10))


func _hound_head(out: Array,chest: Vector3,skull: Vector3,d: Vector3,side: Vector3,k: float,lunge: float,chew: float,fleeing: bool) -> void:
	var up := side.cross(d).normalized()
	var neck := chest.lerp(skull,0.45)
	Ink.line(out,neck,skull,0.187*k,HOUND_COPPER,0.76)
	out.append(VoxelShape.cube(neck,0.202*k,HOUND_RUST,0.72))
	# A teal leather collar with brass studs, kept below the cheeks.
	var throat := neck+(d*0.061-up*0.108)*k
	out.append(VoxelShape.cube(throat,0.093*k,HOUND_SCARF,0.84))
	out.append(VoxelShape.cube(throat+(d*0.051-up*0.024)*k,0.055*k,HOT,1.0))
	out.append(VoxelShape.cube(skull,0.228*k,HOUND_COPPER,0.76))
	for flank: float in [-1.0,1.0]:
		var outwards := side*flank
		var band := neck+(outwards*0.131-up*0.052)*k
		Ink.line(out,band,band+(-d*0.096+up*0.127)*k,0.069*k,HOUND_SCARF,0.96)
		out.append(VoxelShape.cube(band+outwards*0.037*k,0.035*k,GOLD,1.03))
		# Dark ear edging with a copper centre and a narrow, swept tip.
		var ear := skull+(-d*0.050+outwards*0.090+up*0.111)*k
		var lean := (-d*(0.064 if fleeing else 0.023)+outwards*0.014+up*(0.018 if fleeing else 0.060))*k
		out.append(VoxelShape.cube(ear,0.105*k,HOUND_COAL,0.75))
		out.append(VoxelShape.cube(ear+lean,0.077*k,HOUND_RUST,0.82))
		out.append(VoxelShape.cube(ear+lean*1.80,0.046*k,HOUND_COAL,0.77))
		out.append(VoxelShape.cube(ear+d*0.050*k+lean*0.42,0.048*k,FLARE,0.93))
		var cheek := skull+(outwards*0.095-up*0.053+d*0.058)*k
		out.append(VoxelShape.cube(cheek,0.091*k,HOUND_CREAM,0.84))
		var eye := skull+(d*0.101+outwards*0.088+up*0.028)*k
		out.append(VoxelShape.cube(eye,0.079*k,HOUND_COAL,0.87))
		out.append(VoxelShape.cube(eye+(d*0.034+outwards*0.028)*k,0.045*k,HOT,1.38))
		out.append(VoxelShape.cube(eye+(d*0.058+outwards*0.035)*k,0.022*k,HOUND_COAL,0.65))
		out.append(VoxelShape.cube(eye+(d*0.014+up*0.053)*k,0.042*k,GOLD,0.87))
	# Upper muzzle, black nose and articulated chin. Tooth edge closes
	# precisely at skull + d * .235 - up * .067 on a paid bite.
	var lip := skull+(d*0.158-up*0.022)*k
	out.append(VoxelShape.cube(lip,0.126*k,HOUND_CREAM,0.89))
	out.append(VoxelShape.cube(lip+(d*0.061+up*0.027)*k,0.074*k,HOUND_COAL,0.77))
	var opening := 0.0 if quiet else (absf(sin(chew*TAU))*0.036 if chew>0.0 else 0.023*(1.0-lunge))
	var chin := skull+(d*0.151-up*(0.099+opening))*k
	out.append(VoxelShape.cube(chin,0.092*k,HOUND_COAL,0.78))
	out.append(VoxelShape.cube(chin+(d*0.027-up*0.012)*k,0.082*k,OCHRE,0.77))
	if chew<=0.0 and lunge<0.35:
		# The tongue tucks away for the bite and while carrying wood.
		var tongue := chin+(d*0.057+up*0.026)*k
		out.append(VoxelShape.cube(tongue,0.054*k,Color("e14252"),0.87))
		out.append(VoxelShape.cube(tongue+(d*0.026-up*(0.023+opening))*k,0.051*k,Color("ff8281"),0.87))
	# Only consumed dry wood pays for this crosswise splinter.
	if chew>0.0:
		var meal := chin+(d*0.060+up*0.039)*k
		var span := side*k*(0.127+(0.065 if quiet else chew*0.162))
		Ink.line(out,meal-span,meal+span,0.05*k,Color("e4ae6a"),0.56)
