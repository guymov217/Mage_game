extends CharacterBody3D
## A low, destructible actor. It owns the actual summon slot and hull.
## The collision sweep ignores only this actor's own body, never a wall.
const Slots := preload("res://scripts/duel/pairs/bone_crawler.gd")
const Plot := preload("res://scripts/duel/pairs/dark_plot.gd")
const Up := Vector3.UP
const SOLID := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE
var pair: Node3D
var hull: CollisionShape3D
var folded := false
var small := false
var born := 0.0
var until := 0.0
var hp := 0.0
var face := Vector3.FORWARD
var stride := 0.0
var dark := false
var glare := 0.0
var scan := 0.0
var prey := 0
var bites := 0
var snap := 0.0
var ready_at := 0.0
var waiting := false
var dead := false
var mouth: VoxelPart
var bite_at := Vector3.ZERO
var caught_axis := Vector3.ZERO
var tether: Node3D
var last_bite := Vector3.INF
var dart := 0.0
var dart_dir := Vector3.ZERO
var origin := Vector3.ZERO


static func make(c: Node3D,at: Vector3,d: Vector3,fold: bool,target: int,heel: bool,tiny: bool,life: float) -> CharacterBody3D:
	if not at.is_finite() or c.retired or not Slots.enough(c):
		c.note("full")
		return null
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.38,0.39,0.45)*(0.79 if tiny else 1.0)
	var space := c.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = SOLID|VoxelPart.LAYER_BODY
	var foot := Vector3.INF
	for shift: Vector3 in [Vector3.ZERO,-d*0.47,d*0.44,d.cross(Up)*0.46,-d.cross(Up)*0.46,-d*0.84]:
		var a: Vector3 = c.ground(at+shift+Up*0.14)
		if not a.is_finite() or absf(at.y-a.y)>0.44 or not c.sees(at+Up*0.31,a+Up*0.32):
			continue
		q.transform = Transform3D(Basis.IDENTITY,a+Up*(shape.size.y*0.5+0.048))
		if space.intersect_shape(q,1).is_empty():
			foot = a
			break
	if not foot.is_finite():
		c.note("blocked_floor",at)
		return null
	var body: CharacterBody3D = load("res://scripts/duel/pairs/night_runner.gd").new()
	body.pair = c
	body.hull = CollisionShape3D.new()
	body.hull.shape = shape
	body.hull.position = Up*(shape.size.y*0.5+0.043)
	body.add_child(body.hull)
	body.face = d if not d.is_zero_approx() else c.flat_aim()
	body.hp = float(c.cfg.hp)*(0.68 if tiny else 1.0)
	body.born = c.age
	body.until = float(c.age)+life
	body.ready_at = float(c.age)+0.119
	body.waiting = heel
	body.folded = fold
	body.small = tiny
	body.prey = target
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = SOLID|VoxelPart.LAYER_BODY
	body.set_meta(&"raised_by",c.source.get_instance_id())
	c.court.add_child(body)
	body.global_position = foot
	body.origin = foot
	body.dark = Plot.unlit(c,foot+Up*0.42) or c.concealed(foot+Up*0.42)
	if heel:
		for p: VoxelPart in c.source.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				body.add_collision_exception_with(p)
	if c.duel==null:
		c.home.room.d.projectiles.register_summon(body)
	c.court.solid.contacted.connect(body._contact)
	c.pets.append(body)
	c.note("summon",body.get_instance_id())
	return body


func clear_line(a: Vector3,b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var q := PhysicsRayQueryParameters3D.create(a,b,SOLID,[get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _floor(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(at+Up*0.168,at-Up*0.45,SOLID,[get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return h.position if not h.is_empty() and h.normal.y>0.59 else Vector3.INF


func _contact(p: SolidPieces.Piece,h: Dictionary) -> void:
	if dead or not h.get("first",false) or h.get("collider")!=self or p.caster==pair.source:
		return
	if p.school=="psychic":
		retire("scared")
	elif p.school=="light":
		reveal()
	else:
		hp -= clampf(p.mass_kg*float(h.get("speed",p.vel.length()))*0.24,0.25,3.6)
		if hp<=0.0:
			retire("slain")


func reveal() -> void:
	dark = false
	glare = float(pair.age)+0.95
	pair.note("revealed",get_instance_id())


func _target() -> Dictionary:
	var best := float(pair.cfg.seek_m)
	var choice := {}
	var at := global_position+Up*0.33
	for f: Fighter in pair.others():
		if not pair.quarry(self,f) or (prey!=0 and f.get_instance_id()!=prey):
			continue
		var p: VoxelPart = pair.brushes(f,at,best)
		if p==null:
			continue
		var a := p.to_global(p.to_local(at).clamp(-p.half_ext,p.half_ext))
		var gap := at.distance_to(a)
		if gap>=best or not clear_line(at,a):
			continue
		best = gap
		choice = {"at":a,"p":p,"f":f,"gap":gap}
	return choice


func _walk(goal: Vector3,dt: float,speed: float) -> void:
	var delta := (goal-global_position).slide(Up)
	if delta.length()<0.08:
		return
	face = delta.normalized()
	var step := delta.limit_length(dt*speed)
	var floor_pt := _floor(global_position+step)
	if not floor_pt.is_finite():
		return
	var prev := global_position
	move_and_collide(floor_pt-global_position)
	stride += prev.distance_to(global_position)*6.2


func _sample_light() -> void:
	scan = float(pair.age)+0.073
	var sample := global_position+Up*0.42
	dark = pair.age>=glare and (Plot.unlit(pair,sample) or pair.concealed(sample))


func advance(dt: float) -> void:
	if dead:
		return
	if not is_instance_valid(pair) or pair.retired or not is_instance_valid(pair.source) or not pair.source.alive or not pair.home.live() or pair.age>=until:
		retire("time")
		return
	# Heel, anchored and idle bodies have the same visible eyes as
	# a hunting one. A bite still checks the exact current exposure.
	if pair.age>=scan:
		_sample_light()
	if is_instance_valid(tether):
		if tether.done or not is_instance_valid(mouth) or mouth.missing or mouth.severed or not is_instance_valid(mouth.fighter) or not mouth.fighter.alive:
			retire("free")
			return
		var axis := (mouth.global_basis*caught_axis).slide(Up).normalized()
		if not axis.is_zero_approx():
			face = axis
		var point := mouth.to_global(bite_at)
		if point.distance_to(global_position)>1.57 or not clear_line(global_position+Up*0.23,point):
			retire("torn")
			return
		global_position = point-(face*0.47+Up*0.296)*(0.8 if small else 1.0)
		return
	if bites>0 and not folded:
		retire("free")
		return
	if waiting:
		var goal: Vector3 = pair.feet_point()-pair.flat_aim()*0.63+pair.flat_aim().cross(Up)*0.43
		var leg := _floor(goal)
		if leg.is_finite() and global_position.distance_to(leg)>3.42:
			# The coat travels with a teleport. Adopt only a supported,
			# unoccupied heel position and never warp in pursuit.
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = hull.shape
			q.collision_mask = SOLID|VoxelPart.LAYER_BODY
			q.transform = Transform3D(Basis.IDENTITY,leg+hull.position)
			if get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
				global_position = leg
		_walk(goal,dt,float(pair.cfg.step_mps))
		return
	if pair.age<ready_at:
		return
	if dart>0.0:
		dart = maxf(0.0,dart-dt)
		_walk(global_position+dart_dir*0.28,dt,4.22)
		return
	var q := _target()
	if q.is_empty():
		return
	var to: Vector3 = (q.at-global_position).slide(Up)
	if not to.is_zero_approx():
		face = to.normalized()
	var bite := float(q.gap)<=float(pair.cfg.bite_m)
	if bite:
		_sample_light()
		if folded and (not dark or (bites>0 and last_bite.distance_to(global_position)<0.51)):
			pair.note("waiting_light",get_instance_id())
			return
		pair.bite(self,q.f,q.p,q.at)
		return
	var speed := float(pair.cfg.step_mps)*(0.85 if small else 1.0)
	if folded and not dark:
		speed *= 1.19
	_walk(q.at,dt,speed)


func anchor(p: VoxelPart,at: Vector3,g: Node3D) -> void:
	mouth = p
	bite_at = p.to_local(at)
	caught_axis = p.global_basis.inverse()*face
	tether = g
	collision_layer = 0
	collision_mask = 0


func retire(reason := "evicted") -> void:
	if dead:
		return
	dead = true
	if is_instance_valid(tether) and not tether.done:
		tether.release(reason)
	if has_meta(&"raised_by"):
		remove_meta(&"raised_by")
	collision_layer = 0
	collision_mask = 0
	if is_instance_valid(pair):
		pair.pets.erase(self)
		if not pair.retired and not pair.is_queued_for_deletion():
			pair.note(reason,get_instance_id())
	queue_free()
