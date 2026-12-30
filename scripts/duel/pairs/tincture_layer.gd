extends RefCounted
## Wearable mass belongs to a single real attachment. A creature with
## no equipment carries the coating on a living part instead.
const Plate := preload("res://scripts/duel/pairs/forge_contact.gd")
const TAG := &"ord_tincture_piece"


# A queued blow that glanced off a shield or moved to a different part
# cannot start a garment effect. Cloth can take the whole physical hit.
static func landed(p: VoxelPart,result: Dictionary) -> bool:
	var at: Vector3 = result.get("contact_point",Vector3.INF)
	if not at.is_finite() or not p.is_inside_tree() or result.get("deflected",false):
		return false
	var injured := int(result.get("injured_part",0))
	if injured!=0:
		return injured==p.get_instance_id()
	return result.get("cloth_only",false) or result.get("armor",false)


static func fit(c: Node,f: Fighter,p: VoxelPart,at: Vector3,gain: float,limit: float) -> Dictionary:
	if not is_instance_valid(p) or not p.is_inside_tree() or p.fighter!=f or p.has_meta(TAG) or p.stone or p.severed or p.missing or p.freeze:
		return {}
	var plate := Plate.pick(f,p,at,maxf(0.12,p.half_ext.length()*1.16),false)
	var cloth: ClothSurface
	var seed := -1
	if not plate.is_empty():
		if not Plate.take(c,plate,true):
			return {}
	elif not f is Creature:
		cloth = ClothLayer.surface(p)
		if not is_instance_valid(cloth) or not cloth.live() or cloth.has_meta(&"ord_leaf_gold"):
			return {}
		var best := INF
		var lp := p.to_local(at)
		for i: int in cloth.lay.n:
			if cloth.is_cloth(i) and cloth.over_live(i) and not cloth.opened(i):
				var d := lp.distance_squared_to(cloth.lay.pos[i])
				if d<best:
					seed = i
					best = d
		if seed<0:
			return {}
	var kg := minf(p.mass*gain,limit)
	var q := {"p":p,"f":f,"kg":kg,"base":p.mass,"cell":plate,"cloth":cloth,"seed":seed,"owner":c.get_instance_id()}
	p.set_meta(TAG,c)
	p.mass += kg
	return q


static func live(c: Node,q: Dictionary) -> bool:
	if q.is_empty() or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.missing or q.p.severed or q.p.fighter!=q.f or q.p.stone or q.p.freeze or not q.p.has_meta(TAG) or q.p.get_meta(TAG)!=c:
		return false
	if not q.cell.is_empty():
		return Plate.live(c,q.cell)
	if q.f is Creature:
		return true
	return is_instance_valid(q.cloth) and q.cloth.live() and q.cloth==ClothLayer.surface(q.p,false) and not q.cloth.opened(q.seed) and q.cloth.over_live(q.seed)


static func release(c: Node,q: Dictionary) -> void:
	if q.is_empty() or q.owner!=c.get_instance_id():
		return
	Plate.release(c,q.cell)
	if is_instance_valid(q.p) and q.p.has_meta(TAG) and q.p.get_meta(TAG)==c:
		q.p.remove_meta(TAG)
		if is_equal_approx(q.p.mass,float(q.base)+float(q.kg)):
			q.p.mass = q.base
		elif q.p.mass>float(q.kg) and not is_equal_approx(q.p.mass,q.base):
			q.p.mass -= float(q.kg)
	q.owner = -1
