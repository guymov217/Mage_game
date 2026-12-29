extends "res://scripts/duel/pairs/loom_wisp.gd"
## One ankle claim per body, a soft hold only. No duplicated impact on
## the original victim when a hunter or root reaches the same ankle.
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const Fingers := preload("res://scripts/duel/pairs/bone_hands.gd")
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
var bound := []
var attempted := {}
var leases := []


class Token extends Node:
	var owner_cast: Node
	func retire() -> void:
		if has_meta(&"raised_by"):
			remove_meta(&"raised_by")
		queue_free()
		if is_instance_valid(owner_cast) and not owner_cast.is_queued_for_deletion():
			owner_cast.evicted(self)


func busy() -> bool:
	return super() or not bound.is_empty()


func room_left() -> bool:
	if not is_instance_valid(source):
		return false
	if duel == null:
		return home.room.d.projectiles.summon_space()
	var cap := Tuning.i("duel.max_summons")
	for child: Node in court.get_children():
		if child.get_meta(&"raised_by", -1) == source.get_instance_id() and not child.is_queued_for_deletion():
			cap -= 1
	return cap > 0


func take_slot() -> Token:
	if not room_left():
		note("full")
		return null
	var slot := Token.new()
	slot.owner_cast = self
	slot.set_meta(&"raised_by", source.get_instance_id())
	court.add_child(slot)
	leases.append(slot)
	if duel == null:
		home.room.d.projectiles.register_summon(slot)
	return slot


func release_slot(slot: Node) -> void:
	leases.erase(slot)
	if is_instance_valid(slot) and not slot.is_queued_for_deletion():
		slot.owner_cast = null
		slot.retire()


func evicted(slot: Node) -> void:
	leases.erase(slot)
	for q: Dictionary in bound.duplicate():
		if q.slot == slot:
			_free(q,"evicted")


func eligible(f: Fighter, self_ok := false) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or DuelDodge.passing(f):
		return false
	if f == source:
		return self_ok
	return super(f) and (f is Creature or not f.in_air())


func sole(f: Fighter) -> Vector3:
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return Vector3.INF
	var p := Growth.lowest(f)
	if not is_instance_valid(p):
		return Vector3.INF
	var foot := ground(p.global_position)
	if not foot.is_finite() or p.global_position.y - foot.y > 0.48 + p.half_ext.y:
		return Vector3.INF
	return foot


func tether(f: Fighter, at: Vector3, duration: float, colors: Array, slot: Node = null, self_ok := false) -> bool:
	if retired or not eligible(f,self_ok) or attempted.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
		return false
	var p := leg(f)
	if not is_instance_valid(p) or p.severed or p.missing or not sees(at + UP*0.1,p.global_position):
		return false
	var axis := at.direction_to(p.global_position)
	if axis.is_zero_approx():
		axis = flat_aim()
	if f != source and not struck.has(f.get_instance_id()) and warded(f,axis,p.global_position,spec.subject):
		return false
	var k := float(home.room.dazes(f))
	if k <= 0.0:
		return false
	attempted[f.get_instance_id()] = true
	var span := duration * k * clampf(spec.power,0.53,1.0)
	var slow := 1.0 - Tuning.f("combo.payload_share") * 0.6
	var g := hold(f,at,span,{"slow":slow,"colors":colors,"turns":1.58,"width_m":0.048,"limbs":[p]})
	if g == null:
		return false
	if not struck.has(f.get_instance_id()) and f != source:
		var h := blow(f,p,p.global_position,axis,budget*0.31,spec.subject)
		if h == null:
			g.release("miss")
			return false
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		eats(h, float(cfg.pit_m)*0.71)
		pay_off(f,axis,float(cfg.shove_mps)*0.72,Night.powder(spec.payload),spec.subject)
	bound.append({"slot":slot,"f":f,"p":p,"hold":g,"at":at,"born":age})
	note("ankle",f.get_instance_id())
	return true


func _free(q: Dictionary, reason: String) -> void:
	if is_instance_valid(q.hold) and not q.hold.done:
		q.hold.release(reason)
	if is_instance_valid(q.slot):
		release_slot(q.slot)
	bound.erase(q)
	note("release",reason)


func keep(q: Dictionary) -> bool:
	return Plot.unlit(self,q.at)


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in bound.duplicate():
		if not is_instance_valid(q.hold) or q.hold.done or not is_instance_valid(q.p) or q.p.missing or q.p.severed or not is_instance_valid(q.f) or not q.f.alive:
			_free(q,"loose")
			continue
		q.at = sole(q.f)
		if not (q.at as Vector3).is_finite() or not keep(q):
			_free(q,"lost")


func dispel(a: Vector3, b: Vector3, width: float) -> void:
	for q: Dictionary in bound.duplicate():
		var pt := Geometry3D.get_closest_point_to_segment(q.at,a,b)
		if pt.distance_to(q.at) <= width + 0.28 and sees(pt,q.at+UP*0.08):
			_free(q,"washed")


func retire() -> void:
	for q: Dictionary in bound.duplicate():
		_free(q,"retired")
	for s: Token in leases.duplicate():
		if is_instance_valid(s):
			release_slot(s)
	super()


func _exit_tree() -> void:
	for q: Dictionary in bound:
		if is_instance_valid(q.hold) and not q.hold.done:
			q.hold.release("retired")
	for s: Token in leases.duplicate():
		if is_instance_valid(s):
			release_slot(s)
	super()
