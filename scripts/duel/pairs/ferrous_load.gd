extends RefCounted
## Armor is read from living cells each time. A loose sleeve, a corpse,
## consumable shards and an empty wand socket never count as armour.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")


static func live(f: Fighter,p: VoxelPart) -> bool:
	return is_instance_valid(f) and is_instance_valid(p) and p.fighter==f and not p.severed and not p.missing and not p.freeze and not p.stone


static func mass(f: Fighter) -> float:
	var kg := 0.0
	for p: VoxelPart in f.parts:
		if not live(f,p):
			continue
		for plate: Dictionary in p.get_meta(&"armor",[]):
			if plate.mat in Iron.METAL and not Fighter._cosmetic(plate.id) and 1 in plate.on:
				kg += int(plate.alive)*float(Data.material(String(plate.mat)).get("mass",0.03))*Armory.KG_PER_CELL
	return kg


static func move(c: Node,f: Fighter,dv: Vector3) -> void:
	if not is_instance_valid(f.torso) or dv.is_zero_approx() or not c.sees(f.torso.global_position,f.torso.global_position+dv.normalized()*0.32):
		return
	var k := clampf(c.home.room.yields(f),0.0,1.0)
	for p: VoxelPart in f.parts:
		if live(f,p):
			p.apply_central_impulse(p.mass*dv*k)


static func loose(p: SolidPieces.Piece) -> bool:
	if p.state not in [SolidPieces.LOOSE,SolidPieces.REST] or p.energy or p.heat>0.0 or p.fade_s>0.0:
		return false
	if p.ward_hit or float(p.get_meta(&"catcher_return",-1.0))>RuneTrap.clock():
		return false
	for tag: StringName in [&"catcher_hold",&"water_globe",&"trawl_load",&"wash_stock",&"ord_carousel",&"ord_woken_prop",&"hour_debris"]:
		if p.has_meta(tag):
			return false
	return p.mat.begins_with("metal") or p.mat=="iron" or p.school=="metal"


static func fitting(c: Node,from: Vector3,reach: float,min_kg: float) -> Dictionary:
	var closest := {}
	var world: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.is_queued_for_deletion() or not c.court.is_ancestor_of(b) or b.kind not in Iron.METAL or b.broken or b.collision_layer==0 or b.has_meta(&"ord_tk_held") or b.has_meta(&"through_layer") or b.get_meta(&"through",false):
			continue
		if b.has_meta(&"ord_tk_held") or b.has_meta(&"ord_woken_prop") or b.has_meta(&"raised_by") or b.kind not in Breakable.KINDS:
			continue
		var box := Growth.box_of(b)
		var point := from.clamp(box.position,box.end)
		var kg := (b.litres_total if b.litres_total>0.0 else 127.0*box.get_volume())*float(Breakable.KINDS[b.kind].density)
		if kg<min_kg or from.distance_to(point)>=reach:
			continue
		var ray := PhysicsRayQueryParameters3D.create(from,point,c.MASK,[b.get_rid()])
		if not world.intersect_ray(ray).is_empty():
			continue
		closest = {"node":b,"at":point,"id":b.get_instance_id()}
		reach = from.distance_to(point)
	return closest


# Only an injury on the paid limb qualifies. Surface reactions,
# an intercepted shot and another cast's merged hit do not.
static func accepted(c: Node,h: HitEvent,f: Fighter,p: VoxelPart,res: Dictionary) -> bool:
	if c.retired or not live(f,p) or not f.alive or not is_instance_valid(c.source) or not c.source.alive:
		return false
	if res.get("injured_part",0)!=p.get_instance_id() or not p.is_inside_tree():
		return false
	for key: String in ["blocked","stopped","cloth_only","stone","clot","cocoon","deflected"]:
		if res.get(key,false):
			return false
	return c.court.solid._shard_target(c.source,h.caster_id,f,p)


# Use the engine's hole, including insertion depth, between periodic
# SolidPieces checks. The pin cannot pull on missing tissue for one tick.
static func pin_live(c: Node,f: Fighter,p: VoxelPart,pin: SolidPieces.Piece) -> bool:
	if pin==null or pin.state!=SolidPieces.LODGED or pin.fade_s>0.0 or pin.part!=p or pin.fighter!=f:
		return false
	if not live(f,p) or not p.is_inside_tree() or not f.alive or pin not in c.court.solid.pieces:
		return false
	var hole: Vector3 = pin.local*(Vector3.FORWARD*(pin.size_m*0.5-pin.depth))
	return not p.voxels_within(hole,pin.depth+SolidPieces.rf("lodge.voxel_check_m"),1).is_empty()


static func ours(c: Node,f: Fighter,p: VoxelPart,pin: SolidPieces.Piece) -> bool:
	return pin!=null and pin.owner_id==c.get_instance_id() and pin.cast==c.cast_id and pin.caster==c.source and pin_live(c,f,p,pin)


# Small unarmed sparks. Cool spray flies back from a Ward, amber teeth
# peel off sideways from the entry point of the real lodged slug.
static func spray(c: Node,at: Vector3,way: Vector3,reflected: bool) -> void:
	if not at.is_finite() or way.is_zero_approx():
		return
	var axis := -way.normalized()
	var fan := SolidPieces.basis_fwd(axis)
	var color := Color("65edff") if reflected else Color("ffad57")
	for i in 7:
		var theta := TAU*float(i)/7.0
		var spoke := fan.x*cos(theta)+fan.y*sin(theta)
		var launch := axis*4.6+spoke*1.93 if reflected else axis*0.92+spoke*(1.5+float(i%3)*0.57)
		c.fling(at,launch,0.039+0.009*(i%2),Color("fff6c2") if i%3==0 else color,1.17,0.18+0.04*(i%3),0.65)
