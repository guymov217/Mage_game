extends RefCounted
## The caster still owns this one loose wand. A bare off-hand is usable
## during the chase. Picking up the wand restores ordinary input on the
## same frame. This state outlives the spell that originally dropped it.
const OWNER := &"ord_pick_owner"
const CLAIM := &"ord_pick_claim"
const UP := Vector3.UP


static func lease(f: Fighter,w: Weapon,side: String) -> void:
	var current: Dictionary = f.get_meta(CLAIM,{})
	if current.get("w")==w and w.get_meta(OWNER,0)==f.get_instance_id():
		# A rune intercepting an already lost wand must not restart
		# either the pickup delay or the original recovery deadline.
		return
	w.set_meta(OWNER,f.get_instance_id())
	f.set_meta(CLAIM,{"w":w,"side":side,"wait":0.29,"left":Tuning.f("combo.pickpocket.recall_s")})


static func bare(wiz: Node) -> String:
	if not is_instance_valid(wiz) or not is_instance_valid(wiz.f) or not wiz.f.has_meta(CLAIM):
		return ""
	var f: Fighter = wiz.f
	var s: Dictionary = f.get_meta(CLAIM)
	if not f.alive or not is_instance_valid(s.w) or s.w!=wiz._wand or is_instance_valid(s.w.holder) or s.w.get_meta(OWNER,0)!=f.get_instance_id():
		return ""
	if is_instance_valid(f.weapons.get("R")) or is_instance_valid(f.weapons.get("L")):
		return ""
	var side := "L" if s.side=="R" else "R"
	if not f.arm.has(side):
		return ""
	var arm: Dictionary = f.arm[side]
	if not is_instance_valid(arm.fore) or not is_instance_valid(arm.upper) or arm.fore.prosthetic!="":
		return ""
	if arm.fore.severed or arm.fore.missing or arm.fore.hanging or arm.upper.severed or arm.upper.missing or arm.upper.hanging:
		return ""
	return side


static func catch_wand(f: Fighter,w: Weapon,side: String) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(w) or is_instance_valid(w.holder) or not w.is_inside_tree():
		return false
	if w.get_meta(OWNER,f.get_instance_id())!=f.get_instance_id():
		return false
	for hand: String in [side,"L" if side=="R" else "R"]:
		if not f.arm.has(hand) or not is_instance_valid(f.arm[hand].fore) or not is_instance_valid(f.arm[hand].upper):
			continue
		if f.arm[hand].fore.severed or f.arm[hand].upper.missing:
			continue
		w.set_meta(&"slip_recall",f.get_instance_id())
		var got := f.pick_up(hand,w)
		w.remove_meta(&"slip_recall")
		if got:
			if w.has_meta(OWNER):
				w.remove_meta(OWNER)
			if f.has_meta(CLAIM):
				f.remove_meta(CLAIM)
			return true
	return false


static func step(wiz: Node,dt: float,active := "") -> void:
	var f: Fighter = wiz.f
	var q: Dictionary = f.get_meta(CLAIM)
	if not is_instance_valid(q.w) or q.w!=wiz._wand or q.w.get_meta(OWNER,0)!=f.get_instance_id() or not f.alive or is_instance_valid(q.w.holder) or not q.w.is_inside_tree():
		f.remove_meta(CLAIM)
		if is_instance_valid(q.w) and q.w.get_meta(OWNER,0)==f.get_instance_id():
			q.w.remove_meta(OWNER)
		return
	q.left -= dt
	q.wait -= dt
	var w: Weapon = q.w
	if q.wait>0.0 or not is_instance_valid(f.torso):
		return
	# A borrowed object must complete its owning spell's release.
	# An ordinary frozen / sleeping dropped wand has no such owner.
	for tag: StringName in [&"pinch_transit",&"ord_scavenged",&"hour_debris",&"ord_loose_measure",&"mixed_throw",&"catcher_hold",&"volley"]:
		if w.has_meta(tag):
			return
	var spare := bare(wiz)
	if w.freeze and q.left>0.0 and spare!="":
		return
	var arm: VoxelPart = f.arm[q.side].fore
	var missing := not is_instance_valid(arm) or arm.severed or arm.missing or arm.hanging
	var at := f.torso.global_position
	if q.left>0.0 and not missing and spare!="":
		var delta := w.global_position-at
		if absf(delta.y)>1.91 or delta.slide(UP).length()>Tuning.f("combo.pickpocket.reclaim_m"):
			return
		var ray := PhysicsRayQueryParameters3D.create(at,w.global_position+UP*0.08,VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE,[w.get_rid()])
		if not f.torso.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return
	# An automatic return must not cancel a live drawing or its charge.
	var preferred: String = spare if active!="" and active==spare else q.side
	if not catch_wand(f,w,preferred):
		q.wait = 0.17
