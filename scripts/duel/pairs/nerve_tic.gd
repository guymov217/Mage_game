extends "res://scripts/duel/pairs/plate_arc.gd"
## The nervous beat catches the physical release, never the recognizer.
## The lit hand announces each short window. The other hand is clear.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const TAG := &"ord_tic"
const PINK := Color("ff83b4")
var rhythms := {}


func eligible(f: Fighter) -> bool:
	if not super(f):
		return false
	if f is Creature:
		var slot := int(f.memory.get("summoner",-1))
		if slot>=0 and (slot==source.slot or SpellHits.teammate(slot,source)):
			return false
	return true


func others() -> Array:
	var bodies := super()
	if spec.form!="rune":
		return bodies
	# Filter before PairForms.sprung elects and records a foot. An ally
	# standing on the rune must not hide the hostile next in line.
	return bodies.filter(func(f):return eligible(f))


func release_look() -> Dictionary:
	return {"chunks":[GOLD,PINK],"light":GOLD,"sparks":[WHITE,PINK],"n":14}


func _free(f: Fighter) -> bool:
	if is_instance_valid(f) and f.has_meta(&"ord_clear_mind"):
		return false
	if not eligible(f) or Knockback.guarded(f) or is_instance_valid(f.grabbed_by) or f.state in ["down","rising"]:
		return false
	return not f is Creature or (not f.boss and not f.reactor().guarded() and home.room.yields(f)>0.0)


func after_burn(f: Fighter,p: VoxelPart,linked: bool) -> void:
	if not _free(f) or f.has_meta(TAG) or Tuning.i("combo.zone_control_hits")<1:
		return
	if linked and not Sight.sees(self,f,ev.tip):
		return
	var side := ""
	if not f is Creature:
		var h: Caster = home.room.hand(f.slot)
		if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f!=f:
			return
		side = h.wizard.wand_side()
	var span := Tuning.f("combo.lt_psychic.tic_s")*clampf(home.room.dazes(f),0.0,1.0)
	if linked:
		span *= Tuning.f("combo.chain_link_share")/Tuning.f("combo.payload_share")
	if span<float(cfg.warn_s) or not RuneTrap.claim_control(f,span):
		return
	var id := f.get_instance_id()
	var limb: VoxelPart = p if side=="" else f.by_name.get("forearm"+side,p)
	f.set_meta(TAG,self)
	rhythms[id] = {"f":f,"id":id,"side":side,"p":limb,"end":age+span,"next":age+float(cfg.warn_s),
		"until":-1.0,"sign":-1.0,"beats":0,"spent":false}
	note("rhythm",id)


func _remove(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	rhythms.erase(q.id)


func _ready_hand(q: Dictionary) -> bool:
	if not is_instance_valid(q.f) or not _free(q.f) or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.freeze:
		return false
	if q.side!="":
		var h: Caster = home.room.hand(q.f.slot)
		if not is_instance_valid(h) or not is_instance_valid(h.wizard) or h.wizard.f!=q.f or h.wizard.wand_side()!=q.side:
			return false
	return q.f.has_meta(TAG) and q.f.get_meta(TAG)==self and age<float(q.end)


func twitch(event: CastEvent) -> bool:
	if retired or not is_instance_valid(event.caster) or not is_instance_valid(event.caster.f) or event.has_meta(TAG):
		return false
	var q: Dictionary = rhythms.get(event.caster.f.get_instance_id(),{})
	if q.is_empty() or not _ready_hand(q) or q.spent or age>=float(q.until) or event.aim_dir.is_zero_approx():
		return false
	var reach := event.tip.distance_to(event.lock_point)
	var angle := deg_to_rad(float(cfg.kick_deg))*float(q.sign)
	event.aim_dir = event.aim_dir.rotated(UP,angle).normalized()
	event.lock_point = event.tip+event.aim_dir*reach
	event.lock_normal = -event.aim_dir
	event.set_meta(TAG,true)
	q.spent = true
	note("twitched",angle)
	return true


func tick_images(_dt: float) -> void:
	for q: Dictionary in rhythms.values():
		if not _ready_hand(q):
			_remove(q)
			continue
		if age<float(q.next):
			continue
		q.sign = -float(q.sign)
		q.next = age+Tuning.f("combo.lt_psychic.beat_s")
		q.until = age+float(cfg.window_s)
		q.beats += 1
		q.spent = false
		var axis := flat_aim().cross(UP)*float(q.sign)
		var p: VoxelPart = q.p
		p.apply_central_impulse(axis*p.mass*float(cfg.tic_mps)*clampf(home.room.yields(q.f),0.0,1.0))
		cue("fuse_spit",p.global_position)
		note("beat",q.beats)


func _clear_line(a: Vector3,b: Vector3,r: float) -> void:
	for q: Dictionary in rhythms.values():
		if is_instance_valid(q.p) and (near_line(a,b,q.p.global_position,r+0.19) or near_line(a,b,Sight.point(q.f),r+0.14)):
			_remove(q)
			note("stilled",q.id)


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	_clear_line(a,b,r)


func felt(school: String,at: Vector3,r: float,power: float,origin: Vector3) -> void:
	super(school,at,r,power,origin)
	if school in ["light","earth"]:
		_clear_line(at,at,r)


func lingering() -> bool:
	return not rhythms.is_empty()


func end_images() -> void:
	for q: Dictionary in rhythms.values():
		_remove(q)


func _exit_tree() -> void:
	end_images()
	super()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in rhythms.values():
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.global_position
		var hot := age<float(q.until)
		var n := flat_aim().cross(UP)*float(q.sign)*(1.0 if hot else -1.0)
		var u := 1.0-clampf((float(q.next)-age)/Tuning.f("combo.lt_psychic.beat_s"),0.0,1.0)
		var end := a+n*(0.49 if hot else 0.31*u)
		Ink.line(out,a,end,0.067,GOLD if hot else PINK,1.22)
		for s: int in [-1,1]:
			Ink.line(out,end,end-n*0.13+UP*s*0.11,0.047,WHITE if hot else PINK,1.04)
