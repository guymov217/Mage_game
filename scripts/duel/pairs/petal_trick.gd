extends RefCounted
## Both tricks have a physical root on continuous exposed soil. A
## prisoner can still cast or turn and a dash tears the root free.
const Leaf := preload("res://scripts/duel/pairs/grove_art.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const Up := Vector3.UP
const Petals := [Color("fee595"),Color("ffabd2"),Color("a590ff"),Color("ffefd6")]


static func soil(c: Node,at: Vector3) -> bool:
	if not at.is_finite():
		return false
	var ray := PhysicsRayQueryParameters3D.create(at+Up*0.19,at-Up*0.21,c.MASK)
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<0.71 or hit.collider is FloorLayer or hit.collider.has_meta(&"bedrock"):
		return false
	var body := SolidPieces.breakable_of(hit.collider)
	return not is_instance_valid(body) or (not body.broken and (body.kind!="wood" or c.spec.subject=="nature" and c.spec.payload in ["lightning","sound"]))


static func bind(c: Node,f: Fighter,a: Vector3,scale_k := 1.0) -> Node:
	if not is_instance_valid(f) or not f.alive or f.state!="stand" or f.in_air() or is_instance_valid(f.grabbed_by) or DuelDodge.passing(f) or Knockback.guarded(f):
		return null
	if f is Creature and (f.boss or f.reactor().guarded() or c.home.room.yields(f)<=0.0):
		return null
	if not soil(c,a) or not c.sees(a+Up*0.16,f.torso.global_position):
		return null
	var span := float(c.cfg.hold_s)*Tuning.f("combo.payload_share")*clampf(scale_k,0.0,1.0)*clampf(c.home.room.dazes(f),0.0,1.0)*clampf(c.spec.power,0.68,1.0)
	if span<0.06:
		return null
	var grip: Node = c.hold(f,a,span,{"colors":Leaf.BARK,"width_m":0.073,"turns":2.4,"emit":0.14})
	if is_instance_valid(grip):
		c.note("ankle",f.get_instance_id())
		c.cue("vine_snap",a)
	return grip


static func flower(out: Array,foot: Vector3,n: int,h: float) -> void:
	var top := foot+Up*h
	var d := Vector3.RIGHT.rotated(Up,n*2.39)
	Ink.line(out,foot,top,0.046,Leaf.LEAVES[1],0.09)
	Ink.line(out,foot+Up*h*0.29,foot+Up*h*0.63+d*0.12,0.051,Leaf.LEAVES[2],0.16)
	for i in 5:
		var axis := d.rotated(Up,TAU*i/5.0)
		out.append(VoxelShape.cube(top+axis*0.075,0.084,Petals[n%4],0.28))
	out.append(VoxelShape.cube(top+Up*0.041,0.061,Color("fcb336"),0.61))


static func burst(out: Array,a: Vector3,d: Vector3,h: float,light: bool) -> void:
	for i in 9:
		var u := i/8.0
		var v := (i+1)/8.0
		var b := a+Up*h*u+d*(0.32*u*u)
		var e := a+Up*h*v+d*(0.32*v*v)
		Ink.line(out,b,e,0.138-0.067*u,Leaf.BARK[i%4],0.09)
		if i%2:
			var side := d.cross(Up)*(1.0 if i%4==1 else -1.0)
			Ink.line(out,e,e+side*0.17+Up*0.069,0.068,Leaf.LEAVES[2] if not light else Petals[i%4],0.55)
