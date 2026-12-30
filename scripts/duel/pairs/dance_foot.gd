extends CharacterBody3D
## Physical hop from one reachable piece. This never moves horizontally,
## never charges, and belongs to a capped spell zone, not a summon slot.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Shed := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const COPPER := Color("f9a354")
const MINT := Color("76ffe5")
const BRONZE := Color("884c27")
const MASK := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE
var owner_cast: Node3D
var piece := {}
var anchor := Vector3.INF
var support := RID()
var dead := false
var beat := -1
var stop := INF
var start := 0.0
var hp := 0.0
var pending := false


var toe_at := Vector3.INF
var toe_age := -1.0


func kick(f: Fighter,candidate: VoxelPart,reach: float) -> Dictionary:
	# The foot shoots toward the nearest face. The first physical
	# obstacle on the path decides which limb is touched, if any.
	var at := global_position
	var end := candidate.to_global(candidate.to_local(at).clamp(-candidate.half_ext,candidate.half_ext))
	var aim := at.direction_to(end.lerp(candidate.global_position,0.12))
	if aim.is_zero_approx():
		return {}
	var ray := PhysicsRayQueryParameters3D.create(at,at+aim*reach,MASK|VoxelPart.LAYER_BODY,[get_rid()])
	var touch := get_world_3d().direct_space_state.intersect_ray(ray)
	if touch.is_empty():
		return {}
	var limb := SolidPieces.contact_host(touch.collider,touch.shape) as VoxelPart
	if not is_instance_valid(limb) or limb.fighter!=f or limb.severed or limb.missing:
		return {}
	toe_age = owner_cast.age
	toe_at = touch.position
	return {"p":limb,"at":toe_at}


static func free_item(q: Dictionary) -> bool:
	if not is_instance_valid(q.get("body")) or not q.body.is_inside_tree() or q.body.is_queued_for_deletion():
		return false
	var b: Node = q.body
	for k: StringName in [&"raised_by",&"ord_tk_held",&"ord_wave_debris",&"held_by",&"grabbed_by",&"carried_by",&"woken_id",&"ord_hot_step"]:
		if b.has_meta(k):
			return false
	if Stock._busy_piece(b) or ("grabbed_by" in b and is_instance_valid(b.get("grabbed_by"))):
		return false
	if b is Breakable and ((b.carrying and is_instance_valid(b.structure)) or b.masonry or b.broken or b.family=="tile"):
		return false
	return true


func _support(at: Vector3,ignore: Array[RID]) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(at+UP*0.14,at-UP*1.74,MASK,ignore)
	var floor_hit := owner_cast.get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or floor_hit.normal.y<0.72 or floor_hit.collider.has_meta(&"ord_hot_step"):
		return {}
	return floor_hit


func join(c: Node3D,item: Dictionary) -> bool:
	if not free_item(item):
		return false
	owner_cast = c
	var ignore: Array[RID] = [item.body.get_rid()]
	var floor_hit := _support(item.at,ignore)
	if floor_hit.is_empty():
		return false
	support = floor_hit.rid
	anchor = floor_hit.position+UP*0.281
	var size_ := Vector3(0.56,0.41,0.49)
	var box := BoxShape3D.new()
	box.size = size_
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = box
	probe.transform = Transform3D(Basis.IDENTITY,anchor)
	probe.exclude = ignore
	probe.collision_mask = MASK|VoxelPart.LAYER_BODY
	if not c.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty() or not Stock.take(item):
		return false
	piece = item
	hp = float(c.cfg.prop_hp)*(0.52+0.48*float(item.k))
	start = c.age+float(c.dancers.size()%3)*float(c.cfg.hop_s)/6.0
	stop = start+Tuning.f("combo.dance.s")
	var col := CollisionShape3D.new()
	col.shape = box
	add_child(col)
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = MASK|VoxelPart.LAYER_BODY
	set_meta(&"ord_hot_step",item.id)
	c.court.add_child(self)
	global_position = anchor
	c.court.solid.contacted.connect(_hit)
	c.note("hopping",item.id)
	c.cue("hand_out",anchor)
	return true


func _hit(p: SolidPieces.Piece,contact: Dictionary) -> void:
	if dead or not is_instance_valid(owner_cast) or owner_cast.retired or contact.get("collider")!=self or not contact.get("first",false) or p.ward_hit or p.cast==owner_cast.cast_id:
		return
	if p.school=="necromancy":
		owner_cast.note("stilled",piece.id)
		retire()
		return
	hp -= maxf(float(contact.get("J",0.0)),p.mass_kg*float(contact.get("speed",0.0)))
	owner_cast.note("stopped_shot",p.id)
	if hp<=0.0:
		retire()


func tick() -> void:
	if dead:
		return
	if not is_instance_valid(owner_cast) or owner_cast.retired or owner_cast.age>=stop or not _grounded():
		retire()
		return
	_step_up()


func _grounded() -> bool:
	# A lower floor in range of the ray cannot sustain a chair in air.
	var floor_hit := _support(anchor,[get_rid()])
	return not floor_hit.is_empty() and floor_hit.rid==support and absf(floor_hit.position.y+0.281-anchor.y)<0.055


func _step_up() -> void:
	if dead:
		retire()
		return
	if owner_cast.age<start:
		return
	var phase := (float(owner_cast.age)-start)/float(owner_cast.cfg.hop_s)
	var u := fposmod(phase,1.0)
	var y := 4.0*u*(1.0-u)*float(owner_cast.cfg.height_m)
	var motion := anchor+UP*y-global_position
	move_and_collide(motion)
	if floori(phase)!=beat:
		beat = floori(phase)
		pending = true
	if pending and u>0.29:
		pending = false
		owner_cast.hop(self)
		owner_cast.note("hop",piece.id)


func sees(at: Vector3) -> bool:
	if not is_inside_tree():
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position,at,MASK,[get_rid()])).is_empty()


func retire() -> void:
	if dead:
		return
	dead = true
	collision_layer = 0
	collision_mask = 0
	if is_inside_tree() and is_instance_valid(owner_cast) and owner_cast.is_inside_tree() and not owner_cast.is_queued_for_deletion():
		Shed.shed(owner_cast,global_position,owner_cast.flat_aim(),piece)
	queue_free()


func paint(out: Array) -> void:
	if dead:
		return
	var at := global_position
	if toe_at.is_finite() and owner_cast.age-toe_age<0.16:
		var reach := 1.0 if owner_cast.quiet else 1.0-smoothstep(0.055,0.16,float(owner_cast.age)-toe_age)
		var tip := at.lerp(toe_at,reach)
		var hinge := at.lerp(tip,0.44)-UP*(0.07+0.13*(1.0-reach))
		Ink.line(out,at,hinge,0.107,BRONZE)
		Ink.line(out,hinge,tip,0.093,MINT,0.66)
		out.append(VoxelShape.cube(tip,0.146,COPPER,0.81))
	var dir: Vector3 = owner_cast.flat_aim()
	var side := dir.cross(UP)
	var high := clampf((at.y-anchor.y)/float(owner_cast.cfg.height_m),0.0,1.0)
	var tilt := 0.0 if owner_cast.quiet else sin((owner_cast.age-start)*11.2)*high*0.14
	var c := Color("7997b0") if piece.kind in ["iron","bronze"] else BRONZE
	for i in range(-2,3):
		var p := at+side*i*0.098+UP*tilt*i*0.23
		Ink.line(out,p-dir*0.21,p+dir*0.21,0.097,COPPER if i%2 else c,0.34)
	for s: float in [1.0,-1.0]:
		var elbow := at+side*s*0.17
		# Kick one copper slipper on each real hop. Keep the foot inside
		# the board's reach and hold its neutral pose on reduced motion.
		var kick := 0.0 if owner_cast.quiet else high*s*(-1.0 if beat%2==0 else 1.0)
		var toe := elbow-UP*(0.21-0.064*maxf(kick,0.0))+dir*(0.046+kick*0.073)
		Ink.line(out,elbow,toe,0.086,c)
		Ink.line(out,toe,toe+dir*0.112,0.083,MINT,0.79)
		out.append(VoxelShape.cube(toe+dir*0.106+UP*0.048*maxf(kick,0.0),0.105,COPPER,0.57))
		var pin := elbow-dir*0.14+UP*0.18
		Ink.line(out,elbow,pin,0.078,COPPER,0.31)
		out.append(VoxelShape.cube(pin,0.114,MINT,0.82))
		if high>0.33:
			var foot := anchor+side*s*0.27-UP*0.16
			Ink.line(out,foot,foot+(side*s+UP)*high*0.22,0.055,MINT,0.69)
