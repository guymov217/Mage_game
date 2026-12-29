extends "res://scripts/duel/pairs/mass_front.gd"
## One physical contact for the lens. Neither the larger body nor a
## second field gives it another turn at the same target.
const Lens := preload("res://scripts/duel/pairs/lens_bevel.gd")


func release_look() -> Dictionary:
	var ink := Lens.ink(spec.subject,spec.payload)
	return {"chunks":ink,"sparks":[ink[2],ink[3]],"light":ink[1],"n":13}


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	var out := []
	Lens.gem(out,spec.subject,spec.payload,Vector3.ZERO,lens.k,0.0 if quiet else t)
	return out


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.missing or p.severed:
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,spec.subject):
		return false
	var strength := clampf(frac*load_k(level),0.14,1.0)
	var cells: int = (f as Creature).visual.cell_count() if _check_scales and f is Creature and trial_id <= 0 else 0
	var h := blow(f,p,at,d,budget*float(cfg.impact)*strength,spec.subject)
	if h==null:
		return false
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"school_trial",true)
	h.set_meta(&"measured_cast",get_instance_id())
	eats(h,float(cfg.pit_m)*clampf(sqrt(spec.power*strength),0.54,1.0))
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var push := 0.0 if spec.payload=="arcane" else float(cfg.push_mps)*sqrt(strength)
	if _check_scales:
		_watch_section(h,f,p,cells,{"at":h.point, "flat":flat, "k":level, "push":push})
	else:
		# Red Lens must snapshot wounds and dress the event before delivery.
		_lens_contact(f,p,h.point,flat,level,push)
	return true


func _finish_measures() -> void:
	for q: Dictionary in _measure_hits.take(self):
		var section := _accepted_section(q)
		if section != null and not q.f.untouchable and BodyStep.hostile(self,q.f):
			_lens_contact(q.f,section,q.at,q.flat,q.k,q.push)


func _lens_contact(f: Fighter, p: VoxelPart, face: Vector3, flat: Vector3, k: float, push: float) -> void:
	var look := DrawGauge.pay(spec.subject)
	look.colors = Lens.ink(spec.subject,spec.payload)
	note("pressure",f.get_instance_id())
	note("scale_hit",k)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	flare(face,k)
	rider(f,p,face,flat,k)
	pay_off_at(f,flat,push/maxf(0.1,Tuning.f("knockback.gain_hit")),look,spec.subject,p,face)


func flare(at: Vector3, k: float) -> void:
	if pops.size()<7:
		pops.append({"at":at,"k":k,"born":age})
	splash(at,UP,7,1.53,0.048,Lens.ink(spec.subject,spec.payload),0.77)
	if not told.has("snap"):
		cue("impact_floor",at)
		note("snap",at)


func paint(out: Array) -> void:
	Lens.sketch(self,out)
	details(out)


func glows() -> Array:
	var lights := []
	for q: Dictionary in marks+fields+pops:
		lights.append({"at":q.at+UP*0.46,"e":0.96,"r":1.91,"c":Lens.ink(spec.subject,spec.payload)[1]})
		if lights.size()==3:
			break
	return lights
