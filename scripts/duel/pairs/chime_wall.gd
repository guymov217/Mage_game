extends RefCounted
## The two sound orders share physical chimes. A strut is a swept
## collider with its own health. The whole line never pays for one hit.
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const UP := Vector3.UP
const SEA := Color("65ffdc")
var owner_cast: Node3D
var rails := {}


func bind(c: Node3D) -> void:
	owner_cast = c
	c.court.solid.contacted.connect(_on_piece)


func hang(q: Dictionary) -> void:
	var c := owner_cast
	var d: Vector3 = c.flat_aim()
	var xf := Transform3D(Basis.looking_at(d,UP),q.at+UP*0.96)
	var box := BoxShape3D.new()
	box.size = Vector3(0.84,1.49,0.16)
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = VoxelPart.LAYER_BODY | VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	query.shape = box
	query.transform = xf
	if not c.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return
	var rail := StaticBody3D.new()
	var shell := CollisionShape3D.new()
	shell.shape = box
	rail.collision_layer = VoxelPart.LAYER_WORLD
	rail.add_child(shell)
	c.add_child(rail)
	rail.global_transform = xf
	q["chime"] = rail
	q["joints"] = float(c.cfg.fence_J)
	q["shake"] = -1.0
	rails[rail] = q
	c.note("hung",rail.get_instance_id())


func remove(q: Dictionary) -> void:
	if is_instance_valid(q.get("chime")):
		var b: StaticBody3D = q.chime
		rails.erase(b)
		b.collision_layer = 0
		b.queue_free()
		q.erase("chime")


func clear() -> void:
	for q: Dictionary in rails.values():
		remove(q)


func _on_piece(p: SolidPieces.Piece,hit: Dictionary) -> void:
	var c := owner_cast
	if not is_instance_valid(c) or c.retired or p.ward_hit or not hit.get("first",false) or not rails.has(hit.get("collider")):
		return
	var q: Dictionary = rails[hit.collider]
	if p.school=="life":
		c.finish(q)
		c.note("dust",hit.at)
		return
	var impulse := maxf(float(hit.get("J",0.0)),p.mass_kg*float(hit.get("speed",0.0)))
	if impulse<=0.05:
		return
	q.shake = c.age
	q.joints -= impulse
	if p.school!="air" and is_instance_valid(p.caster) and c.eligible(p.caster):
		var pt: Vector3 = hit.at+hit.normal*0.138
		c.wall_reply(pt,p.caster)
	if float(q.joints)<=0.0:
		c.finish(q)


func draw(out: Array,q: Dictionary,axis: Vector3,t: float) -> void:
	var side := axis.cross(UP)
	var top: Vector3 = q.at+UP*1.71
	Rib.bone(out,top-side*0.438,top+side*0.438,0.104)
	var age := float(owner_cast.age)-float(q.shake)
	var amp := 0.019 if age>0.36 else 0.14*(1.0-age/0.36)
	for i in 5:
		var cap := top+side*(i-2)*0.176
		var heel := cap-UP*(1.43-0.097*absf(2-i))+axis*amp*sin(t*16.0+i*1.3)
		var joint := heel.lerp(cap,0.55+0.038*sin(i*1.8))
		Rib.bone(out,cap,joint,0.069,Rib.Hands.BONE)
		Rib.bone(out,joint,heel,0.079)
		out.append(VoxelShape.cube(joint,0.105,SEA,0.79))
	Rib.Skull.draw(out,top+UP*0.119,axis,0.71,0.61,0.46+0.31*sin(t*12.2),SEA)
