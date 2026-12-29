extends "res://scripts/duel/pairs/tide_clock.gd"
## These clocks own a single control claim per entrant. The reverse
## payloads spend that claim, never extending the original slow.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const HONEY := Color("ffc467")
const PEARL := Color("fff7bc")
var receipt := {}
var sender := 0


func radius() -> float:
	return float(cfg.bubble_m)


func factor() -> float:
	return float(cfg.factor)


func clock_target(f: Fighter) -> bool:
	if not is_instance_valid(f) or not _allowed(f) or not f.alive or f.state!="stand" or is_instance_valid(f.grabbed_by) or f.holding!=null:
		return false
	if f is Creature and (f.boss or f.reactor().guarded() or home.room.yields(f)<=0.0):
		return false
	return spec.form!="imbue" or sender==f.get_instance_id()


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
	if spec.form=="imbue":
		sender = f.get_instance_id()
		note("returned",sender)
	var centre := at if f is Creature else f.torso.global_position
	var q := _pocket(centre,centre)
	_sync(0.0)
	var axis := way.slide(UP).normalized()
	var speed := float(cfg.push_mps)*clampf(sqrt(spec.power*k),0.68,1.0)/maxf(0.1,Tuning.f("knockback.gain_hit"))
	pay_off(f,flat_aim() if axis.is_zero_approx() else axis,speed,Art.pay(false),"time")
	prints.append({"at":h.point,"dir":way,"t":age})
	note("pressure",f.get_instance_id())
	note("hit",p.part_name)
	if not q.is_empty() and clock_target(f) and clockwork.speed(f)<1.0:
		attached(q,f)
	cue("bubble_pop",h.point)


func attached(_q: Dictionary,_f: Fighter) -> void:
	pass


func _shed(h: HitEvent,p: VoxelPart) -> void:
	if not retired and coat>0.0 and _live(p) and h.momentum()>0.0:
		if h.school!="chaos":
			receipt = coat_hit(h,p.global_position)
		coat = 0.0
		note("shed")


func advance(_dt: float) -> void:
	if receipt.is_empty():
		return
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f,receipt):
			continue
		var p := brushes(f,receipt.at,float(cfg.coat_m))
		if _live(p) and sees(receipt.at,p.global_position):
			_touch(f,p,p.global_position,p.global_position-receipt.at,0.87)
			break
	receipt.clear()


func active() -> bool:
	return not receipt.is_empty()


func clear_objects() -> void:
	receipt.clear()
