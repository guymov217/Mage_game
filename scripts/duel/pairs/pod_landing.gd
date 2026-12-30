extends RefCounted
## Keep the exact event until armour has answered. Story beasts use
## their own volume and the story spell id, never the player's aim point.
const Tissue := preload("res://scripts/duel/pairs/edge_flow.gd")
var pending := {}


func record(c: Node,h: HitEvent,f: Fighter,p: VoxelPart,before: int,context: Dictionary) -> void:
	if h==null or h.caster_id!=c.source.slot:
		return
	pending[h.get_instance_id()] = {"h":h,"f":f,"p":p,"until":c.age+0.21,"ok":false,"before":before,"site":context}


func confirm(h: HitEvent,f: Fighter,p: VoxelPart,result: Dictionary) -> void:
	var id := h.get_instance_id()
	var q: Dictionary = pending.get(id,{})
	if q.is_empty():
		return
	if q.f!=f or q.p!=p or not is_instance_valid(p) or p.fighter!=f or result.is_empty() or result.get("stopped",false) or result.get("blocked",false) or result.get("cocoon",false) or result.get("clot",false):
		pending.erase(id)
		return
	q.ok = f is Creature or Tissue.tissue(result,p)
	if not q.ok:
		pending.erase(id)


func step(c: Node,pay: Callable) -> void:
	for id: int in pending.keys():
		var q: Dictionary = pending[id]
		var f: Fighter = q.f
		var p: VoxelPart = q.p
		if c.retired or c.age>=float(q.until) or not is_instance_valid(p) or not is_instance_valid(f) or not c.eligible(f) or p.fighter!=f or p.freeze or p.stone or p.missing or p.severed or q.h.caster_id!=c.source.slot:
			pending.erase(id)
			continue
		if f is Creature:
			if not (q.ok or (c.trial_id>0 and f.last_spell_id==c.trial_id)) or f.visual.cell_count()>=int(q.before):
				continue
		elif not q.ok:
			continue
		pending.erase(id)
		pay.call(f,p,q.site)
