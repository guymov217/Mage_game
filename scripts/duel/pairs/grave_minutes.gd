extends "res://scripts/duel/pairs/marrow_cast.gd"
## Marrow supplies breakable rigs, admission and the eight paid fronts.
## A timed grave is armed on the floor even on an empty board. Do not
## shortcut Raise by instantly spending whatever happens to be there.
const Tape := preload("res://scripts/duel/pairs/grave_tape.gd")
const GOLD := Color("ffa530")
const PEARL := Color("fff0ac")
const JADE := Color("a6ffa9")
var echoes: Tape


func start() -> void:
	if not home.has_meta(Tape.KEY):
		home.set_meta(Tape.KEY,Tape.new())
		home.get_meta(Tape.KEY).sample(home,0.0)
	echoes = home.get_meta(Tape.KEY)
	tint = GOLD
	rig_role = 5 if spec.subject=="necromancy" else 2
	super()


func release_look() -> Dictionary:
	return {"chunks":[GOLD,Fingers.IVORY,JADE],"sparks":[PEARL,GOLD],"light":GOLD,"n":12}


func _open(q: Dictionary) -> void:
	q.t = age
	q["end"] = age+float(cfg.zone_s)
	q["measure"] = 1.0
	q["peak"] = float(q.r)
	fields.append(q)
	_stage(q)
	setup_site(q)
	_sweep(q)
	note("landed",q.at)


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,_frozen: bool) -> bool:
	if struck.has(f.get_instance_id()) or not _live_foe(f) or not is_instance_valid(p) or p.missing or p.severed or p.fighter!=f:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,spec.subject):
		return false
	var amount := clampf(frac,0.15,1.0)
	var h := blow(f,p,at,d,budget*float(cfg.impact)*amount,spec.subject)
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power*amount),0.52,1.0))
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var dv := minf(Tuning.f("combo.max_push"),float(cfg.push_mps)*sqrt(amount))
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id<=0 else 0
	_watch_section(h,f,p,cells,{"at":h.point,"flat":flat,"k":1.0,"push":dv})
	return true


func _mass_contact(f: Fighter,p: VoxelPart,face: Vector3,flat: Vector3,_k: float,dv: float) -> void:
	if spec.form=="imbue":
		note("sender",f)
		note("returned",f.get_instance_id())
	var look := Anatomy.print_of()
	look.colors = [GOLD,PEARL,Fingers.IVORY]
	pay_off_at(f,flat,dv/maxf(0.1,Tuning.f("knockback.gain_hit")),look,spec.subject,p,face)
	note("pressure",f.get_instance_id())
	flare(face,1.0)
	rider(f,p,face,flat,1.0)


func flare(at: Vector3,k: float) -> void:
	if pops.size()<7:
		pops.append({"at":at,"k":k,"born":age})
	splash(at,UP,7,1.62,0.047,[GOLD,Fingers.IVORY,JADE],0.27)
	cue("bone_click" if spec.subject=="necromancy" else "bubble_in",at)


func glows() -> Array:
	var lamps := []
	for q: Dictionary in marks+fields+pops:
		lamps.append({"at":q.at+UP*0.41,"c":GOLD,"e":1.08,"r":1.61})
		if lamps.size()==2:
			break
	return lamps


func _beat_guard(body: Guard,_dt: float) -> void:
	if Fingers.buried(self,body.global_position) or (body.used_hand and age>=body.release_at):
		body.retire()


func timed_hit(body: Guard,f: Fighter,pt: Vector3) -> bool:
	if body.used_hand or not _live_foe(f) or not body.clear_to(pt):
		return false
	var limb := body.grip_part
	if not is_instance_valid(limb) or limb.severed or limb.missing or limb.fighter!=f:
		return false
	if warded(f,body.face,pt,"necromancy"):
		body.retire()
		return false
	var h := blow(f,limb,pt,body.face,budget*float(cfg.claw_k),"necromancy")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.pit_m)*0.78)
	pay_off(f,body.face,float(cfg.swat_mps)/maxf(0.1,Tuning.f("knockback.gain_hit")),Anatomy.print_of(),"necromancy")
	body.used_hand = true
	body.fist = 1.0
	body.release_at = age+float(cfg.fade_s)
	note("raked",limb)
	cue("bone_crack",pt)
	return true
