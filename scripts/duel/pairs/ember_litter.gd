extends "res://scripts/duel/pairs/amber_pack.gd"
## Fire and paper share the reservation, hit receipts and living gear.
## Their routes, food, health, silhouettes and timings are independent.
const Garden := preload("res://scripts/duel/pairs/sight_garden.gd")
const Cinder := preload("res://scripts/duel/pairs/cinder_runner.gd")
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const FLARE := Color("ff6938")
const HOT := Color("ffdf77")
const CHAR := Color("3b2635")
var embers := []
var singed := {}


func start() -> void:
	if not Slots.enough(self):
		note("full")
		return
	super()


func can_bite(f: Fighter,single := 0) -> bool:
	return Garden.opponent(self,f) and super(f,single)


func introduce(a: Vector3,d: Vector3,life: float,small := false) -> Pet:
	if not a.is_finite() or retired or not is_instance_valid(source) or not source.alive or not Slots.enough(self):
		note("full")
		return null
	var foot := ground(a+UP*0.19)
	if not foot.is_finite() or not sees(ev.tip,foot+UP*0.31):
		note("blocked_floor",a)
		return null
	var pet := Cinder.new()
	pet.ember = spec.subject=="fire"
	var hp := float(cfg.hp)*(Tuning.f("combo.payload_share") if pet.ember else 1.0)
	if not pet.unfold(self,foot,d,life,0,small,hp):
		pet.free()
		return null
	if not pet.fit(initial(pet)):
		pet.retire("blocked_floor")
		return null
	pet.start_k = pet.amount
	pet.track.append(pet.global_position)
	pet.aim = pet.face
	if pet.ember:
		pet.add_to_group(&"ord_ember_hull")
	sent = true
	note("appeared",pet.get_instance_id())
	cue("rune_carve",foot)
	return pet


func sprung(settle := false) -> Fighter:
	if trap.is_empty() or age<float(trap.arm):
		return null
	for f: Fighter in others():
		if not can_bite(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r):
			continue
		if settle and trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return null
		note("sprung",f)
		return f
	trap.erase("landing")
	return null


func _wet(f: Fighter,p: VoxelPart) -> bool:
	if not is_instance_valid(court.matter):
		return false
	var limit := Tuning.f("matter.douse_wet")
	return float(court.matter.read(p).wet)>=limit or (is_instance_valid(f.torso) and float(court.matter.read(f.torso).wet)>=limit)


func _light(f: Fighter,p: VoxelPart,at: Vector3,k: float) -> void:
	if not Garden.opponent(self,f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f or _wet(f,p) or singed.has(f.get_instance_id()):
		return
	var t := float(cfg.burn_s)*clampf(spec.power*k,0.34,1.0)
	if f is Creature:
		var d := at.direction_to(p.global_position)
		var h := blow(f,p,at,flat_aim() if d.is_zero_approx() else d,budget*float(cfg.coal_k)*k,"fire","burn",0.41)
		if h==null:
			return
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"school_trial",true)
		eats(h,float(cfg.pit_m)*0.26)
	else:
		t *= clampf(SpellHits.damage_scale(ev.slot,f),0.0,1.0)
		if t<=0.01:
			return
		var caught := ClothLayer.ignite(f,p,at,t/Tuning.f("cloth.burn_s"))
		if not caught and Fire.add_spot(p,"fire",t,at).is_empty():
			return
	singed[f.get_instance_id()] = true
	embers.append({"p":p,"lp":p.to_local(at),"end":age+t})
	note("burned",p)


func strike_pet(pet: Pet,q: Dictionary,squeeze := false) -> bool:
	if not is_instance_valid(pet) or pet.dead or (pet as Cinder).fleeing or pet.strikes>0 or pet.get_meta(&"raised_by",-1)!=source.get_instance_id():
		return false
	var ok := super(pet,q,squeeze)
	if ok and not receipts.is_empty():
		var row: Dictionary = receipts.back()
		if row.pet==pet and row.p==q.p and row.f==q.f:
			row["bite_lp"] = row.p.to_local(row.h.point)
	return ok


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if not is_instance_valid(source) or h.caster_id!=source.slot or not can_rekindle(f,p) or res.get("clot",false) or res.get("stopped",false) or res.get("stone",false):
		return
	super(h,f,p,res)


func can_rekindle(f: Fighter,p: VoxelPart) -> bool:
	return Garden.opponent(self,f) and is_instance_valid(p) and p.fighter==f and not p.missing and not p.severed and not p.stone and not p.freeze and not _wet(f,p)


func landed(q: Dictionary) -> void:
	var pet: Cinder = q.pet
	if pet.fleeing or pet.get_meta(&"raised_by",-1)!=source.get_instance_id() or not can_rekindle(q.f,q.p) or not q.has("bite_lp"):
		return
	# Follow the actual surface on the bitten limb, never the joint centre.
	_light(q.f,q.p,q.p.to_global(q.bite_lp),clampf(q.k,0.34,1.0))
	note("landed_on",q.p)


func _flight(pet: Cinder,dt: float) -> bool:
	if pet.get_meta(&"raised_by",-1)!=source.get_instance_id():
		pet.retire("lost")
		return true
	if not pet.floor_at(pet.global_position).is_finite():
		pet.retire("fallen")
		return true
	if pet.fleeing:
		pet.walk(pet.global_position+pet.face*0.86,dt,float(cfg.step_mps))
		return true
	if pet.strikes>0:
		if age-pet.snap>0.33:
			pet.retire("spent")
		return true
	return false


func _shoulder(pet: Pet) -> void:
	if pet.get_meta(&"raised_by",-1)!=source.get_instance_id():
		coat = 0.0
		pet.retire("lost")
		return
	super(pet)


func _return_to_sender(pet: Pet,dt: float) -> void:
	if pet.get_meta(&"raised_by",-1)!=source.get_instance_id():
		pet.retire("lost")
		return
	if (pet as Cinder).fleeing:
		pet.retire("fled")
		return
	super(pet,dt)


func diminish(pet: Pet) -> void:
	pet.fit(maxf(Tuning.f("size.min_scale"),pet.amount*0.76))


func _near_pet(pet: Cinder,at: Vector3,r: float) -> bool:
	if not is_instance_valid(pet) or pet.dead:
		return false
	var a := pet.global_position+pet.hull.position
	return a.distance_to(at)<r+0.27*pet.amount and pet.clear_line(a,at)


func water(at: Vector3,r: float) -> void:
	for pet: Cinder in pets.duplicate():
		if _near_pet(pet,at,r):
			splash(pet.global_position+UP*0.31,UP,8,1.84,0.061,[PAPER,TEAL])
			pet.retire("doused")
	for q: Dictionary in embers.duplicate():
		if is_instance_valid(q.p) and q.p.to_global(q.lp).distance_to(at)<r+0.18:
			embers.erase(q)


func felt(school: String,at: Vector3,r: float,j: float,from: Vector3) -> void:
	if school=="size":
		super(school,at,r,j,from)
	elif school=="psychic":
		for pet: Cinder in pets.duplicate():
			if _near_pet(pet,at,r):
				pet.flee()


func maintain(_dt: float) -> void:
	embers = embers.filter(func(q):return is_instance_valid(q.p) and not q.p.missing and not q.p.severed and age<q.end)


func extra() -> bool:
	return not embers.is_empty()


func leave() -> void:
	embers.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in embers:
		if is_instance_valid(q.p):
			var a: Vector3 = q.p.to_global(q.lp)
			Ink.line(out,a,a+UP*0.18,0.091,FLARE,1.06)
			out.append(VoxelShape.cube(a+UP*0.21,0.069,HOT,1.28))
