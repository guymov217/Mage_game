extends "res://scripts/duel/pairs/tide_clock.gd"
## Single Time impact, stationary capsules and the paid coat sender.
## Both body and return are charged to the real caster. A captured shot
## cannot start its old owner's effect.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Suture := preload("res://scripts/duel/pairs/life_suture.gd")
var reply := {}
var accent := Color("a5f5a7")
var paint_edge := Color("267249")


func radius() -> float:
	return float(cfg.bubble_m)


func factor() -> float:
	return float(cfg.factor)


func release_look() -> Dictionary:
	return {"chunks":[paint_edge,accent],"sparks":[Art.HONEY,accent],"light":accent,"n":14}


func _send(d: Vector3,k: float) -> void:
	var p := throw_body("time",budget*k,_contact.bind(k),_flight,ev.tip,d,float(cfg.bolt_mps))
	if p==null:
		return
	p.hits = p.bounces+1
	p.g = 0.0
	p.g_after = 0.0
	p.can_sever = false
	p.kind = "blunt"
	p.set_meta(&"hour_shot",k)


func _flight(t: float,v: float) -> Array:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var out := Art.flight(t,v,false,calm)
	out.append(VoxelShape.cube(Vector3.FORWARD*0.093,0.227,accent,1.42))
	for n in 4:
		var x := UP.rotated(Vector3.BACK,n*1.57+(0.0 if calm else t)*4.6)
		Ink.line(out,x*0.17,x*0.32+Vector3.BACK*0.35,0.086,accent if n%2 else paint_edge,0.87)
	return out


func _contact(p: SolidPieces.Piece,hit: Dictionary,k: float) -> void:
	if p.caster==source:
		super(p,hit,k)


func _touch(f: Fighter,p: VoxelPart,at: Vector3,d: Vector3,k: float) -> void:
	if not _allowed(f) or not _live(p) or p.fighter!=f or _touched.has(f.get_instance_id()):
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f,way,at,"time"):
		return
	var j := maxf(Tuning.f("combo.min_body_impact"),budget*k*float(cfg.hit_k))
	var h := blow(f,p,at,way,j,"time")
	if h==null:
		return
	h.set_meta(&"school_trial",true)
	h.set_meta(&"bone_safe",true)
	eats(h,float(cfg.gouge_m)*clampf(sqrt(spec.power*k),0.63,1.0))
	_touched[f.get_instance_id()] = true
	var centre := at if f is Creature else f.torso.global_position
	var q := _pocket(centre,centre)
	_sync(0.0)
	var axis := way.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	# The cage slows its own fan to 61%. Keep the first shove tangible;
	# the electrical ticks still divide the original damage allowance.
	var floor_k := 0.8 if spec.payload=="lightning" and spec.form=="burst" else 0.68
	var v := float(cfg.push_mps)*clampf(sqrt(spec.power*k),floor_k,1.0)/maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off(f,axis,v,Art.pay(false),"time")
	prints.append({"at":h.point,"dir":way,"t":age})
	if not q.is_empty():
		prepare(f,p,h,axis,k,q)
	note("pressure",f.get_instance_id())
	note("hit",p.part_name)
	if spec.form=="imbue":
		note("returned",f.get_instance_id())
	cue("bubble_pop",h.point)


func occupied(f: Fighter,q: Dictionary) -> bool:
	if not home.can_hit(f) or DuelDodge.passing(f) or blocked.has(f.get_instance_id()) or age>=float(q.end):
		return false
	var a := f.torso.global_position
	var b := closest(q,a)
	return a.distance_to(b)<=float(q.r) and sees(b,a)


func stations(at: Vector3) -> void:
	var q := _pocket(at,at)
	if not q.is_empty():
		q.r = float(cfg.nova_m)
		_sync(0.0)


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if not retired and coat>0.0 and _live(p) and h.momentum()>0.0:
		if h.school!="chaos":
			reply = coat_hit(h,p.global_position)
		coat = 0.0
		note("shed")


func advance(_dt: float) -> void:
	if coat>0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		reply = coat_grab(source.grabbed_by,source.torso.global_position)
		coat = 0.0
		note("shed")
	if reply.is_empty():
		return
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,reply):
			continue
		var p := brushes(f,reply.at,float(cfg.coat_m))
		if _live(p) and sees(reply.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-reply.at,0.87)
		break
	reply.clear()


func active() -> bool:
	return not reply.is_empty()
