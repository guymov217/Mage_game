extends "res://scripts/duel/pairs/door_cast.gd"
## An angled slug strikes first. A separate, visible tension interval
## gives the wearer time to turn the chosen panel away from the mouth.
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Loose := preload("res://scripts/duel/pairs/passed_plate.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const STEEL := Color("9fb3c8")
var outlet := Vector3.INF
var straps := []
var travelling := []
var broken := 0


func start() -> void:
	var from := ground(ev.tip+flat_aim()*float(cfg.entry_m))
	if from.is_finite() and sees(ev.tip,from+UP*0.91):
		outlet = from+UP*0.91
	super()


func release_look() -> Dictionary:
	return {"chunks":[STEEL,Lip.JADE],"sparks":[Color("ffb075"),Lip.JADE],"light":Lip.JADE,"n":13}


func exit_vector(_at: Vector3) -> Vector3:
	var h := 0.39 if spec.form=="rune" else float(cfg.height_m)
	return -flat_aim().rotated(UP,float(cfg.angle_rad))*float(cfg.offset_m)+UP*h


func burst() -> void:
	var target := ground(ev.lock_point)
	var origin := feet_point()
	if not target.is_finite() or not origin.is_finite():
		return
	var at := ground(origin+(target-origin).slide(UP).limit_length(float(cfg.blast_m))+UP*0.36)
	if at.is_finite() and sees(ev.tip,at+UP*0.52):
		_point(at,float(cfg.burst_m),0.76)


func unfold(q: Dictionary) -> void:
	q.end = age+(float(cfg.post_s) if spec.form in ["wall","raise"] else float(cfg.puff_s))
	note("opened",q.exit)


func fold_mouths() -> Array:
	return [outlet] if outlet.is_finite() and (not marks.is_empty() or not fields.is_empty()) else []


func near_door(q: Dictionary, at: Vector3, r: float) -> bool:
	if outlet.is_finite() and at.distance_to(outlet)<=r+0.35 and sees(at,outlet):
		return true
	return super(q,at,r)


func _facing(p: VoxelPart,lp: Vector3,exit: Vector3) -> bool:
	var at := p.to_global(lp)
	var out := (at-p.global_position).normalized()
	return out.dot(at.direction_to(exit))>float(cfg.facing) and at.distance_to(exit)<=float(cfg.range_m) and sees(exit,at)


func _plates(f: Fighter,exit: Vector3) -> Array:
	var result := []
	if f is Creature:
		return result
	var shins := RuneTrap.shins_of(f)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.fighter!=f or p.missing or p.freeze or p.severed or (spec.form=="rune" and p not in shins):
			continue
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if not ad.mat in Iron.METAL or Fighter._cosmetic(ad.id) or not is_instance_valid(ad.node) or ad.has("forge_owner") or not ad.get("anvil",{}).is_empty():
				continue
			if spec.form=="burst" and p==f.torso:
				continue
			var best := -1
			var gap := float(cfg.range_m)
			for i: int in ad.on.size():
				if ad.on[i]!=1:
					continue
				var d := p.to_global(ad.pts[i]).distance_to(exit)
				if d<gap:
					best = i
					gap = d
			if best>=0 and _facing(p,ad.pts[best],exit):
				result.append({"f":f,"p":p,"ad":ad,"ci":best,"lp":ad.pts[best],"gap":gap})
	result.sort_custom(func(a,b):return float(a.gap)<float(b.gap))
	return result


func _press(q: Dictionary,f: Fighter) -> void:
	if not eligible(f,q.single) or struck.has(f.get_instance_id()) or flat_gap(f,q.at)>float(q.r):
		return
	var p := brushes(f,q.exit,float(cfg.range_m)) if f is Creature else (leg(f) if spec.form=="rune" else f.torso)
	if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f or p.freeze:
		return
	var at := skin_at(f,q.exit) if f is Creature else p.global_position
	if at.distance_to(q.exit)>float(cfg.range_m) or not sees(q.exit,at) or Mouth.guarded(self,f,q.gate,at,"space"):
		return
	var d: Vector3 = q.exit.direction_to(at)
	var h := blow(f,p,at,d,budget*float(cfg.hit_k)*float(q.k),"metal")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	h.set_meta(&"exit_point",q.exit)
	eats(h,float(cfg.pit_m)*clampf(sqrt(float(q.k)*spec.power),0.67,1.05))
	var speed := float(cfg.push_mps)*clampf(sqrt(float(q.k)*spec.power),0.58,1.18)
	pay_off(f,d.slide(UP).normalized(),speed,Lip.mark(false),"metal")
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	if q.get("scrambled",false) or not outlet.is_finite():
		return
	var list := _plates(f,q.exit)
	if list.is_empty():
		note("bare",f.get_instance_id())
		return
	var tension := budget*float(q.k)*Tuning.f("combo.payload_share")/float(cfg.snap_s)
	note("tension",tension)
	if tension<Tuning.f("combo.strip.strap_n"):
		note("held_fast",f.get_instance_id())
		return
	var limit := 3 if spec.form=="burst" else 1
	for gear: Dictionary in list:
		if broken+straps.size()>=limit:
			break
		if not Forge.take(self,gear,true):
			continue
		var due := age+float(cfg.snap_s)+0.084*straps.size()
		straps.append({"gear":gear,"gate":q,"due":due})
		q.end = maxf(float(q.end),due+float(cfg.pass_s)+0.16)
		note("taut",gear.p)


func refresh(q: Dictionary,_dt: float,read: bool) -> void:
	if read:
		for f: Fighter in others():
			_press(q,f)


func _free_strap(item: Dictionary,why: String) -> void:
	Forge.release(self,item.gear)
	straps.erase(item)
	note(why,item.gear.p)


func _safe(at: Vector3,r: float) -> bool:
	if not at.is_finite():
		return false
	var sphere := SphereShape3D.new()
	sphere.radius = r
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.collision_mask = MASK
	query.transform = Transform3D(Basis.IDENTITY,at)
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()


func _snip(item: Dictionary) -> void:
	var gear: Dictionary = item.gear
	var exit: Vector3 = item.gate.exit
	if not Forge.live(self,gear) or not eligible(gear.f) or gear.p.fighter!=gear.f or not _facing(gear.p,gear.lp,exit):
		_free_strap(item,"shed")
		return
	if age<float(item.due):
		return
	if not _safe(outlet,0.51) or not Mouth.clear(self,item.gate.at,exit,0.28):
		_free_strap(item,"blocked_transfer")
		return
	var plate := Loose.new()
	var d: Vector3 = gear.p.global_position.direction_to(exit)
	if not plate.drop(self,gear.f,gear.p,gear.ad,d):
		plate.free()
		_free_strap(item,"empty")
		return
	_free_strap(item,"snapped")
	broken += 1
	plate.continuous_cd = true
	var speed := minf(float(cfg.plate_mps),plate.global_position.distance_to(exit)/float(cfg.pass_s))
	plate.linear_velocity = plate.global_position.direction_to(exit)*speed+UP*0.67
	travelling.append({"plate":plate,"gate":item.gate,"end":age+float(cfg.pass_s)+0.13})
	cue("brand_clang",plate.global_position)
	note("stripped",plate.get_instance_id())


func _transfer(q: Dictionary) -> void:
	if not is_instance_valid(q.plate) or age>=float(q.end):
		travelling.erase(q)
		return
	var p: Loose = q.plate
	var exit: Vector3 = q.gate.exit
	var at := p.global_position
	if not sees(at,exit) or at.distance_to(exit)>float(cfg.range_m):
		travelling.erase(q)
		return
	if at.distance_to(exit)>0.43:
		return
	travelling.erase(q)
	if not _safe(outlet,0.51) or not Mouth.clear(self,q.gate.at,exit,0.28):
		return
	p.global_position = outlet
	p.linear_velocity = (flat_aim()+UP*0.42)*1.23
	p.reset_physics_interpolation()
	note("crossed",p.get_instance_id())
	cue("bubble_out",outlet)
	splash(outlet,UP,12,1.78,0.061,[Lip.JADE,STEEL])


func after(_dt: float) -> void:
	for q: Dictionary in straps.duplicate():
		_snip(q)
	for q: Dictionary in travelling.duplicate():
		_transfer(q)


func closed(q: Dictionary) -> void:
	for item: Dictionary in straps.duplicate():
		if item.gate==q:
			_free_strap(item,"unbound")
	for item: Dictionary in travelling.duplicate():
		if item.gate==q:
			travelling.erase(item)


func spark(at: Vector3,r: float) -> void:
	for q: Dictionary in marks+fields:
		if near_door(q,at,r) and sees(at,q.exit):
			q["scrambled"] = true
			closed(q)
			note("scrambled",q.exit)


func retire() -> void:
	for q: Dictionary in straps.duplicate():
		_free_strap(q,"released")
	travelling.clear()
	super()


func details(out: Array) -> void:
	const FineInk := preload("res://scripts/duel/pairs/wing_etch.gd")
	if held>=0.0 and not retired and not jet.is_empty():
		var ray_from: Vector3 = jet.from
		var ray_to: Vector3 = jet.to
		for segment in 10:
			FineInk.line(out,ray_from.lerp(ray_to,segment/10.0),ray_from.lerp(ray_to,(segment+1)/10.0),0.074,Color("bcdafa"),1.02)
	var t := 0.0 if is_instance_valid(court.hud) and court.hud.reduce_motion else age
	if outlet.is_finite() and (not marks.is_empty() or not fields.is_empty()):
		Lip.lip(out,outlet,flat_aim(),0.35,t,0.92)
	for q: Dictionary in fields:
		Lip.lip(out,q.exit,q.dir,0.36,t,0.93)
		for i in 5:
			var d: Vector3 = q.dir.cross(UP).rotated(q.dir,i*TAU/5.0+t)
			Ink.line(out,q.exit+d*0.39,q.exit+d*0.61+q.dir*0.16,0.082,STEEL,0.72)
	for item: Dictionary in straps:
		if not Forge.live(self,item.gear):
			continue
		var a: Vector3 = item.gear.p.to_global(item.gear.lp)
		var b: Vector3 = item.gate.exit
		var side := (b-a).cross(UP).normalized()
		for i in range(-1,2):
			var mid := a.lerp(b,0.5)+side*i*(0.17+0.043*sin(t*12.5))
			Ink.line(out,a,mid,0.046,STEEL)
			Ink.line(out,mid,b,0.046,Lip.JADE,0.83)
