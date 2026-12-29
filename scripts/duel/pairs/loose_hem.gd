extends RefCounted
## A grip is tied to a specific surviving cloth cell or carried item.
## A hand, the weapon sockets or a cosmetic are never fallback handles.

static func take(f: Fighter,near: Vector3) -> Dictionary:
	if f is Creature:
		return {}
	if f.held_item is Dictionary:
		var held: Variant = f.held_item.get("node")
		if is_instance_valid(held) and held is Node3D and not held is Weapon and f.held_item.get("type")!="wand":
			return {"item":held,"f":f}
	var best := {}
	var gap := INF
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p==f.head:
			continue
		var cloth := ClothLayer.surface(p)
		if cloth==null or not cloth.live() or cloth.hat!=null:
			continue
		var local := p.to_local(near)
		for region: Dictionary in cloth.lay.loose.values():
			for i: int in region.cells:
				if not cloth.lay.is_loose(i) or cloth.opened(i) or not cloth.is_cloth(i) or cloth.has(i,ClothSurface.BURN):
					continue
				var distance := cloth.lay.pos[i].distance_squared_to(local)
				if distance<gap:
					gap = distance
					best = {"cloth":cloth,"i":i,"f":f}
	return best


static func point(q: Dictionary) -> Vector3:
	if q.is_empty() or not is_instance_valid(q.f) or not q.f.alive:
		return Vector3.INF
	if q.has("item"):
		if is_instance_valid(q.item) and q.f.held_item is Dictionary and q.f.held_item.get("node")==q.item:
			return q.item.global_position
		return Vector3.INF
	var cloth: ClothSurface = q.cloth
	if not is_instance_valid(cloth.p) or cloth.p.fighter!=q.f or cloth.p.missing or cloth.p.severed or not cloth.live():
		return Vector3.INF
	if cloth.opened(q.i) or cloth.has(q.i,ClothSurface.BURN) or ClothLayer.surface(cloth.p,false)!=cloth:
		return Vector3.INF
	return cloth.cell_world(q.i).origin
