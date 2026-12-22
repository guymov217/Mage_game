extends RefCounted
## Chapter 5 and 6 use the same physical hands as the first four chapters.
const Early := preload("res://tests/campaign_input_early.gd")
const End := preload("res://tests/campaign_input_end.gd")
var _end := End.new()


func _whale(d: CreatureDirector, a: Creature) -> Dictionary:
	var m := a.memory
	var mark := func() -> Vector3:
		return d.Boss.Whale.aim(a) if is_instance_valid(a) and a.alive else Vector3.INF
	if m.pools.size() > 1 and not m.exhausted:
		return {"school":"ice","aim":mark,"delay":0.47,"size":0.27}
	if m.mode in ["surface","breach"] and not m.scored:
		var exposed := func() -> bool:
			return m.mode == "breach" or (is_instance_valid(a) and d.Boss.Whale.rising_target(a))
		return {"school":"earth","aim":mark,"release_when":exposed,"delay":0.38,"size":0.27}
	if m.move == "spout" and a.telegraph > 0.0 and a.telegraph < 0.42:
		return {"move":Vector2.LEFT if d.player().z > 0.0 else Vector2.RIGHT,"wait":0.32}
	return {"wait":0.10}


func _loom(d: CreatureDirector) -> Dictionary:
	var loom: Variant = d.mystery
	if loom.completed >= 0.0:
		return {"wait":0.12}
	# The wearer has to approach the open rim. Carry a live mantle to
	# the next bowl. Recast if the unassisted walk outlasted its flame.
	var at: Vector3 = loom.focus()
	var stand := at - Vector3.RIGHT * 0.86
	if (d.player()-stand).slide(Vector3.UP).length() > 0.39:
		return {"toward":stand,"stop":0.21,"timeout":2.4}
	if loom.charge[loom.selected] > 0.0:
		return {"wait":0.12}
	return {"school":"fire","form":"imbue","size":0.25,"noise":0.12,
		"seed":hash("Mimbue") & 0xffff,"aim":at+Vector3.RIGHT * 4.5,"delay":0.86}


func next(beat: int, d: CreatureDirector, n: int, elapsed: float) -> Dictionary:
	if beat >= 25:
		return _end.next(beat,d,n,elapsed)
	if d.mystery:
		return _loom(d) if beat == 23 else Early.puzzle(d)
	var a := Early.nearest(d)
	if a == null:
		return {"wait":0.08}
	var m := a.memory
	var gap := d.hand().distance_to(a.pos())
	match beat:
		17:
			# Step off the first marked landing while the second crawls in.
			if n==0 and d.active.size()>1:
				return {"toward":d.yard.spawns[0].position+Vector3(0.0,0,1.7),"stop":0.2,"timeout":0.85}
			if d.active.any(func(leech: Creature) -> bool: return bool(leech.memory.get("attached",false))):
				return {"wait":0.24,"guard":true}
			return {"school":"lightning","form":"nova" if gap<2.3 else "bolt",
				"aim":func(): return Early.lead(a),"size":0.30}
		19:
			var wick := func() -> Vector3:
				if not is_instance_valid(a) or not a.alive:
					return Vector3.INF
				return a.part_target("wick_heart") if a.active_part("wick_heart") else a.pos()
			var lit := a.age < float(m.get("exposed_until",-1.0))
			return {"school":"fire" if lit else "light","aim":wick,"size":0.30,"delay":0.30}
		20:
			return _whale(d,a)
		22:
			if gap < 2.9:
				return {"school":"fire","form":"nova" if gap<1.35 else "burst","size":0.34,
					"aim":a.pos,"delay":0.21}
			return {"school":"fire","size":0.25,"speed":1.75,"aim":func(): return Early.lead(a),"delay":0.26}
		24:
			if a.age < m.guard_until:
				return {"wait":0.11}
			var open := bool(d.Boss.Mother.opening(a))
			return {"school":"water" if open else "earth","size":0.26,
				"aim":func(): return d.Boss.Mother.aim(a),"delay":0.40}
	return {"error":"Unexpected room %d" % beat}


func rector(h: Node, s: AcademySession) -> bool:
	return await _end.rector(h,s)
