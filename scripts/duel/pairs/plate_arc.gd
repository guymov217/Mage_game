extends "res://scripts/duel/pairs/spectral_current.gd"
## One primary path and one conductor budget across a complete fan.
## Wands can carry a jump. Only a worn non-cosmetic plate amplifies it.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")


static func plate(f: Fighter) -> VoxelPart:
	if is_instance_valid(f) and f.has_meta(&"ord_mercury_cuff"):
		var mercury: Variant = f.get_meta(&"ord_mercury_cuff")
		if is_instance_valid(mercury):
			var conductor: VoxelPart = mercury.conductor(f)
			if is_instance_valid(conductor):
				return conductor
	if is_instance_valid(f) and f.has_meta(&"ord_quilt"):
		var quilt: Variant = f.get_meta(&"ord_quilt")
		if is_instance_valid(quilt):
			var part: VoxelPart = quilt.conductor(f)
			if is_instance_valid(part):
				return part
	if is_instance_valid(f) and f.has_meta(&"ord_iron_coat"):
		var patch_owner: Variant = f.get_meta(&"ord_iron_coat")
		if is_instance_valid(patch_owner):
			var worn: VoxelPart = patch_owner.iron_part(f)
			if is_instance_valid(worn):
				return worn
	if not is_instance_valid(f) or f is Creature:
		return null
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		for row: Dictionary in p.get_meta(&"armor",[]):
			if ClashSound.is_metal(row.mat) and not Fighter._cosmetic(row.id) and 1 in row.on:
				return p
	return null


static func limp(c: Node,f: Fighter,k: float) -> void:
	if not is_instance_valid(f) or not f.alive or f.state in ["down","rising"] or is_instance_valid(f.grabbed_by) or Knockback.guarded(f):
		return
	if f is Creature and (f.boss or f.reactor().guarded() or c.home.room.yields(f)<=0.0):
		return
	var span := float(c.cfg.limp_s)*clampf(c.home.room.dazes(f),0.0,1.0)*clampf(k,0.56,1.0)
	if span>=0.04 and RuneTrap.claim_control(f,span):
		f.stagger = maxf(f.stagger,span)
		c.note("limp",f.get_instance_id())


func preferred(_a: Vector3,_b: Vector3) -> Dictionary:
	return {}


func conduct_order(q: Dictionary) -> void:
	var target := {}
	if spec.form in ["bolt","beam","burst"]:
		var origin: Vector3 = q.a
		var axis := origin.direction_to(q.b)
		var reach := origin.distance_to(q.b)
		target = preferred(origin,q.b)
		if target.is_empty():
			var pool := []
			for site: Dictionary in Wire.conductors(self,origin):
				if not site.has("f") or eligible(site.f):
					pool.append(site)
			target = Wire.nearest(self,pool,origin,reach,axis)
		if not target.is_empty():
			q.b = target.at
			note("bent",q.b)
	fork(route(q,{},target))
