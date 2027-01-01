extends CharacterBody3D
## A paper animal is a real, hittable summon. Motion is swept against
## the world. Damage checks the nearest piece of skin separately.
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const SOLID := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const UP := Vector3.UP
var pair: Node3D
var face := Vector3.FORWARD
var origin := Vector3.ZERO
var dead := false
var prey := 0
var hp := 0.0
var until := 0.0
var ready_at := 0.0
var small := false
var frozen := false
var dry := 0.0
var strikes := 0
var snap := -10.0
var spring := false
var hop := {}
var fall := 0.0
var steps := 0
var path := 0.0


func unfold(c: Node3D,at: Vector3,way: Vector3,life: float,target: int,tiny: bool,health: float) -> bool:
	if c.retired or not at.is_finite() or not Slots.enough(c):
		c.note("full")
		return false
	pair = c
	face = way.slide(UP).normalized()
	if face.is_zero_approx():
		face = c.flat_aim()
	small = tiny
	var shape := BoxShape3D.new()
	shape.size = (Vector3(0.39,0.19,0.39) if c.spec.subject=="water" else Vector3(0.44,0.38,0.44))*(0.8 if tiny else 1.0)
	var center := UP*(0.168+shape.size.y*0.5)
	var space := c.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = SOLID|VoxelPart.LAYER_BODY
	var foot := Vector3.INF
	var side := face.cross(UP)
	var spots := [Vector3.ZERO,-face*0.54,side*0.57,-side*0.57,face*0.52,-face*0.86]
	# (A beast already upon its wizard fills all of those: then beside them both, before a paid cast is given up.)
	for far: float in Tuning.arr("combo.pet_aside_m"):
		spots.append_array([side*far,-side*far,(side-face)*far*0.71,(-side-face)*far*0.71])
	for shift: Vector3 in spots:
		var a: Vector3 = c.ground(at+shift+UP*0.11)
		if not a.is_finite() or absf(a.y-at.y)>0.49 or not c.sees(at+UP*0.32,a+UP*0.32):
			continue
		q.transform = Transform3D(Basis.IDENTITY,a+center)
		if space.intersect_shape(q,1).is_empty():
			foot = a
			break
	if not foot.is_finite():
		c.note("blocked_floor",at)
		return false
	var hull := CollisionShape3D.new()
	hull.shape = shape
	hull.position = center
	add_child(hull)
	hp = health*(0.68 if tiny else 1.0)
	until = float(c.age)+life
	ready_at = float(c.age)+float(c.cfg.read_s)
	prey = target
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = SOLID
	set_meta(&"raised_by",c.source.get_instance_id())
	# Enter physics at the tested foot. Moving a live kinematic hull
	# from the court origin gives it a false first sweep through bodies.
	position = c.court.to_local(foot)
	c.court.add_child(self)
	origin = foot
	if c.duel==null:
		c.home.room.d.projectiles.register_summon(self)
	c.court.solid.contacted.connect(_contact)
	c.pets.append(self)
	c.note("summon",get_instance_id())
	return true


func clear_line(a: Vector3,b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var ray := PhysicsRayQueryParameters3D.create(a,b,SOLID,[get_rid()])
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func floor_at(a: Vector3,drop := 0.49) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(a+UP*0.151,a-UP*drop,SOLID,[get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if not hit.is_empty() and hit.normal.y>0.67 else Vector3.INF


func target(radius: float,ankle: bool,over_low := false) -> Dictionary:
	var from := global_position+UP*(0.238 if ankle else 0.34)
	var choice := {}
	for f: Fighter in pair.others():
		if not pair.can_bite(f,prey):
			continue
		var p: VoxelPart = pair.leg(f) if ankle and not f is Creature else pair.brushes(f,from,radius)
		if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
			continue
		var to := p.to_global(p.to_local(from).clamp(-p.half_ext,p.half_ext))
		var dist := from.distance_to(to)
		if dist>radius:
			continue
		if not clear_line(from,to) and not (over_low and clear_line(from+UP*1.26,to+UP*1.26)):
			continue
		radius = dist
		choice = {"p":p,"f":f,"at":to,"gap":dist}
	return choice


func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or p.ward_hit or p.caster==pair.source or not h.get("first",false) or h.get("collider")!=self:
		return
	if p.school=="psychic":
		retire("scared")
	elif p.school=="ice":
		pair.crystal(self)
	elif p.school=="fire" and pair.spec.subject=="beasts":
		pair.note("doused")
	elif frozen and p.kind=="blunt" and pair.spec.subject=="water":
		retire("shattered")
	else:
		hp -= clampf(p.mass_kg*float(h.get("speed",p.vel.length()))*0.24,0.25,3.6)
		if hp<=0.0:
			retire("slain")


func retire(reason := "evicted") -> void:
	if dead:
		return
	dead = true
	if has_meta(&"raised_by"):
		remove_meta(&"raised_by")
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(pair):
		pair.pets.erase(self)
		if not pair.retired and not pair.is_queued_for_deletion():
			pair.note(reason,get_instance_id())
	queue_free()
