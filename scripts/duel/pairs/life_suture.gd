extends RefCounted
## A cut belongs to a living attached part. A detached piece cannot
## drain its owner and cannot consume a stitch meant for a live limb.


static func _open(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.missing and not p.severed and (p.bleed > 0.0 or p.artery > 0.0 or (p.has_meta(&"rime_stump") and p.stump and p.stump_t < 12.0))


## BotSense asks on every decision. No sorting or array allocation.
static func has_wound(f: Fighter) -> bool:
	if is_instance_valid(f) and f.alive:
		for p: VoxelPart in f.parts:
			if _open(p):
				return true
	return false


static func wounds(f: Fighter, at := Vector3.INF) -> Array:
	var cuts := []
	if not is_instance_valid(f) or not f.alive:
		return cuts
	for p: VoxelPart in f.parts:
		if _open(p):
			cuts.append(p)
	if at.is_finite():
		cuts.sort_custom(func(a: VoxelPart, b: VoxelPart) -> bool:
			return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	else:
		cuts.sort_custom(func(a: VoxelPart, b: VoxelPart) -> bool:
			return a.artery + a.bleed > b.artery + b.bleed)
	return cuts


static func extract(p: VoxelPart) -> bool:
	if is_instance_valid(p) and p.has_meta(&"ord_cloth_beast"):
		var moth: Node = p.get_meta(&"ord_cloth_beast").get_ref()
		if is_instance_valid(moth) and moth.refuses(p):
			return true
	if not is_instance_valid(p) or not p.has_meta(&"ord_bone_splinter"):
		return false
	var ref: WeakRef = p.get_meta(&"ord_bone_splinter")
	var cast: Node = ref.get_ref()
	if is_instance_valid(cast) and not cast.retired:
		return cast.extract(p)
	p.remove_meta(&"ord_bone_splinter")
	return false


static func close(p: VoxelPart) -> bool:
	if not _open(p) or extract(p):
		return false
	# A real stitch while the frozen cap is on also closes the stump's
	# passive wound. Do not change severed geometry or put the limb back.
	if p.has_meta(&"rime_stump") and p.stump:
		p.stump_t = maxf(p.stump_t, 12.0)
		p.remove_meta(&"rime_stump")
	if p.bleed+p.artery>0.0:
		p.set_meta(&"ord_fresh_closure",{"when":VoxelPart.clock(),"amount":p.bleed+p.artery})
	p.bleed = 0.0
	p.artery = 0.0
	return true


static func friendly(c: Node, f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and not f is Creature and is_instance_valid(c.source) and (f == c.source or SpellHits.teammate(c.source.slot, f))
