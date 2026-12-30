extends RefCounted
## Contact receipt only. The normal impulse and chip paths remain
## responsible for their own budgets. Never launch a second strike.


static func focus(h: HitEvent,f: Fighter,p: VoxelPart,at: Vector3,owner: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(p) or p.severed or p.missing or f.untouchable or h.has_meta(&"ord_emerald_plug") or h.radius_m>0.0:
		return false
	var via: Variant = null
	if p.has_meta(&"ord_lens"):
		via = p.get_meta(&"ord_lens")
	if is_instance_valid(via) and via.collect_focus(f,p,at,h.caster_id,false):
		h.set_meta(&"ord_emerald_plug",p.get_instance_id())
		return true
	if is_instance_valid(owner):
		if owner.has_meta(&"ord_lens_wand"):
			via = owner.get_meta(&"ord_lens_wand")
		else:
			return false
		if is_instance_valid(via) and via.collect_focus(f,p,at,h.caster_id,true):
			h.set_meta(&"ord_emerald_plug",p.get_instance_id())
			return true
	elif h.caster_id>=0 and f.is_inside_tree() and f.get_tree().has_group(&"ord_lens_wands"):
		for c: Node in f.get_tree().get_nodes_in_group(&"ord_lens_wands"):
			if is_instance_valid(c) and c.collect_focus(f,p,at,h.caster_id,true):
				h.set_meta(&"ord_emerald_plug",p.get_instance_id())
				return true
	return false


static func wand(f: Fighter) -> Weapon:
	if not is_instance_valid(f) or not f.alive or f is Creature:
		return null
	for hand: String in ["R","L"]:
		var w: Weapon = f.weapons.get(hand)
		if is_instance_valid(w) and w.is_inside_tree() and not w.is_queued_for_deletion() and not w.is_shield:
			return w
	return null


static func set_gem(c: Node,w: Weapon,whole: bool) -> Dictionary:
	var saved := {}
	if not is_instance_valid(w) or w.has_meta(&"ord_gem_owner") or w.vox.is_empty():
		return saved
	var indices := []
	for i: int in w.vox.size():
		if w.alive[i] and w.vox[i][4]!="grip":
			indices.append(i)
	if indices.is_empty():
		return saved
	var pts := w.voxel_places()
	if not whole:
		indices.sort_custom(func(a: int,b: int):return pts[a].length_squared()>pts[b].length_squared())
		indices.resize(maxi(1,ceili(indices.size()*Tuning.f("combo.payload_share"))))
	w.vox = w.vox.duplicate(true)
	w.set_meta(&"ord_gem_owner",c)
	for i: int in indices:
		saved[i] = w.vox[i][3]
		w.vox[i][3] = "emerald"
		w.refresh_gem(i)
	return saved


static func restore(c: Node,w: Weapon,saved: Dictionary) -> void:
	if not is_instance_valid(w) or not w.has_meta(&"ord_gem_owner") or w.get_meta(&"ord_gem_owner")!=c:
		return
	w.remove_meta(&"ord_gem_owner")
	for i: int in saved:
		if i<w.vox.size() and w.vox[i][3]=="emerald":
			w.vox[i][3] = saved[i]
			w.refresh_gem(i)
