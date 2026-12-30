extends "res://scripts/duel/pairs/ember_litter.gd"
## Birth on the paid impact is separate from the hunt. A dry crate
## can divert the bite. Its real matter is consumed once before growth.
const Reserved := preload("res://scripts/duel/pairs/dance_foot.gd")
const Coal := preload("res://scripts/duel/pairs/coal_well_art.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
var arrivals := {}
var eaten := {}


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


func paint(out: Array) -> void:
	super(out)
	var t := 0.0 if quiet else age
	for pet: Cinder in pets:
		if not is_instance_valid(pet) or pet.dead:
			continue
		var d := pet.face
		var side := d.cross(UP)
		var k := pet.amount
		var a := pet.global_position+pet.hull.position
		var jaw := a+(d*0.22+UP*0.174)*k
		Ink.line(out,a-d*0.19*k,jaw,0.27*k,OCHRE,0.47)
		Ink.line(out,jaw,jaw+d*0.145*k,0.158*k,CHAR)
		# A brief mouthful of splinters follows only a consumed piece.
		var since_meal := age-float(pet.get_meta(&"ord_wood_meal",-INF))
		if pet.fuel>0 and since_meal>=0.0 and since_meal<float(cfg.chew_s):
			var chew := 1.0-since_meal/float(cfg.chew_s)
			var bite := 0.46 if quiet else absf(sin(PI*chew*2.0))
			var lip := jaw-UP*k*(0.105+0.061*bite)
			Ink.line(out,lip,lip+d*0.123*k,0.068*k,CHAR)
			var meal := lip+(d*0.09+UP*0.058)*k
			var end_ := side*k*(0.12+(0.08 if quiet else chew*0.17))
			Ink.line(out,meal-end_,meal+end_,0.069*k,Color("e4ae6a"),0.33)
		for sign_: float in [-1.0,1.0]:
			var eye := jaw+(side*sign_*0.083+UP*0.039+d*0.094)*k
			out.append(VoxelShape.cube(eye,0.066*k,HOT,1.44))
			Ink.line(out,eye-d*0.136*k,eye+(side*sign_*0.02+UP*0.126-d*0.15)*k,0.069*k,CHAR)
			for j: float in [-1.0,1.0]:
				var foot := a+(side*sign_*0.127+d*j*0.153-UP*0.219+d*sin(15.6*t+sign_*j*1.57)*0.088)*k
				Ink.line(out,foot,foot+UP*0.19*k,0.097*k,CHAR)
		for i in 5:
			var p := a-d*0.083*i*k+UP*k*(0.076+0.04*i)
			var top := p+UP*k*(0.16+0.065*sin(14.0*t+i))+side*0.043*sin(9.4*t+i)
			Ink.line(out,p,top,0.12*k,FLARE,1.17)
			out.append(VoxelShape.cube(top,0.076*k,HOT,1.06))
