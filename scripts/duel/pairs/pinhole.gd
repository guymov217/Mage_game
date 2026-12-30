extends "res://scripts/duel/pairs/relay_light.gd"
## The next physics step traces through the real opening from the
## original side. Never skip a whole object or pay a hit behind a plug.
const Bore := preload("res://scripts/duel/pairs/thin_bore.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const WHITE := Color("fffbe0")
const GOLD := Color("ffbc56")
var slots := []
var drills := []
var reply := {}
var charges := 0
var budget_m := 0.0
var retry := false
var swallowed := false


func start() -> void:
	charges = int(cfg.cuts) if spec.form in ["beam","nova","burst","wall"] else 1
	super()


func release_look() -> Dictionary:
	return {"chunks":[WHITE,GOLD],"light":WHITE,"sparks":[WHITE,GOLD],"n":12}


func others() -> Array:
	return super().filter(func(f):return _allowed(f))


func _allowed(f: Fighter) -> bool:
	if not is_instance_valid(f) or f==source or not f.alive or not home.can_hit(f) or DuelDodge.passing(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		return summoner_slot<0 or (summoner_slot!=source.slot and not SpellHits.teammate(summoner_slot,source))
	return not friend(f)


func burst() -> void:
	var side := flat_aim().cross(UP)
	for i: int in [-1,0,1]:
		var start_ := ev.tip+side*float(i)*0.26
		if sees(ev.tip,start_):
			shine(start_,ev.aim_dir,0.49)


func nova() -> void:
	super()
	for i in 8:
		shine(halo,flat_aim().rotated(UP,i*TAU/8.0),0.73,spec.radius_m)


func shine(origin: Vector3,dir: Vector3,k := 1.0,reach := -1.0,panes := 0) -> Dictionary:
	if swallowed:
		return {}
	var prior := budget_m
	budget_m = float(cfg.beam_m) if reach<0.0 else reach
	var hit := super(origin,dir,k,reach,panes)
	budget_m = prior
	return hit


func relay(f: Fighter,from: Vector3,low: bool,k := 1.0) -> void:
	if not _allowed(f) or struck.has(f.get_instance_id()) or swallowed:
		return
	var p := target_part(f,from,low and not f is Creature)
	if not is_instance_valid(p) or p.severed or p.missing:
		return
	var d := from.direction_to(p.global_position)
	if sees(from,p.global_position):
		super(f,from,low and not f is Creature,k)
	elif not d.is_zero_approx():
		shine(from,d,k,from.distance_to(p.global_position)+0.23)


func focus(hit: Dictionary,at: Vector3,d: Vector3,k: float) -> void:
	if retired or swallowed or hit.is_empty():
		return
	var f: Fighter = hit.get("fighter")
	if is_instance_valid(f):
		var p: VoxelPart = hit.get("part")
		if not _allowed(f) or not is_instance_valid(p) or p.fighter!=f or struck.has(f.get_instance_id()):
			return
		var h := skin_hit(f,p,d,float(cfg.hit_k)*k,GOLD)
		if h==null:
			return
		h.heat = 0.2
		note("pressure",f.get_instance_id())
		if retry:
			note("through",f.get_instance_id())
		if spec.form=="imbue":
			note("returned",f.get_instance_id())
		return
	if retry or charges<=0 or streaks.is_empty():
		return
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if b==null or b.get_world_3d()!=get_world_3d():
		return
	var from: Vector3 = streaks.back().a
	if not Bore.cut(b,at,d,float(cfg.radius_m)):
		note("stopped",at)
		return
	charges -= 1
	slots.append({"at":at,"d":d,"born":age})
	var step := minf(0.16,at.distance_to(from))
	var left := budget_m-at.distance_to(from)+step
	if left>step:
		drills.append({"a":at-d*step,"d":d,"k":k,"reach":left,"frame":Engine.get_physics_frames()})
	note("bored",b)
	cue("prism_ray",at)
	splash(at,-d,12,2.4,0.046,[WHITE,GOLD,Color("a07743")])


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if retired or coat<=0.0 or not is_instance_valid(p):
		return
	reply = coat_hit(h,p.global_position)
	coat = 0.0
	note("shed")


func work(dt: float) -> void:
	super(dt)
	if retired or swallowed:
		return
	slots = slots.filter(func(q):return age-float(q.born)<0.49)
	for q: Dictionary in drills.duplicate():
		if Engine.get_physics_frames()<=int(q.frame):
			continue
		drills.erase(q)
		retry = true
		shine(q.a,q.d,q.k,q.reach)
		retry = false
	if lamp.is_finite() and age>=float(cfg.hunt_s) and age>=_optic_next:
		var best := float(cfg.hunt_m)
		var other: Fighter
		for f: Fighter in others():
			var dist := skin_at(f,lamp).distance_to(lamp)
			if dist<best:
				best = dist
				other = f
		if is_instance_valid(other):
			_optic_next = age+float(cfg.beat_s)
			relay(other,lamp,false)
	if not reply.is_empty():
		for f: Fighter in others():
			if coat_from(f,reply) and is_instance_valid(brushes(f,reply.at,float(cfg.coat_m))):
				relay(f,reply.at,false)
				break
		reply.clear()


func felt(school: String,at: Vector3,r: float,_energy: float,_from: Vector3) -> void:
	if school!="space" or retired:
		return
	var points := posts.duplicate()
	if lamp.is_finite():
		points.append(lamp)
	if coat>0.0:
		points.append(source.torso.global_position)
	if not trap.is_empty():
		points.append(trap.at)
	for q: Dictionary in slots:
		points.append(q.at)
	for q: Dictionary in streaks:
		points.append(Geometry3D.get_closest_point_to_segment(at,q.a,q.b) if not q.a.is_equal_approx(q.b) else q.a)
	for p: Vector3 in points:
		if p.distance_to(at)<r+0.23 and sees(at,p):
			swallowed = true
			note("swallowed",p)
			retire()
			break


func busy() -> bool:
	return super() or not drills.is_empty() or not slots.is_empty() or not reply.is_empty()


func retire() -> void:
	super()
	held = -1.0
	coat = 0.0
	lamp = Vector3.INF
	halo = Vector3.INF
	posts.clear()
	trap.clear()
	reply.clear()
	drills.clear()
	slots.clear()


func _iris(out: Array,a: Vector3,d: Vector3,k: float) -> void:
	var n := d.cross(UP if absf(d.y)<0.85 else Vector3.RIGHT).normalized()
	for i in 6:
		var blade := n.rotated(d,TAU*i/6.0)
		var b := a+blade*0.12*k
		Ink.line(out,b,b+blade*0.134*k-d*0.11*k,0.042*k,WHITE,1.13)
		Ink.line(out,b,b+blade.cross(d)*0.099*k,0.051*k,GOLD,1.22)


func paint(out: Array) -> void:
	paint_light(out,GOLD)
	for p: Vector3 in posts:
		_iris(out,p+UP*0.93,flat_aim(),1.38)
		Ink.line(out,p,p+UP*1.92,0.05,GOLD,0.89)
	if not trap.is_empty():
		_iris(out,trap.at+UP*0.14,UP,2.19)
	if halo.is_finite():
		_iris(out,halo,UP,2.03)
	if lamp.is_finite():
		_iris(out,lamp,flat_aim(),1.61)
	if coat>0.0 and is_instance_valid(ev.caster):
		_iris(out,ev.caster.tip(),flat_aim(),1.13)
	for q: Dictionary in slots:
		_iris(out,q.at,q.d,1.0)
