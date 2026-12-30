extends "res://scripts/duel/pairs/relay_light.gd"
## One real optical entry per opponent. The actual sender of a coat
## is the only eligible first target, not a bystander next to a sleeve.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const PEARL := Color("fffde5")
var enamel := Color("62caff")
var reply := {}
var still_frame := false
var stars := []


func start() -> void:
	still_frame = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":[enamel,PEARL],"light":PEARL,"sparks":[enamel,PEARL],"n":14}


func targetable(f: Fighter) -> bool:
	if retired or not is_instance_valid(source) or not source.alive or not is_instance_valid(f) or f==source or not home.can_hit(f) or not f.alive or not is_instance_valid(f.torso) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func _light_target(f: Fighter) -> bool:
	return targetable(f)


func others() -> Array:
	return super().filter(func(f):return targetable(f))


func relay(f: Fighter,from: Vector3,low: bool,k := 1.0) -> void:
	if targetable(f) and not struck.has(f.get_instance_id()):
		super(f,from,low and not f is Creature,k)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func focus(hit: Dictionary,at: Vector3,d: Vector3,k: float) -> void:
	var f: Fighter = hit.get("fighter")
	var p: VoxelPart = hit.get("part")
	if not targetable(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.fighter!=f or p.severed or p.missing:
		return
	var h := skin_hit(f,p,d,float(cfg.hit_k)*k,enamel)
	if h==null:
		return
	h.heat = 0.17
	stars.append({"at":at,"born":age})
	note("pressure",f.get_instance_id())
	if spec.form=="imbue":
		note("returned",f)
	gained(f,p,at,d,k)


func gained(_f: Fighter,_p: VoxelPart,_at: Vector3,_d: Vector3,_k: float) -> void: pass


func work(dt: float) -> void:
	super(dt)
	if retired:
		return
	stars = stars.filter(func(q):return age-float(q.born)<0.29)
	if coat>0.0 and is_instance_valid(source.grabbed_by) and (source.grabbed_by is Fighter or source.grabbed_by is Wizard):
		var grabber: Node = source.grabbed_by.f if source.grabbed_by is Wizard else source.grabbed_by
		reply = coat_grab(grabber,source.torso.global_position)
		coat = 0.0
		note("shed")
	if not reply.is_empty():
		for item: Array in near(reply.at,float(cfg.coat_m)):
			var f: Fighter = item[0]
			if coat_from(f,reply) and targetable(f):
				relay(f,reply.at,false)
				break
		reply.clear()


func busy() -> bool:
	return super() or not reply.is_empty() or not stars.is_empty()


func retire() -> void:
	reply.clear()
	stars.clear()
	super()


func _facet(out: Array,a: Vector3,k: float) -> void:
	var t := 0.0 if still_frame else age
	for i in 4:
		var x := Vector3.RIGHT.rotated(UP,i*PI/2.0+t*1.4)
		var side := a+x*k*0.172
		Ink.line(out,a-UP*k*0.33,side,0.058*k,enamel,1.02)
		Ink.line(out,side,a+UP*k*0.45,k*0.041,PEARL,1.29)
	out.append(VoxelShape.cube(a,k*0.137,PEARL,1.43))


func paint(out: Array) -> void:
	paint_light(out,enamel)
	for p: Vector3 in posts:
		_facet(out,p+UP*0.78,1.31)
		Ink.line(out,p,p+UP*0.63,0.088,enamel,1.12)
	if lamp.is_finite():
		_facet(out,lamp,1.82)
	if not trap.is_empty():
		for i in 3:
			_facet(out,trap.at+UP*0.2+Vector3.RIGHT.rotated(UP,i*TAU/3.0)*0.382,0.76)
	if halo.is_finite():
		for i in 8:
			_facet(out,halo+Vector3.RIGHT.rotated(UP,i*PI/4.0)*spec.radius_m*minf(1.0,age/float(cfg.ring_s)),0.66)
	if coat>0.0 and is_instance_valid(ev.caster):
		_facet(out,ev.caster.tip(),0.93)
	for q: Dictionary in stars:
		_facet(out,q.at,0.71)
