extends "res://scripts/duel/pairs/spectral_current.gd"
## The first ray still stops on a body. Every further jump needs a
## bleeding, reachable patient and a clear physical lane. Dry cuts count.
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
const Knot := preload("res://scripts/duel/pairs/suture_knot.gd")
const FieldStop := preload("res://scripts/duel/pairs/ground_arc.gd")
const GREEN := Color("96ff82")
var tied := []
var helped := {}
var mend_due := {}
var blooms := []


func release_look() -> Dictionary:
	return {"chunks":[GREEN,SKY,GOLD],"sparks":[WHITE,GREEN],"light":GREEN,"n":13}


func _patient(f: Fighter) -> bool:
	return Suture.friendly(self,f) and home.can_hit(f) and not DuelDodge.passing(f) and is_instance_valid(f.torso)


func others() -> Array:
	var candidates := super()
	return candidates.filter(func(f):return eligible(f)) if spec.form=="rune" else candidates


func eligible(f: Fighter) -> bool:
	if not is_instance_valid(f) or f==source:
		return false
	if _patient(f):
		return Suture.has_wound(f) and not helped.has(f.get_instance_id())
	if not super(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return true


func warded(f: Fighter,way: Vector3,at: Vector3,school: String) -> bool:
	return not _patient(f) and super(f,way,at,school)


func _mend(f: Fighter) -> bool:
	if not _patient(f):
		return false
	var id := f.get_instance_id()
	if (helped.has(id) and spec.form!="beam") or age<float(mend_due.get(id,-1.0)):
		return false
	var cuts := Suture.wounds(f)
	if cuts.is_empty() or not Suture.close(cuts[0]):
		return false
	var p: VoxelPart = cuts[0]
	helped[id] = true
	mend_due[id] = age+float(cfg.beam_s)*0.94
	blooms.append({"p":p,"born":age})
	note("mended",id)
	note("stitch",p.part_name)
	cue("snow_glint",p.global_position)
	return true


func zap(f: Fighter,p: VoxelPart,a: Vector3,d: Vector3,k: float,linked: bool) -> bool:
	if _patient(f):
		return _mend(f)
	var return_cut := spec.form=="imbue" and Suture.has_wound(f)
	if not super(f,p,a,d,k,linked):
		return false
	if return_cut:
		_mend(source)
	return true


func after_burn(f: Fighter,_p: VoxelPart,linked: bool) -> void:
	var tie := Knot.bind(self,f,0.66 if linked else 1.0)
	if is_instance_valid(tie):
		tied.append(tie)


func _seek(a: Vector3,reach: float,axis: Vector3,previous: Dictionary) -> Dictionary:
	var best := {}
	var count := 0
	var severity := 0.0
	var near_gap := INF
	for f: Fighter in Growth.bodies():
		if not is_instance_valid(f) or f==previous.get("f") or f==source and previous.is_empty():
			continue
		var id := f.get_instance_id()
		if helped.has(id) or struck.has(id) or not (_patient(f) or eligible(f)):
			continue
		var wounds := Suture.wounds(f)
		if wounds.is_empty() or wounds.size()<count:
			continue
		var site := {"at":skin_at(f,a),"f":f,"kind":"body"}
		if Wire.nearest(self,[site],a,reach,axis,previous).is_empty():
			continue
		var weight := float(wounds[0].artery)+float(wounds[0].bleed)
		var gap := a.distance_to(site.at)
		if wounds.size()==count and (weight<severity or (is_equal_approx(weight,severity) and gap>=near_gap)):
			continue
		near_gap = gap
		severity = weight
		count = wounds.size()
		best = site
	return best


func conduct_order(q: Dictionary) -> void:
	var chosen := {}
	if spec.form in ["bolt","beam","burst"]:
		var origin: Vector3 = q.a
		chosen = _seek(origin,origin.distance_to(q.b),origin.direction_to(q.b),{})
		if not chosen.is_empty():
			q.b = chosen.at
			note("sought",chosen.f.get_instance_id())
	fork(route(q,{},chosen))


func _loop(current: Dictionary,to: Vector3) -> bool:
	var a: Vector3 = current.at
	if FieldStop.stop(court,a,to).is_finite():
		note("grounded",a)
		return false
	var skip: Array[RID] = []
	var old: Fighter = current.get("f")
	if is_instance_valid(old):
		for p: VoxelPart in old.parts:
			if is_instance_valid(p):
				skip.append(p.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(a,to,SolidPieces.mask(),skip)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var part := hit.get("collider") as VoxelPart
	if not is_instance_valid(part) or part.fighter!=source or part.missing or part.severed or not _mend(source):
		return false
	arcs.append({"a":a,"b":hit.position,"born":age})
	note("looped",source.slot)
	return true


func fork(hit: Dictionary,_skip := Vector3.INF) -> void:
	if hit.is_empty() or quota<=0 or spec.form=="imbue" or not is_instance_valid(hit.get("f")):
		return
	var current := hit
	while quota>0:
		var target := _seek(current.at,Tuning.f("lightning.chain_range_m"),Vector3.ZERO,current)
		if target.is_empty():
			return
		quota -= 1
		if target.f==source:
			if _loop(current,target.at):
				note("links",Tuning.i("lightning.chain_links")-quota)
			return
		var link := {"a":current.at,"b":target.at,"k":Tuning.f("combo.chain_link_share"),"linked":true}
		current = route(link,current,target,true)
		if current.is_empty():
			return
		note("links",Tuning.i("lightning.chain_links")-quota)


func nova() -> void:
	super()
	if _mend(source):
		note("self",source.slot)


func blade(a: Vector3,b: Vector3,r: float) -> void:
	for tie: Node in tied:
		Knot.cut(self,tie,a,b,r,"severed")


func flame(at: Vector3,r: float) -> void:
	for tie: Node in tied:
		Knot.cut(self,tie,at,at,r,"burnt")


func tick_images(_dt: float) -> void:
	blooms = blooms.filter(func(q):return age-float(q.born)<0.36)
	tied = tied.filter(func(tie):return is_instance_valid(tie) and not tie.done)


func lingering() -> bool:
	return not tied.is_empty() or not blooms.is_empty()


func end_images() -> void:
	for tie: Node in tied:
		if is_instance_valid(tie) and not tie.done:
			tie.release("gone")
	tied.clear()
	blooms.clear()


func paint(out: Array) -> void:
	super(out)
	for q: Dictionary in blooms:
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.global_position
		var lift := (age-float(q.born))*0.95
		for i in 4:
			var d := flat_aim().rotated(UP,i*TAU/4.0)
			Ink.line(out,a,a+d*0.17+UP*lift,0.067,GREEN,1.26)
			Ink.line(out,a+d*0.17+UP*lift,a+UP*(lift+0.14),0.039,WHITE,1.06)
	for pos: Vector3 in posts:
		var u := pos+UP*1.46
		for n in 3:
			var wing := flat_aim().rotated(UP,n*TAU/3.0)
			Ink.line(out,u,u+wing*0.21+UP*0.25,0.08,GREEN,0.91)
			Ink.line(out,u+wing*0.21+UP*0.25,u+UP*0.37,0.043,SKY,1.13)
