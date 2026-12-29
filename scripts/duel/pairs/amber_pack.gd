extends "res://scripts/duel/pairs/pair_forms.gd"
## A bite comes from the animal's actual hull, never a second invisible
## projectile. Control is unlocked by a wound or a real creature trial.
const Pet := preload("res://scripts/duel/pairs/sized_hunter.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const GOLD := Color("ffbd4d")
const PAPER := Color("f6efd3")
const OCHRE := Color("c14e32")
const DASH := Color("47253c")
const TEAL := Color("70f5d3")
var pets := []
var receipts := []
var used := {}
var reverse := false
var quiet := false
var jet := {}
var reply := {}
var start_at := Vector3.INF
var sent := false
var target_point := Vector3.INF
var center := Vector3.INF
var across := Vector3.RIGHT
var serpentine := false


const Arrival := preload("res://scripts/duel/pairs/forge_contact.gd")


func eligible(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not f.alive or f.untouchable:
		return false
	return Arrival.other_side(self,f) and home.can_hit(f) and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func start() -> void:
	lasting = true
	serpentine = spec.subject=="size"
	var slot := 0 if serpentine else 1
	if ev.result!=null and ev.result.glyphs.size()>slot:
		reverse = ev.result.glyphs[slot].polarity==RecognitionResult.Polarity.REVERSED
	quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	start_at = feet_point()
	center = start_at
	across = flat_aim().cross(UP)
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks":[PAPER,OCHRE,DASH],"sparks":[GOLD,TEAL],"light":GOLD,"n":12}


func can_bite(f: Fighter,single := 0) -> bool:
	if retired or not is_instance_valid(f) or f==source or not f.alive or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	var id := f.get_instance_id()
	if (single!=0 and id!=single) or blocked.has(id) or left_for(f)<0.14:
		return false
	if f is Creature:
		return int(f.memory.get("summoner",-1))!=source.slot
	return not friend(f)


func mobile(f: Fighter) -> bool:
	if not can_bite(f) or Knockback.guarded(f) or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by):
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and float(home.room.yields(f))>0.0)


func control(f: Fighter,span: float) -> float:
	var key := f.get_instance_id()
	if used.has(key) or not mobile(f) or Tuning.i("combo.summon_control_hits")<1:
		return 0.0
	var duration := span*clampf(home.room.dazes(f),0.0,1.0)
	if duration<0.07 or not RuneTrap.claim_control(f,duration):
		return 0.0
	used[key] = true
	return duration


func introduce(a: Vector3,d: Vector3,life: float,small := false) -> Pet:
	if not a.is_finite() or not is_instance_valid(source) or not source.alive:
		return null
	var foot := ground(a+UP*0.19)
	if not foot.is_finite() or not sees(ev.tip,foot+UP*0.31):
		return null
	var pet := Pet.new()
	if not pet.unfold(self,foot,d,life,0,small,float(cfg.hp)):
		pet.free()
		return null
	if not pet.fit(initial(pet)):
		if not pet.fit(Tuning.f("size.min_scale")):
			pet.retire("blocked_floor")
			return null
	pet.track.append(pet.global_position)
	sent = true
	note("appeared",pet.get_instance_id())
	cue("rune_carve",foot)
	return pet


func initial(_pet: Pet) -> float: return 1.0
func diminish(_pet: Pet) -> void: pass
func advance(_pet: Pet,_dt: float) -> void: pass
func landed(_q: Dictionary) -> void: pass
func maintain(_dt: float) -> void: pass
func cleanse(_at: Vector3,_r: float) -> void: pass
func extra() -> bool: return false
func leave() -> void: pass


func bolt() -> void:
	introduce(ev.tip+flat_aim()*0.29,flat_aim(),Tuning.f("combo.beasts.bite_time"))


func beam() -> void:
	super()
	cue("prism_ray",ev.tip)


func wall() -> void:
	var at := spot_ahead()
	if at.is_finite():
		center = at
		var pet := introduce(at-across*float(cfg.half_m),across,float(cfg.pet_s))
		if pet!=null:
			pet.ready_at = age+float(cfg.arm_s)


func rune() -> void:
	var at := spot_ahead()
	var pet := introduce(at,flat_aim(),spec.duration_s+float(cfg.pet_s))
	if pet!=null:
		set_trap(at,float(cfg.rune_m))


func imbue() -> void:
	var pet := introduce(start_at+across*0.64,flat_aim(),spec.duration_s+1.52)
	if pet==null:
		return
	pet.waiting = true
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
	for f: Fighter in others():
		if not can_bite(f) or not coat_from(f,reply) or not is_instance_valid(brushes(f,reply.at,float(cfg.coat_m))):
			continue
		for pet: Pet in pets:
			pet.prey = f.get_instance_id()
			pet.waiting = false
			pet.ready_at = age
			pet.until = age+1.24
		break
	reply.clear()


func _shoulder(pet: Pet) -> void:
	if coat<=0.0:
		pet.retire("unworn")
		return
	var arm := casting_arm() if serpentine else source.torso
	if not is_instance_valid(arm):
		pet.retire("lost")
		coat = 0.0
		return
	var goal := arm.global_position+across*(0.21 if serpentine else 0.48)+UP*(0.14 if serpentine else 0.42)
	var gap := goal-pet.global_position
	if gap.length()>2.68 or pet.move_and_collide(gap)!=null:
		pet.retire("blocked")
		coat = 0.0


func _return_to_sender(pet: Pet,dt: float) -> void:
	if pet.strikes>0 or pet.prey==0:
		return
	var target := pet.choose(float(cfg.coat_m)+0.64,false)
	if target.is_empty():
		return
	if target.gap<=float(cfg.bite_m)*sqrt(pet.amount):
		strike_pet(pet,target)
		return
	var jaw := pet.global_position+pet.hull.position
	var delta: Vector3 = target.at-jaw
	var flat := delta.slide(UP).normalized()
	if not flat.is_zero_approx():
		pet.face = flat
	pet.move_and_collide(delta.limit_length(dt*float(cfg.step_mps)))


func _bite_speed(_pet: Pet, _part: VoxelPart, momentum: float) -> float:
	return clampf(momentum*0.013,0.33,float(cfg.shove_mps))


func strike_pet(pet: Pet,q: Dictionary,squeeze := false) -> bool:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if pet.dead or not can_bite(f,pet.prey) or not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return false
	var jaw := pet.global_position+pet.hull.position
	if not pet.clear_line(jaw,q.at):
		return false
	var d := jaw.direction_to(q.at)
	if d.is_zero_approx():
		d = pet.face
	if warded(f,d,q.at,spec.subject):
		pet.retire("repelled")
		return false
	var momentum := pet.mass_kg*float(cfg.step_mps)
	var j := minf(float(cfg.bite_k)*budget,momentum*0.18)
	var h := blow(f,p,q.at,d,j*(0.64 if p==f.head else 1.0),spec.subject,"blunt" if squeeze else "cut")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	var depth := float(cfg.pit_m)*sqrt(clampf(spec.power,0.41,1.55)*float(cfg.edge_k)*pet.amount)
	eats(h,depth)
	var push := d.slide(UP).normalized()
	if push.is_zero_approx():
		push = pet.face
	var v := minf(Tuning.f("combo.max_push"),_bite_speed(pet,p,momentum))
	var look := {"kind":"plaster","colors":[PAPER,GOLD,OCHRE],"emit":0.42,"fill":0.16,"climb_s":0.1,"burn_s":0.19,"linger_s":0.31}
	pay_off(f,push,v/maxf(0.1,Tuning.f("knockback.gain_hit")),look,"beasts")
	pet.strikes += 1
	pet.snap = age
	pet.ready_at = age+float(cfg.rest_s)
	note("pressure",f.get_instance_id())
	note("bite",p)
	note("mass",pet.mass_kg)
	note("push",v)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if f is Creature and trial_id>0:
		h.set_meta(&"gauge_body",true)
		Arrival.ticket(self,h,f,p)
	receipts.append({"f":f,"p":p,"h":h,"pet":pet,"k":pet.amount,"squeeze":squeeze,"paid":false,"end":age+0.32})
	cue("vine_snap",q.at)
	return true


func _landed(h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> void:
	if retired or f is Creature:
		return
	for q: Dictionary in receipts:
		if q.h==h and q.f==f and q.p==p:
			q.paid = not res.get("blocked",false) and not res.get("cocoon",false) and float(res.get("dmg",0.0))>0.0
			if not q.paid:
				receipts.erase(q)
			return


func _settle() -> void:
	for q: Dictionary in receipts.duplicate():
		if age>=float(q.end) or not is_instance_valid(q.pet) or q.pet.dead or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f:
			receipts.erase(q)
			continue
		if q.f is Creature:
			var stamp: Dictionary = q.h.get_meta(&"forge_arrival",{})
			if stamp.get("target")!=q.f.get_instance_id() or stamp.get("trial")!=trial_id or int(stamp.get("status",-1))<0:
				receipts.erase(q)
				continue
			if stamp.status==0:
				continue
			var limb := stamp.get("receiver") as VoxelPart
			if not eligible(q.f) or not is_instance_valid(limb) or limb.fighter!=q.f or limb.missing or limb.severed:
				receipts.erase(q)
				continue
			q.p = limb
			q.paid = true
		if q.paid:
			receipts.erase(q)
			note("receipt",q.f.get_instance_id())
			landed(q)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive or not home.live():
		retire()
		return
	if held>=0.0:
		jet = stream(dt)
		if not jet.is_empty():
			target_point = jet.to
			if not sent:
				introduce(jet.from+flat_aim()*0.37,flat_aim(),float(cfg.pet_s))
	if spec.form=="beam" and held<0.0:
		target_point = Vector3.INF
	_answer()
	if spec.form=="rune" and not told.has("sprung") and not pets.is_empty():
		var f := sprung(true)
		if f!=null and can_bite(f) and pets[0].clear_line(pets[0].global_position+UP*0.19,skin_at(f,trap.at)):
			pets[0].prey = f.get_instance_id()
			pets[0].until = age+float(cfg.pet_s)
			trap.clear()
		elif trap.is_empty():
			retire()
			return
		elif f!=null:
			told.erase("sprung")
	_settle()
	maintain(dt)
	for pet: Pet in pets.duplicate():
		if not is_instance_valid(pet):
			pets.erase(pet)
		elif age>=pet.until:
			pet.retire("expired")
		elif pet.waiting:
			_shoulder(pet)
		elif spec.form=="imbue":
			_return_to_sender(pet,dt)
		elif trap.is_empty() and age>=pet.ready_at:
			advance(pet,dt)
	if pets.is_empty():
		trap.clear()
		if sent:
			coat = 0.0


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if retired or school not in ["psychic","size"]:
		return
	if school=="size":
		cleanse(at,r)
	for pet: Pet in pets.duplicate():
		if not is_instance_valid(pet):
			continue
		var gap := at.distance_to(pet.global_position+pet.hull.position)
		for point: Vector3 in pet.trailing:
			gap = minf(gap,at.distance_to(point))
		if gap>r+0.19*pet.amount:
			continue
		if school=="psychic":
			pet.retire("scared")
		else:
			diminish(pet)
	if pets.is_empty():
		coat = 0.0
		trap.clear()


func hazard(at: Vector3) -> Vector3:
	for pet: Pet in pets:
		if not pet.waiting and near_flat(at,pet.global_position,float(cfg.bite_m)*pet.amount):
			return pet.global_position
	return Vector3.INF


func busy() -> bool:
	return not pets.is_empty() or not receipts.is_empty() or extra()


func retire() -> void:
	if retired:
		return
	super()
	held = -1.0
	coat = 0.0
	trap.clear()
	receipts.clear()
	leave()
	for pet: Pet in pets.duplicate():
		if is_instance_valid(pet):
			pet.retire()


func _exit_tree() -> void:
	retire()
	super()


func paint(out: Array) -> void:
	if not jet.is_empty() and held>=0.0:
		Ink.line(out,jet.from,jet.to,0.061,GOLD,0.92)
	if not trap.is_empty():
		for i in 6:
			var d := across.rotated(UP,i*TAU/6.0)
			var foot: Vector3 = trap.at+d*float(trap.r)
			Ink.line(out,foot,foot-d*0.15+UP*0.24,0.062,PAPER)
			Ink.line(out,foot,foot-d*0.15+d.cross(UP)*0.19,0.054,GOLD,1.1)
