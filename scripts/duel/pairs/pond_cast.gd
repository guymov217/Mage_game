extends "res://scripts/duel/pairs/pair_forms.gd"
## Water and Beasts share only contacts, ownership and the room's water.
## Eels travel on it. Frogs turn one landing into one longer leap.
const Fold := preload("res://scripts/duel/pairs/pond_fold.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const DEEP := Color("165298")
const LAGOON := Color("36baff")
const FOAM := Color("dbfdff")
const INK := Color("162840")
const SEA := [DEEP,LAGOON,FOAM]
var quiet := false
var pets := []
var reply := {}
var jet := {}
var sampled := false
var start_at := Vector3.INF
var across := Vector3.RIGHT


func start() -> void:
	lasting = true
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	start_at = feet_point()
	across = flat_aim().cross(UP)
	super()


func release_look() -> Dictionary:
	return {"chunks":[DEEP,LAGOON],"sparks":[FOAM],"light":LAGOON,"n":10}


func can_bite(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(f) or not f.alive or f==source or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	if (single!=0 and single!=f.get_instance_id()) or blocked.has(f.get_instance_id()) or left_for(f)<=0.08:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func make_pet(foot: Vector3,d: Vector3,life: float,single := 0,tiny := false) -> Fold:
	var pet := Fold.new()
	var hp := float(cfg.hp)
	if spec.subject=="water":
		hp *= Tuning.f("combo.payload_share")
	if pet.unfold(self,foot,d,life,single,tiny,hp):
		return pet
	pet.free()
	return null


func pour(at: Vector3,r: float,span: float) -> bool:
	if not at.is_finite():
		return false
	var patch: Dictionary = home.water_floor.lay(at,r,span)
	if patch.is_empty():
		return false
	note("puddle",patch.at)
	return true


func beam() -> void:
	super()
	cue("prism_ray",ev.tip)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip,at+UP*0.33):
		set_trap(at,float(cfg.rune_m))
		pour(at,float(cfg.pool_m),spec.duration_s)
		cue("rune_carve",at)
		var body := make_pet(at,flat_aim(),spec.duration_s+float(cfg.pet_s))
		if body==null:
			trap.clear()


func _watch() -> void:
	if pets.is_empty() or trap.is_empty():
		trap.clear()
		return
	if age<float(trap.arm):
		return
	var body: Fold = pets[0]
	# A disabled animal cannot spend a trap on someone who walks
	# over it. Losing the water must clear a pending first footfall.
	if body.frozen or (spec.subject=="water" and not home.soaked(body.global_position)):
		trap.erase("landing")
		return
	for f: Fighter in others():
		if not can_bite(f) or f.in_air() or flat_gap(f,trap.at)>float(trap.r) or not body.clear_line(trap.at+UP*0.1,skin_at(f,trap.at)):
			continue
		if trap.get("landing",0)!=f.get_instance_id():
			trap["landing"] = f.get_instance_id()
			return
		trap.clear()
		body.prey = f.get_instance_id()
		body.until = age+float(cfg.pet_s)
		note("sprung",f)
		return
	trap.erase("landing")


func imbue() -> void:
	set_coat(_shed)
	cue("palm_runes_seal",ev.tip)


func _shed(h: HitEvent,_part: VoxelPart) -> void:
	if retired or coat<=0.0 or h.kind=="burn" or h.momentum()<=0.0:
		return
	reply = coat_hit(h,source.torso.global_position)
	coat = 0.0
	note("shed")


func _answer() -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var holder: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(holder,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	var a: Vector3 = reply.at
	for f: Fighter in others():
		if not can_bite(f) or not coat_from(f,reply):
			continue
		var limb := brushes(f,a,float(cfg.coat_m))
		if limb==null or not sees(a,limb.global_position):
			break
		var d := a.direction_to(limb.global_position).slide(UP).normalized()
		if d.is_zero_approx():
			d = flat_aim()
		var near_heel := ground(feet_point()+d*0.67)
		if near_heel.is_finite() and sees(a,near_heel+UP*0.24):
			if spec.subject=="water":
				pour(near_heel,float(cfg.pool_m),float(cfg.pool_s))
			make_pet(near_heel,d,0.96,f.get_instance_id())
		break
	reply.clear()


func wet_hit(body: Fold,q: Dictionary,way: Vector3,force: float,cut: bool) -> HitEvent:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if body.dead or not can_bite(f,body.prey) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return null
	if warded(f,way,q.at,spec.subject):
		body.retire("repelled")
		return null
	var h := blow(f,p,q.at,way,force*(0.67 if p==f.head else 1.0),spec.subject,"cut" if cut else "blunt")
	if h==null:
		return null
	h.wet = 1.0 if cut else Tuning.f("combo.payload_share")
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*sqrt(clampf(spec.power,0.4,1.48))*(0.83 if body.small else 1.0))
	body.strikes += 1
	body.snap = age
	note("pressure",f.get_instance_id())
	note("bite",p)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	return h


func wash(f: Fighter,way: Vector3,speed: float) -> void:
	var look := {"kind":"plaster","colors":SEA,"emit":0.42,"fill":0.19,"climb_s":0.094,"burn_s":0.25,"linger_s":0.37}
	pay_off(f,way,speed/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"water")


func crystal(body: Fold) -> void:
	if body.dead or body.frozen:
		return
	body.frozen = true
	body.hop.clear()
	body.fall = 0.0
	cue("ice_grow",body.global_position)
	note("iced",body.get_instance_id())


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["psychic","ice"]:
		return
	for pet: Fold in pets.duplicate():
		var a := pet.global_position+UP*0.24
		if a.distance_to(at)>r or not pet.clear_line(a,at):
			continue
		if school=="psychic":
			pet.retire("scared")
		else:
			crystal(pet)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at,trap.at,trap.r):
		return trap.at
	for body: Fold in pets:
		if not body.frozen and near_flat(at,body.global_position,float(cfg.bite_m)):
			return body.global_position
	return Vector3.INF


func before_step(_dt: float) -> void: pass
func waterway() -> void: pass
func advance(_body: Fold,_dt: float) -> void: pass


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	for body: Fold in pets.duplicate():
		if not is_instance_valid(body):
			pets.erase(body)
	_answer()
	if held>=0.0:
		jet = stream(dt)
		if not sampled and not jet.is_empty():
			sampled = true
			waterway()
	if spec.form=="rune" and not told.has("sprung"):
		_watch()
		if trap.is_empty() and not told.has("sprung"):
			retire()
			return
	before_step(dt)
	for body: Fold in pets.duplicate():
		if not is_instance_valid(body) or body.dead:
			continue
		if age>=body.until:
			body.retire("expired")
		elif age>=body.ready_at or body.frozen:
			advance(body,dt)


func busy() -> bool:
	return not pets.is_empty() or not reply.is_empty()


func retire() -> void:
	if retired:
		return
	super()
	held = -1.0
	coat = 0.0
	reply.clear()
	trap.clear()
	for body: Fold in pets.duplicate():
		if is_instance_valid(body):
			body.retire()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	if not jet.is_empty() and held>=0.0:
		Ink.line(out,jet.from,jet.to,0.121,LAGOON,0.79)
		Ink.line(out,jet.from+UP*0.061,jet.to+UP*0.061,0.044,FOAM,1.33)
	if coat>0.0 and is_instance_valid(source) and is_instance_valid(casting_arm()):
		var arm := casting_arm()
		var d := arm.global_basis.y.normalized()
		var a := arm.global_position
		for i in 12:
			var side := arm.global_basis.x.rotated(d,i*0.57+(0.0 if quiet else age*3.4))
			out.append(VoxelShape.cube(a+d*(0.018*i-0.1)+side*0.124,0.062,SEA[i%3],0.73))
	if not trap.is_empty():
		var center: Vector3 = trap.at
		for i in 6:
			var v := across.rotated(UP,TAU*i/6.0)
			var edge := center+v*float(trap.r)+UP*0.039
			Ink.line(out,edge,edge-v*0.2+v.cross(UP)*0.21,0.052,LAGOON)
			Ink.line(out,edge,edge-v*0.2-v.cross(UP)*0.21,0.052,FOAM)
