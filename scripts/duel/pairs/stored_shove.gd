extends "res://scripts/duel/pairs/buried_iron.gd"
## Entry damage and lodging are immediate. The school-trial flag
## suppresses the generic impulse. One stored impulse is discharged
## from the original direction even if the owner turns away.
const GOLD := Color("ffc951")
var pending := {}
var paid := {}
var combined := {}


func start() -> void:
	accents = GOLD
	outer = Color("37496c")
	super()


func _impact(f: Fighter,p: VoxelPart,at: Vector3,way: Vector3,frac: float,_frozen: bool) -> bool:
	if not eligible(f) or DuelDodge.passing(f) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return false
	var id := f.get_instance_id()
	var repeat := struck.has(id)
	if paid.has(id) or repeat and (not pending.has(id) or spec.form not in ["beam","burst"] or int(combined.get(id,0))>=2):
		return false
	var d := flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f,d,at,"metal"):
		return false
	var k := clampf(frac,0.17,1.0)
	var h := blow(f,p,at,d,budget*(0.118 if repeat else float(cfg.impact)*k),"metal")
	if h==null:
		return false
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"stored_shove",true)
	eats(h,float(cfg.pit_m)*(0.49 if repeat else clampf(sqrt(spec.power*k),0.58,1.0)))
	var flat := d.slide(UP).normalized()
	if flat.is_zero_approx():
		flat = flat_aim()
	var dv := float(cfg.push_mps)*sqrt(k)*clampf(sqrt(spec.power),0.69,1.04)
	if repeat:
		combined[id] = int(combined.get(id,0))+1
		pending[id].dv = minf(Tuning.f("combo.max_push"),float(pending[id].dv)+dv*0.27)
		note("stacked",combined[id])
	else:
		pending[id] = {"f":f,"p":p,"id":id,"dir":flat,"dv":minf(Tuning.f("combo.max_push"),dv),
			"born":age,"due":age+Tuning.f("combo.time_replay_s"),"lp":p.to_local(h.point),"pin":0}
		note("stored",id)
		note("pressure",id)
		if spec.form=="imbue":
			note("returned",id)
		body_affected.emit(f)
	_pin_contact(f,p,h,flat,k)
	flare(h.point,level)
	return true


func seated(q: Dictionary) -> void:
	var id: int = q.f.get_instance_id()
	if pending.has(id) and pending[id].p==q.p:
		pending[id].pin = q.id


func _break(q: Dictionary,why: String) -> void:
	pending.erase(q.id)
	paid[q.id] = true
	note(why,q.id)


func unseat(q: Dictionary) -> void:
	if not is_instance_valid(q.f):
		return
	var id: int = q.f.get_instance_id()
	if pending.has(id) and int(pending[id].pin)==int(q.id):
		_break(pending[id],"dislodged")


func braced(f: Fighter) -> bool:
	if f.holding!=null or is_instance_valid(f.grabbed_by):
		return true
	if f is Creature:
		return f.reactor()!=null and f.reactor().gripped()
	var floor_ := ground(f.torso.global_position)
	return floor_.is_finite() and f.torso.global_position.y-floor_.y<float(cfg.low_m)*f.S


func _cash(q: Dictionary) -> void:
	var f: Fighter = q.f
	pending.erase(q.id)
	paid[q.id] = true
	if not eligible(f) or DuelDodge.passing(f) or Knockback.guarded(f):
		note("evaded",q.id)
		return
	var dv := float(q.dv)
	if braced(f):
		dv *= Tuning.f("combo.stored_shove.brace_mult")
		note("braced",q.id)
	dv = minf(dv,minf(Tuning.f("combo.max_push"),float(home.room.limits().dv_mps)))
	var mass := Knockback.body_mass(f)
	if f is Creature:
		mass = minf(mass,Knockback.body_mass(source))*clampf(float(home.room.yields(f)),0.0,1.0)
	var j := dv*mass/maxf(0.1,Tuning.f("knockback.gain_hit")*Knockback.school_k("metal"))
	var speed := Knockback.push_only(f,j,q.dir,f.torso.global_position,"metal")
	note("paid_off",f)
	note("whump",q.dir)
	note("speed",speed)
	cue("brand_clang",f.torso.global_position)
	splash(f.torso.global_position,q.dir,15,3.06,0.084,[STEEL,GOLD,outer],1.17)


func upkeep(dt: float) -> void:
	super(dt)
	for q: Dictionary in pending.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.p) or not q.f.alive or q.p.missing or q.p.severed or q.p.fighter!=q.f:
			_break(q,"gone")
		elif age>=float(q.due):
			_cash(q)


func _clear_clocks(at: Vector3,r: float,why: String) -> void:
	for q: Dictionary in pending.values():
		if is_instance_valid(q.p) and _near(at,at,q.p.to_global(q.lp),r+0.29):
			_break(q,why)


func felt(school: String,at: Vector3,r: float,_power: float,_from: Vector3) -> void:
	if school=="chaos":
		_clear_clocks(at,r,"scrambled")


func spark(at: Vector3,r: float) -> void:
	_clear_clocks(at,r,"dislodged")
	super(at,r)


func extra() -> bool:
	return not pending.is_empty() or super()


func retire() -> void:
	# The metal body may already belong to another live effect.
	for p: SolidPieces.Piece in thrown.duplicate():
		if p.caster!=source or p.has_meta(&"catcher_hold") or p.has_meta(&"catcher_return"):
			thrown.erase(p)
	super()


func stop_all() -> void:
	pending.clear()
	super()


func details(out: Array) -> void:
	super(out)
	for q: Dictionary in pending.values():
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.to_global(q.lp)-q.dir*0.14
		var d: Vector3 = q.dir
		var t := clampf((age-float(q.born))/Tuning.f("combo.time_replay_s"),0.0,1.0)
		for j in 12:
			var side := UP.rotated(d,-TAU*j/12.0)
			var p := a+side*0.38
			Ink.line(out,p,p+side*(0.079 if j%3==0 else 0.041),0.059,GOLD if j/12.0<=t else STEEL,1.04)
		Ink.line(out,a,a+UP.rotated(d,0.0 if quiet else -TAU*t)*0.31,0.082,GOLD,1.18)
		Ink.line(out,a,a+d*0.71,0.061,STEEL,0.84)
