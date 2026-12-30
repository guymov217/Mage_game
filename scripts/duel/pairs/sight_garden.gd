extends "res://scripts/duel/pairs/grove_wood.gd"
## A single ordinary wall reservation owns all of this spell's shoots.
## Read a body's own look. No render state or player input is changed.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")


static func direction(c: Node,f: Fighter) -> Vector3:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		return Vector3.ZERO
	if f is Creature:
		return f.brain.gaze_axis().normalized() if f.brain!=null else Vector3.ZERO
	if is_instance_valid(c.duel) and f.slot>=0 and f.slot<c.duel.inputs.size():
		var ci: CasterInput = c.duel.inputs[f.slot]
		if is_instance_valid(ci) and is_instance_valid(ci.wizard) and ci.wizard.f==f and is_instance_valid(ci.cam):
			return ci.cam.look_dir().normalized()
	for w: Wizard in c.court.wizards:
		if is_instance_valid(w) and w.f==f:
			return Vector3(sin(w.face_yaw),0,cos(w.face_yaw))
	return Vector3.ZERO


## Check allegiance after an accepted contact. Passing through a dodge
## does not itself cure a mark. Reassigned summons keep their new side.
static func still_opposed(origin: Fighter,f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(origin) or not origin.alive or origin==f:
		return false
	if f is Creature:
		var owner := int(f.memory.get("summoner",-1))
		return owner<0 or (owner!=origin.slot and not SpellHits.teammate(owner,origin))
	return not SpellHits.teammate(origin.slot,f)


static func opponent(c: Node,f: Fighter) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(c.source) or not c.source.alive or not c.home.can_hit(f) or c.friend(f) or c.other_gust(f) or DuelDodge.passing(f):
		return false
	if f is Creature:
		var summoner_slot := int(f.memory.get("summoner",-1))
		if summoner_slot>=0 and (summoner_slot==c.source.slot or SpellHits.teammate(summoner_slot,c.source)):
			return false
	return true


func reserve() -> bool:
	if cover==null:
		_wall()
		var host: Node = cast
		if cast.has_meta(&"rolled_receipt") and is_instance_valid(cast.get_parent()):
			host = cast.get_parent()
		host.set_meta(&"briar_cover",cover)
	return not cover.done and not cover.is_queued_for_deletion() and not _room_full() and cast.age<expires


func plant(at: Vector3,h: float) -> Dictionary:
	if not at.is_finite() or h<0.27 or not _available(at,float(cfg.width_m),h) or (cover!=null and cover.done):
		return {}
	var previous := planted
	self.seed(at,1.0)
	if previous==planted:
		return {}
	var s: Dictionary = trees.back()
	if not reserve():
		trees.erase(s)
		return {}
	s.tall = h
	s.wet = 0.0
	s["until"] = cast.age+float(cfg.stand_s)
	return s


func _grow(s: Dictionary) -> void:
	super(s)
	if not is_instance_valid(s.body):
		return
	s.wet = 0.0
	if is_instance_valid(Matter.current):
		Matter.current.prop_state(s.body).wet = 0.0


func step(dt: float) -> void:
	super(dt)
	for s: Dictionary in trees.duplicate():
		if cast.age>=float(s.until):
			_fell(s,"withered")
		elif s.burn>0.0:
			_fell(s,"burnt")


func visible(s: Dictionary,a: Vector3,b: Vector3) -> bool:
	if not a.is_finite() or not b.is_finite():
		return false
	if a.distance_squared_to(b)<0.0001:
		return true
	var skip: Array[RID] = []
	if is_instance_valid(s.get("body")):
		skip.append(s.body.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(a,b,cast.MASK,skip)
	ray.hit_from_inside = true
	return cast.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func sever(a: Vector3,b: Vector3,r: float,why: String) -> void:
	for s: Dictionary in trees.duplicate():
		var foot: Vector3 = s.at+UP*0.059
		var top: Vector3 = s.at+UP*maxf(0.12,s.tall*s.rise)
		var near_ := Geometry3D.get_closest_point_to_segment(a,foot,top)
		var edge := a
		if a!=b:
			var pts := Geometry3D.get_closest_points_between_segments(a,b,foot,top)
			near_ = pts[1]
			edge = pts[0]
		if near_.distance_to(edge)<=r+float(s.width)*0.5 and visible(s,edge,near_):
			_fell(s,why)
