extends RefCounted
## Reserve the actual loose object, leaving its mesh attached to the
## actor. Never borrow chain joints, fixed hands or another cast's loan.
const KEY := &"ord_scavenged"
const Scrap := preload("res://scripts/duel/pairs/cold_shards.gd")
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Recall := preload("res://scripts/duel/pairs/iron_skid.gd")
const UP := Vector3.UP


static func _free(c: Node3D,b: Node3D) -> bool:
	if not is_instance_valid(b) or not b.is_inside_tree() or b.is_queued_for_deletion() or b.get_world_3d()!=c.get_world_3d():
		return false
	if c.used_metal.has(b.get_instance_id()):
		return false
	for k: StringName in [KEY,&"cold_sliver",&"scrapwind_owner",&"hour_debris",&"ord_loose_measure",&"ord_woken_prop",&"ord_clear_pane",&"awake_wall",&"mixed_throw",&"volley",&"water_globe",&"catcher_hold",&"cover",&"slip_recall"]:
		if b.has_meta(k):
			return false
	return true


static func allowed(c: Node3D,b: RigidBody3D) -> bool:
	if not _free(c,b) or b.freeze or not b.visible or b.collision_layer==0:
		return false
	if b is Breakable.Piece:
		return Scrap.loose(c,b) and b.mass<=4.5
	if not b is Weapon or is_instance_valid(b.holder) or b.stuck!=null or b.welded or b.chain_links.size()>0 or is_instance_valid(b.chain_parent):
		return false
	var fighters: Array = c.others()
	fighters.append(c.source)
	for f: Fighter in fighters:
		if f is Creature:
			continue
		var h: Caster = c.home.room.hand(f.slot)
		if is_instance_valid(h) and is_instance_valid(h.wizard) and h.wizard._wand==b:
			return Iron.iron(c,f)
	return b.material_count(Iron.METAL)>0


static func clear(c: Node3D,s: Dictionary,b: RigidBody3D,from: Vector3,to: Vector3) -> bool:
	if from.distance_squared_to(to)<0.00001:
		return true
	var skip: Array[RID] = [b.get_rid()]
	if is_instance_valid(s.guard):
		skip.append(s.guard.get_rid())
	var ray := PhysicsRayQueryParameters3D.create(from,to,c.MASK,skip)
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func attach(c: Node3D,s: Dictionary,b: RigidBody3D,f: Fighter=null,side: String="") -> void:
	var e := {"b":b,"f":f,"side":side,"n":s.items.size(),"ready":false,"at":b.global_position,
		"saved":{"layer":b.collision_layer,"mask":b.collision_mask,"proc":b.is_physics_processing()},
		"origin":b.global_position,"born":c.age}
	b.set_meta(KEY,c.get_instance_id())
	c.used_metal[b.get_instance_id()] = true
	if b is Weapon:
		e.w = b
		if is_instance_valid(Combat.current):
			Combat.current.loose_weapons.erase(b)
	else:
		b.remove_from_group(&"ammo")
		b.set_physics_process(false)
	b.freeze = true
	b.linear_velocity = Vector3.ZERO
	b.angular_velocity = Vector3.ZERO
	b.collision_layer = 0
	b.collision_mask = 0
	s.items.append(e)
	c.note("claimed",b.get_instance_id())


static func collect(c: Node3D,s: Dictionary) -> void:
	var max_n := Tuning.i("combo.scavenger.max_plates")
	if c.used_metal.size()>=max_n:
		return
	var pool := c.get_tree().get_nodes_in_group(&"ammo") as Array
	if is_instance_valid(Combat.current):
		for w: Variant in Combat.current.loose_weapons:
			if is_instance_valid(w) and w is Weapon:
				pool.append(w)
	var candidates := []
	for node: Variant in pool:
		if not is_instance_valid(node) or not node is RigidBody3D or not allowed(c,node):
			continue
		var d: float = s.at.distance_to(node.global_position)
		if d<=Tuning.f("combo.scavenger.reach_m") and clear(c,s,node,node.global_position,s.at):
			candidates.append({"b":node,"d":d})
	candidates.sort_custom(func(a,b):return a.d<b.d)
	for entry: Dictionary in candidates:
		if c.used_metal.size()>=max_n:
			break
		if allowed(c,entry.b):
			attach(c,s,entry.b)


static func strip(c: Node3D,s: Dictionary,f: Fighter) -> bool:
	if f is Creature or not Iron.iron(c,f) or c.used_metal.size()>=Tuning.i("combo.scavenger.max_plates"):
		return false
	var hand: Caster = c.home.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.wizard) or hand.wizard.f!=f:
		return false
	var side: String = hand.wizard.wand_side()
	var wand: Weapon = hand.wizard.held_wand()
	if not is_instance_valid(wand) or hand.wizard._wand!=wand or not _free(c,wand) or f.fixed_hand[side] or wand.holder!=f or wand.freeze:
		return false
	if wand.global_position.distance_to(s.at)>Tuning.f("combo.disarm_max_m") or not clear(c,s,wand,wand.global_position,s.at):
		return false
	if f.release(side)!=wand:
		return false
	attach(c,s,wand,f,side)
	c.note("stripped",wand.get_instance_id())
	return true


static func release(c: Node3D,s: Dictionary,e: Dictionary) -> void:
	s.items.erase(e)
	if not is_instance_valid(e.b) or e.b.get_meta(KEY,0)!=c.get_instance_id():
		return
	var b: RigidBody3D = e.b
	b.remove_meta(KEY)
	if b.is_queued_for_deletion() or (b is Weapon and is_instance_valid(b.holder)):
		return
	b.collision_layer = e.saved.layer
	b.collision_mask = e.saved.mask
	b.freeze = false
	b.sleeping = false
	if b is Weapon:
		if is_instance_valid(Combat.current) and b not in Combat.current.loose_weapons:
			Combat.current.loose_weapons.append(b)
		if is_instance_valid(e.f) and e.f.is_inside_tree() and b.is_inside_tree():
			Recall.retrieve(e)
	else:
		b.age = 0.0
		b.still = 0.0
		b.set_physics_process(e.saved.proc)
		if not b.is_in_group(&"ammo"):
			b.add_to_group(&"ammo")
	if not b is Weapon or not is_instance_valid(b.holder):
		b.linear_velocity = s.dir*0.57+UP*0.34
	if not c.retired:
		c.note("freed",b.get_instance_id())


static func follow(c: Node3D,s: Dictionary,dt: float) -> void:
	var side: Vector3 = s.dir.cross(UP)
	for e: Dictionary in s.items.duplicate():
		if not is_instance_valid(e.b) or e.b.is_queued_for_deletion() or not e.b.is_inside_tree() or e.b.get_meta(KEY,0)!=c.get_instance_id():
			release(c,s,e)
			continue
		var b: RigidBody3D = e.b
		if b is Weapon and is_instance_valid(b.holder):
			release(c,s,e)
			continue
		var sign_ := -1.0 if int(e.n)%2==0 else 1.0
		var height := -0.099 if int(e.n)<2 else 0.135
		var goal: Vector3 = s.at+side*sign_*0.158+UP*height+s.dir*0.27
		if b is Weapon:
			goal = s.at+s.dir*0.052
		var at := b.global_position
		if not clear(c,s,b,at,goal) or (is_instance_valid(e.f) and goal.distance_to(e.origin)>Tuning.f("combo.disarm_max_m")):
			release(c,s,e)
			continue
		if e.ready and at.distance_to(goal)>0.76:
			release(c,s,e)
			continue
		b.global_position = goal if e.ready else at.move_toward(goal,float(c.cfg.haul_mps)*dt)
		if not e.ready and b.global_position.distance_to(goal)<0.03:
			e.ready = true
			c.cue("brand_clang",goal)
			c.note("plated",b.get_instance_id())
		if e.ready:
			b.global_basis = Basis.looking_at(s.dir,UP)
