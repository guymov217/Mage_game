extends "res://scripts/duel/pairs/iron_rod.gd"
## Iron lodges as usual. A second real approaching missile can startle
## a witness. Passing steel, friendly fire and the first fan cannot.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const PINK := Color("ff8bc9")
const TAG := &"ord_tic"
var witnesses := {}
var startled := []


func start() -> void:
	# Reuse the grounded iron carrier and its original attachment receipt.
	grounded = true
	super()


func eligible(f: Fighter,single := 0) -> bool:
	if not super(f,single):
		return false
	if f is Creature:
		var slot := int(f.memory.get("summoner",-1))
		if slot>=0 and (slot==source.slot or SpellHits.teammate(slot,source)):
			return false
	return true


func release_look() -> Dictionary:
	return {"chunks":[PINK,STEEL],"light":PINK,"sparks":[STEEL,IRIS],"n":13}


func _pin_contact(f: Fighter,p: VoxelPart,h: HitEvent,d: Vector3,k: float) -> void:
	super(f,p,h,d,k)
	if not mobile(f) or f.has_meta(TAG) or not Sight.sees(self,f,ev.tip):
		return
	var span := Tuning.f("combo.flinch.duration_s")*clampf(home.room.dazes(f),0.0,1.0)
	if span<0.17 or Tuning.i("combo.zone_control_hits")<1:
		return
	var id := f.get_instance_id()
	witnesses[id] = {"f":f,"id":id,"end":age+span,"flinched":false,"off":-1.0,"spent":false,
		"seen":{},"at":h.point,"sign":1.0}
	note("witness",id)


func _threat(q: Dictionary,p: SolidPieces.Piece) -> bool:
	var f: Fighter = q.f
	if p.state!=SolidPieces.FLY or p.owner_id==get_instance_id() or not is_instance_valid(p.caster) or p.caster==f or q.seen.has(p.id):
		return false
	if p.school!="metal" and not p.mat.begins_with("metal"):
		return false
	if not f is Creature and not p.caster is Creature and SpellHits.teammate(p.caster.slot,f):
		return false
	var eye := Sight.point(f)
	if not eye.is_finite() or p.pos.distance_to(eye)>Tuning.f("combo.flinch.trigger_m"):
		return false
	var delta := f.torso.global_position-p.pos
	var v := p.vel.normalized()
	if delta.dot(v)<=0.01 or (delta-v*delta.dot(v)).length()>float(cfg.pass_m)+p.radius:
		return false
	return Sight.sees(self,f,p.pos)


func _startle(q: Dictionary,p: SolidPieces.Piece) -> void:
	var f: Fighter = q.f
	q.seen[p.id] = true
	if q.flinched or f.has_meta(TAG) or not RuneTrap.claim_control(f,float(cfg.startle_s)):
		return
	q.flinched = true
	q.at = p.pos
	q.off = age+float(cfg.startle_s)
	var side := p.vel.normalized().cross(UP).normalized()
	if side.is_zero_approx():
		side = flat_aim().cross(UP)
	q.sign = 1.0 if side.dot(p.pos-f.torso.global_position)>=0.0 else -1.0
	var axis := side*float(q.sign)
	var speed := float(cfg.recoil_mps)*clampf(home.room.yields(f),0.0,1.0)
	var dv := Knockback._cap(f,-axis*speed)
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.missing and not part.severed and not part.freeze:
			part.apply_central_impulse(dv*part.mass)
	if not f is Creature:
		var h: Caster = home.room.hand(f.slot)
		if is_instance_valid(h) and is_instance_valid(h.wizard) and h.wizard.f==f and is_instance_valid(h.input):
			if h.input.drawing:
				h.input.cancel("held")
				note("interrupted",q.id)
			else:
				f.set_meta(TAG,self)
	cue("brand_clang",p.pos)
	startled.append({"a":Sight.point(f),"axis":axis,"born":age})
	note("flinched",p.id)


func twitch(event: CastEvent) -> bool:
	if retired or not is_instance_valid(event.caster) or not is_instance_valid(event.caster.f) or event.has_meta(TAG):
		return false
	var q: Dictionary = witnesses.get(event.caster.f.get_instance_id(),{})
	if q.is_empty() or q.spent or age>=float(q.off) or not eligible(q.f) or event.aim_dir.is_zero_approx():
		return false
	var reach := event.tip.distance_to(event.lock_point)
	event.aim_dir = event.aim_dir.rotated(UP,deg_to_rad(Tuning.f("combo.flinch.aim_jerk_deg"))*float(q.sign))
	event.lock_point = event.tip+event.aim_dir*reach
	event.lock_normal = -event.aim_dir
	event.set_meta(TAG,true)
	q.spent = true
	note("flick",q.id)
	return true


func _clear(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(TAG) and q.f.get_meta(TAG)==self:
		q.f.remove_meta(TAG)
	witnesses.erase(q.id)


func upkeep(dt: float) -> void:
	super(dt)
	startled = startled.filter(func(q):return age-float(q.born)<0.29)
	for q: Dictionary in witnesses.values():
		if age>=float(q.end) or not is_instance_valid(q.f) or not eligible(q.f) or not mobile(q.f) or (q.flinched and age>=float(q.off)):
			_clear(q)
			continue
		for p: SolidPieces.Piece in court.solid.live():
			if _threat(q,p):
				_startle(q,p)
				break


func lit_segment(a: Vector3,b: Vector3,r: float,_skin: Fighter) -> void:
	for q: Dictionary in witnesses.values():
		if is_instance_valid(q.f):
			var eye := Sight.point(q.f)
			if eye.is_finite() and _near(a,b,eye,r+0.21):
				_clear(q)
				note("calmed",q.id)


func felt(school: String,at: Vector3,r: float,_energy: float,_origin: Vector3) -> void:
	if school=="light":
		lit_segment(at,at,r,null)


func stop_all() -> void:
	for q: Dictionary in witnesses.values():
		_clear(q)
	startled.clear()
	super()


func extra() -> bool:
	return super() or not witnesses.is_empty() or not startled.is_empty()


func details(out: Array) -> void:
	for q: Dictionary in witnesses.values():
		if not is_instance_valid(q.f):
			continue
		var eye := Sight.point(q.f)
		if eye.is_finite():
			var n := flat_aim().cross(UP)
			for side: int in [-1,1]:
				var a := eye+n*0.27*side
				Ink.line(out,a-UP*0.06,a+UP*0.27,0.059,STEEL,0.86)
				Ink.line(out,a+UP*0.27,a+UP*0.34-n*0.16*side,0.045,PINK,1.11)
	for s: Dictionary in startled:
		for i in 4:
			var a: Vector3 = s.a+s.axis*(0.36+i*0.09)
			Ink.line(out,a-UP*0.22,a+UP*0.26+s.axis*0.22,0.049,PINK,1.27)
