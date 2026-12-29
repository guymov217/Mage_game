extends RefCounted
## The summons themselves own the slot. Hand the existing body to the
## new controller, keeping the same HP, position, collider and identity.
const Fold := preload("res://scripts/duel/pairs/pond_fold.gd")
const Runner := preload("res://scripts/duel/pairs/field_runner.gd")
const Wing := preload("res://scripts/duel/pairs/wind_bird.gd")
const Rook := preload("res://scripts/duel/pairs/carrion_rook.gd")
const Night := preload("res://scripts/duel/pairs/night_runner.gd")
const Hunter := preload("res://scripts/duel/pairs/sized_hunter.gd")
const Bug := preload("res://scripts/duel/pairs/grinding_mite.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const MAGENTA := Color("e959af")
const INK := Color("442049")
const CREAM := Color("fff1c8")
const HONEY := Color("eda04e")
const NAME := &"ord_mind_pack"


static func clean(c: Node,actor: Node3D,a: Vector3,b: Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var skip: Array[RID] = []
	if actor is CollisionObject3D:
		skip.append(actor.get_rid())
	if actor is Hunter and is_instance_valid(actor.ribbon):
		skip.append(actor.ribbon.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(a,b,c.MASK,skip)
	ray.hit_from_inside = true
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func controller(body: Node3D) -> Node3D:
	if body is Fold or body is Wing or body is Rook or body is Night or body is Bug:
		return body.pair
	if body.has_method("retire") and "seam" in body and "cast" in body:
		return body.cast
	return null


static func candidates(c: Node,f: Fighter,at: Vector3,r: float) -> Array:
	var found := []
	for node: Node in c.court.get_children():
		if not node is Node3D or node.is_queued_for_deletion() or node.get_meta(&"raised_by",-1)!=f.get_instance_id():
			continue
		var owner := controller(node)
		if not is_instance_valid(owner) or owner.retired or owner.source!=f or "beasts" not in [owner.spec.subject,owner.spec.payload]:
			continue
		if node is CollisionObject3D and node.collision_layer==0:
			continue
		var spot: Vector3 = node.global_position
		var gap := at.distance_to(spot)
		if gap>r or not clean(c,node,at,spot+UP*0.15):
			continue
		found.append({"body":node,"old":owner,"gap":gap})
	found.sort_custom(func(x,y):return x.gap<y.gap)
	return found


static func _detach(c: Node,body: Node3D,owner: Node3D) -> bool:
	# Relinquish mounts, cargo, held limbs and armour exactly once.
	if body.has_meta(NAME):
		owner.relinquish(body)
	elif body is Bug:
		if owner.queen==body:
			owner.queen = null
		else:
			for q: Dictionary in owner.changes.values():
				if q.get("bug")==body:
					q.bug = null
					owner.shrink_back(q)
					break
	elif body is Wing or body is Rook:
		if body is Wing:
			owner.unload(body)
			if body.hold.has("items"):
				body.hold.items.clear()
		elif is_instance_valid(body.nest) and body.nest.get_meta(Rook.NEST,0)==body:
			body.nest.remove_meta(Rook.NEST)
			body.nest = null
		owner.birds.erase(body)
	elif body is Fold or body is Night:
		if "riders" in owner and owner.has_method("_release"):
			for q: Dictionary in owner.riders.duplicate():
				if q.get("pet")==body:
					owner._release(q,"unseated")
		if body is Hunter:
			if is_instance_valid(body.held_by) and not body.held_by.done:
				body.held_by.release("loose")
			if is_instance_valid(body.ribbon):
				body.ribbon.collision_layer = 0
		if body is Night and is_instance_valid(body.tether) and not body.tether.done:
			body.tether.release("loose")
		if owner.has_method("release_drink"):
			owner.release_drink(body)
		if "receipts" in owner:
			for hit: Dictionary in owner.receipts.duplicate():
				if hit.get("pet")==body:
					owner.receipts.erase(hit)
		if owner.has_method("yield_cover"):
			owner.yield_cover(body)
		owner.pets.erase(body)
	else:
		owner.unpin(body)
	if not is_instance_valid(body) or body.is_queued_for_deletion():
		return false
	if body is Wing or body is Rook:
		c.birds.append(body)
	else:
		c.pets.append(body)
	if "pair" in body:
		body.pair = c
	else:
		body.cast = c
	owner.note("lost_beast",body.get_instance_id())
	return true


static func bind(c: Node,f: Fighter,body: Node3D,old: Node3D=null) -> bool:
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not is_instance_valid(f) or not f.alive or not c.can_bite(f):
		return false
	if old!=null and (not is_instance_valid(old) or old.retired or old.source!=f or controller(body)!=old or body.get_meta(&"raised_by",-1)!=f.get_instance_id()):
		return false
	if old!=null and (not Fold.Slots.enough(c) or not _detach(c,body,old)):
		return false
	body.set_meta(&"raised_by",c.source.get_instance_id())
	body.set_meta(NAME,c.get_instance_id())
	var air := body is Wing or body is Rook or body is Bug or not body is CharacterBody3D
	var axis := body.global_position.direction_to(f.torso.global_position).slide(UP).normalized()
	var delay := float(c.cfg.turn_s) if old!=null else float(c.cfg.wait_s)
	var end := float(c.age)+float(c.cfg.pet_s)
	if c.spec.form=="beam":
		end = float(c.age)+float(c.spec.duration_s)
	c.pack.append({"actor":body,"foe":f,"air":air,"dir":axis if not axis.is_zero_approx() else c.flat_aim(),"ready":float(c.age)+delay,"end":end,"born":c.age,"path":0.0,"old":old,"spent":false})
	c.note("turned" if old!=null else "tame",body.get_instance_id())
	c.splash(body.global_position+UP*0.34,UP,11,2.67,0.058,[MAGENTA,CREAM,HONEY],0.72)
	c.cue("snow_glint",body.global_position)
	return true


static func claim(c: Node,f: Fighter,at: Vector3,r: float,all: bool,spawn: bool) -> void:
	var choices := candidates(c,f,at,r)
	for q: Dictionary in choices:
		if not Fold.Slots.enough(c):
			c.note("full")
			return
		if bind(c,f,q.body,q.old) and not all:
			return
	if not choices.is_empty() or not spawn:
		return
	var foot: Vector3 = c.ground(f.torso.global_position)
	if not foot.is_finite():
		return
	var pet := Runner.new()
	if pet.unfold(c,foot,c.flat_aim(),float(c.cfg.pet_s),f.get_instance_id(),true,float(c.cfg.hp)*Tuning.f("combo.payload_share")):
		bind(c,f,pet)
	else:
		pet.free()


static func live(c: Node,q: Dictionary) -> bool:
	return is_instance_valid(q.actor) and not q.actor.is_queued_for_deletion() and q.actor.get_meta(NAME,-1)==c.get_instance_id() and controller(q.actor)==c


static func end(c: Node,q: Dictionary,reason: String) -> void:
	if live(c,q):
		var actor: Node3D = q.actor
		c.relinquish(actor)
		actor.retire()
		c.note(reason,actor.get_instance_id())
	else:
		c.pack.erase(q)


static func step(c: Node3D,q: Dictionary,dt: float) -> void:
	if not live(c,q):
		c.pack.erase(q)
		return
	if not is_instance_valid(q.foe) or not q.foe.alive or c.age>=q.end or (c.spec.form=="beam" and c.held<0.0):
		end(c,q,"released")
		return
	if c.age<q.ready or q.spent:
		return
	var actor: Node3D = q.actor
	var f: Fighter = q.foe
	if not c.can_bite(f):
		return
	var base := actor.global_position
	var a := base if q.air else base+UP*0.327
	var p: VoxelPart = c.brushes(f,a,float(c.cfg.seek_m))
	if not is_instance_valid(p) or p.severed or p.missing or p.fighter!=f:
		return
	var b := p.to_global(p.to_local(a).clamp(-p.half_ext,p.half_ext))
	if not clean(c,actor,a,b):
		return
	var delta := b-a
	if not q.air:
		delta = delta.slide(UP)
	if not delta.slide(UP).is_zero_approx():
		q.dir = delta.slide(UP).normalized()
	if a.distance_to(b)<=float(c.cfg.bite_m):
		c.bite(q,p,b)
		return
	var motion := delta.limit_length(float(c.cfg.run_mps)*dt)
	if not q.air:
		var ray := PhysicsRayQueryParameters3D.create(base+motion+UP*0.147,base+motion-UP*0.48,c.MASK,[actor.get_rid()])
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or hit.normal.y<0.67 or absf(base.y-hit.position.y)>0.158:
			return
		motion = hit.position-base
	if actor is CharacterBody3D:
		actor.move_and_collide(motion)
	elif clean(c,actor,base,base+motion):
		actor.global_position += motion
	q.path += base.distance_to(actor.global_position)


static func draw(out: Array,a: Vector3,d: Vector3,t: float,step_: float,air: bool,panic: bool,ears: float) -> void:
	var side := d.cross(UP)
	var stride := sin(step_*7.8)
	var head := a+d*0.183+UP*0.061
	var hide := HONEY if panic else INK
	for i in 5:
		var part := a+d*(0.12-i*0.086)
		out.append(VoxelShape.cube(part,0.268 if i in [1,2,3] else 0.184,hide,0.0))
		out.append(VoxelShape.cube(part+UP*0.091,0.119,CREAM,0.0))
	out.append(VoxelShape.cube(head,0.246,hide,0.0))
	out.append(VoxelShape.cube(head+d*0.143-UP*0.039,0.139,CREAM,0.0))
	for k: float in [-1.0,1.0]:
		var eye := head+(d*0.112+side*k*0.087)+UP*0.046
		out.append(VoxelShape.cube(eye,0.077,MAGENTA,1.18))
		var ear := head+side*k*0.09+UP*0.083
		var tip := ear+UP*0.251*ears-d*(0.31-0.239*ears)+side*k*0.09
		Etch.line(out,ear,tip,0.099,hide)
		Etch.line(out,ear+d*0.041,tip+d*0.041,0.043,MAGENTA)
		if air:
			var span := side*k*0.413+UP*sin(t*14.0)*0.216
			Etch.quill(out,a,span,d,0.79)
		else:
			for j: int in [-1,1]:
				var hip := a+side*0.118*k+d*0.153*j
				var foot := hip-UP*0.225+d*stride*0.119*k*j
				Etch.line(out,hip,foot,0.092,hide)
				out.append(VoxelShape.cube(foot,0.086,CREAM,0.0))
	for j in 5:
		var tail := a-d*0.226+UP*0.065
		tail += (-d*0.084+UP*0.043)*j+side*0.088*sin(t*5.1+j*0.57)
		out.append(VoxelShape.cube(tail,0.112,CREAM if j==4 else hide,0.0))
