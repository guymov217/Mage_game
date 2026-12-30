extends "res://scripts/duel/pairs/buried_iron.gd"
## A polished stud only conducts visible light while it remains
## physically attached. Holding gaze is one exposure, not a damage loop.
const Lights := preload("res://scripts/duel/pairs/spotlight_lights.gd")
const ArcSight := preload("res://scripts/duel/pairs/arc_sight.gd")
const PRISM := &"ord_mirror_slug"
const PEARL := Color("fff5c2")
var lamps := []
var dark := []
var seen_once := {}
var flares := []


func start() -> void:
	accents = PEARL
	outer = Color("5683ad")
	lamps = Lights.Fixtures.fixtures(court)
	super()


func eligible(f: Fighter,single := 0) -> bool:
	if not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or not super(f,single) or DuelDodge.passing(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _arrive(p: SolidPieces.Piece,hit: Dictionary) -> void:
	if p.caster==source and not p.has_meta(&"catcher_hold"):
		super(p,hit)


func _pin_contact(f: Fighter,p: VoxelPart,h: HitEvent,d: Vector3,k: float) -> void:
	super(f,p,h,d,k)
	if not Lights.Shade._blocked(self,h.point) and ArcSight.Sight.sees(self,f,h.point):
		flares.append({"at":h.point,"t":age})
		note("gleam",f.get_instance_id())


func seated(q: Dictionary) -> void:
	q["read"] = age+float(cfg.polish_s)
	q["bright"] = false
	q["dark_at"] = -1.0
	q["at_light"] = Vector3.INF
	q["lock"] = age
	q["stings"] = 0
	q["glint"] = -1.0
	if q.f.has_meta(PRISM) and is_instance_valid(q.f.get_meta(PRISM)):
		return
	q.f.set_meta(PRISM,self)
	q["polished"] = true
	note("silver",q.id)


func unseat(q: Dictionary) -> void:
	if q.get("polished",false) and is_instance_valid(q.f) and q.f.has_meta(PRISM) and q.f.get_meta(PRISM)==self:
		q.f.remove_meta(PRISM)


func shade(at: Vector3,r: float) -> void:
	dark.append({"at":at,"r":r,"end":age+float(cfg.shade_s)})
	for q: Dictionary in changes.values():
		if q.at.distance_to(at)<=r+0.13 and sees(at,q.at):
			q.at_light = Vector3.INF
			q.glint = -1.0
			note("dulled",q.id)


func _beam_from(q: Dictionary,eye: Vector3) -> Vector3:
	if not eye.is_finite() or not sees(eye,q.at) or Lights.Shade._blocked(self,q.at) or Lights.Shade._blocked(self,eye):
		return Vector3.INF
	for row: Dictionary in Lights.brightest(self,eye,float(cfg.range_m)):
		if float(row.lux)<Tuning.f("combo.mirror_slug.min_light") or not ArcSight.Sight.sees(self,q.f,row.at):
			continue
		if not Lights.visible(self,row,q.at,float(cfg.range_m)):
			continue
		return row.at
	return Vector3.INF


func _sting(q: Dictionary,eye: Vector3) -> void:
	var f: Fighter = q.f
	var brow := ArcSight.Sight.brow(f)
	if not is_instance_valid(brow) or brow.stone or brow.severed or brow.missing or brow.fighter!=f or not ArcSight.can_close(self,f):
		return
	var d: Vector3 = q.at.direction_to(eye)
	if d.is_zero_approx():
		d = q.at_light.direction_to(eye)
	if d.is_zero_approx() or DuelWard.covers(f,d):
		return
	var h := blow(f,brow,eye,d,budget*float(cfg.sting_k),"metal","burn",Tuning.f("combo.mirror_slug.glare_burn"))
	if h!=null:
		h.set_meta(&"school_trial",true)
		h.set_meta(&"bone_safe",true)
		h.set_meta(&"mirror_sting",true)
		eats(h,float(cfg.pit_m)*0.34)
		q.stings += 1
		note("sting",q.id)


func tick_pin(q: Dictionary,_dt: float) -> void:
	if not q.get("polished",false) or not q.f.has_meta(PRISM) or q.f.get_meta(PRISM)!=self or age<float(q.read):
		return
	q.read = age+float(cfg.read_s)
	var eye := ArcSight.Sight.point(q.f)
	q.at_light = _beam_from(q,eye)
	if not q.at_light.is_finite():
		if float(q.dark_at)<0.0:
			q.dark_at = age
		if age-float(q.dark_at)>=float(cfg.rest_s):
			q.bright = false
		return
	q.dark_at = -1.0
	if q.bright or age<float(q.lock):
		return
	q.bright = true
	q.lock = age+float(cfg.rest_s)
	q.glint = age+0.19
	var id := int(q.f.get_instance_id())
	if not seen_once.has(id):
		seen_once[id] = true
		ArcSight.close(self,q.f,Tuning.f("combo.mirror_slug.glare_s"))
	elif int(q.stings)<int(cfg.sting_cap):
		_sting(q,eye)


func upkeep(dt: float) -> void:
	super(dt)
	dark = dark.filter(func(q):return age<float(q.end))
	flares = flares.filter(func(q):return age-float(q.t)<0.19)


func extra() -> bool:
	return super() or not flares.is_empty()


func _gleam(out: Array,at: Vector3,k: float) -> void:
	for i in 4:
		var ray := UP.rotated(flat_aim(),i*PI/2.0+0.31)
		Ink.line(out,at,at+ray*k*(0.21 if i%2 else 0.35),0.045*k,PEARL,1.31)


func details(out: Array) -> void:
	if spec.form=="beam" and held>=0.0 and not retired and not jet.is_empty():
		var ray_in: Vector3 = jet.from
		var ray_out: Vector3 = jet.to
		var ray_len := ray_in.distance_to(ray_out)
		if ray_len>0.01:
			var ray_axis := ray_in.direction_to(ray_out)
			var ray_side := ray_axis.cross(UP).normalized() if absf(ray_axis.y)<0.93 else Vector3.RIGHT
			var ray_steps := clampi(ceili(ray_len/0.096),1,176)
			for ray_i: int in ray_steps:
				var ray_pt := ray_in.lerp(ray_out,(ray_i+0.5)/ray_steps)
				out.append(VoxelShape.cube(ray_pt,0.099,STEEL if ray_i%6 else PEARL,0.97))
				if ray_i%13==5:
					var glint_dir := ray_side.rotated(ray_axis,0.54 if quiet else age*2.4)
					Ink.line(out,ray_pt-glint_dir*0.131,ray_pt+glint_dir*0.131,0.066,PEARL,1.32)
	super(out)
	for flash_: Dictionary in flares:
		_gleam(out,flash_.at,1.15)
	for q: Dictionary in changes.values():
		if not _attached(q) or not q.get("polished",false):
			continue
		_gleam(out,q.at,0.51)
		if not q.at_light.is_finite() or age>=float(q.glint):
			continue
		var eye := ArcSight.Sight.point(q.f)
		if not eye.is_finite():
			continue
		Ink.line(out,q.at,q.at.move_toward(q.at_light,0.76),0.037,STEEL,1.11)
		Ink.line(out,q.at,eye,0.058,PEARL,1.22)
		_gleam(out,eye,1.23)
