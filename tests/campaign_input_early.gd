extends RefCounted
## Chapters 1–4. This controller knows the live lesson and enemy poses.
## All progress is left to spells, collisions, survival and campaign logic.

## The bot thinks like the third hint: the room's next correct step, drawn, aimed and paid for like everything else.
static func puzzle(d: CreatureDirector) -> Dictionary:
	var step: Dictionary = d.mystery.answer()
	if step.is_empty() or d.clock < d.mystery.opened + 0.82:
		return {"wait":0.12}
	if step.has("from") and (d.player()-step.from).slide(Vector3.UP).length() > 0.36:
		return {"toward":step.from,"stop":0.2,"timeout":3.6}
	var again := func() -> Vector3:
		var now: Dictionary = d.mystery.answer()
		return now.at if now.has("at") else step.at
	var result := {"school":step.school,"payload":step.get("payload",""),"form":step.form,"aim":again,"size":0.31,"delay":0.59,"seed":7181+int(d.clock)}      # a misread glyph is drawn anew, not repeated
	if step.form == "wall":
		result.merge({"size":0.30,"delay":0.95,"mana":34.0},true)
	elif step.form == "imbue":
		result.merge({"size":0.25,"noise":0.12,"seed":hash("Mimbue") & 0xffff,"aim":step.at+Vector3.RIGHT*4.5,"delay":0.86},true)
	if step.has("payload"):
		result.merge(_steam_parameters(),true)
	return result


static func _steam_parameters() -> Dictionary:
	return {"seed":17,"comma_s":0.55,"size":0.23,"speed":1.20,"noise":0.25,"mana":41.0}


static func nearest(d: CreatureDirector) -> Creature:
	var chosen: Creature
	var cost := INF
	for a: Creature in d.active:
		if not a.alive:
			continue
		var distance := d.hand().distance_to(a.pos())
		if a.memory.get("state","") == "silk":
			distance += 40.0   # (it sleeps)
		elif a.memory.get("state","") == "write":
			distance += 20.0   # (in its dust)
		# Ink first in the mixed-room exercise. Target the other drop
		# while a dried one is already crumbling.
		if a.cid == "ink_drops" and a.memory.get("state","") != "dried":
			distance -= 40.0
		if distance < cost:
			cost = distance
			chosen = a
	return chosen


static func lead(a: Creature, speed := 30.0) -> Vector3:
	if not is_instance_valid(a) or not a.alive:
		return Vector3.INF
	var p := a.pos()
	var hand: Vector3 = a.director.hand()
	var velocity := a.torso.linear_velocity.limit_length(5.0)
	return p + velocity*minf(0.28,p.distance_to(hand)/speed)


# A drop can merge or crumble while the pen is still moving. Capturing
# the Node directly logs an error before lead() can check its lifetime.
static func tracking(a: Creature) -> Callable:
	var target: WeakRef = weakref(a)
	return func() -> Vector3:
		return lead(target.get_ref() as Creature)


func _library(d: CreatureDirector, a: Creature, n: int) -> Dictionary:
	var near := d.hand().distance_to(a.pos())
	if a.cid == "ink_drops":
		if a.memory.get("state","") == "dried":
			return {"wait":0.10}
		# A low target inside the camera's pitch limit is below the
		# crosshair. A Nova centered on the wizard also dries merged ink.
		var feet := (a.pos()-d.player()).slide(Vector3.UP).length()
		if feet < 2.18:
			return {"school":"fire","form":"nova","aim":a.pos,"size":0.34,"delay":0.36,"mana":30.0}
		if a.memory.get("units",1) > 1:
			return {"school":"earth","aim":a.pos,"delay":0.30,"size":0.24}
		if near < 3.12:
			return {"school":"fire","form":"burst","aim":a.pos,"size":0.37,"delay":0.26}
		return {"school":"fire","aim":tracking(a),"size":0.28,"delay":0.28}
	# A crane dodges aimed bolts. A burst can catch it on the next dive.
	if near < 1.55:
		return {"school":"fire","form":"nova","aim":a.pos,"size":0.34}
	if a.model_id == "foldling_box":
		return {"school":"air","form":"burst" if near<3.0 else "bolt","size":0.37,"aim":a.pos}
	if near < 3.15:
		return {"school":"fire","form":"burst","size":0.37,"aim":a.pos,"delay":0.18}
	if n%4 == 3:
		return {"school":"fire","form":"beam","aim":a.pos,"hold":1.22,"mana":34.0}
	return {"school":"fire","aim":tracking(a),"size":0.32,"delay":0.26}


func _greenheart(a: Creature) -> Dictionary:
	var m := a.memory
	if m.has("pod") and (m.pod.airborne or m.pod.blocking):
		# A quick shot may crush the pod itself. If late, recover by
		# burning the wall it grew before returning to the root.
		return {"school":"fire","aim":m.pod.focus(),"size":0.25,"mana":20.0,"delay":0.32}
	if m.stage == 0:
		var at: Vector3 = m.anchors[0].global_position + Vector3.RIGHT*0.85
		return {"school":"telekinesis","aim":at,"delay":0.38,"size":0.25,"mana":53.0}
	return {"school":"earth" if m.stage==1 else "fire","size":0.25,"delay":0.45,
		"aim":func(): return a.part_target("heart") if is_instance_valid(a) and a.alive else Vector3.INF}


func _storm(d: CreatureDirector) -> Dictionary:
	for a: Creature in d.active:
		if a.memory.hungry and a.age >= a.memory.recover_until:
			var action := _steam_parameters()
			action.merge({"school":"fire","payload":"water","aim":a.pos,"delay":0.38})
			return action
	# Don't feed a charging storm. Sidestep the marked discharge.
	for a: Creature in d.active:
		if a.telegraph > 0.0 and a.telegraph < 0.34 and a.memory.storm_move in ["storm_bolt","downdraft"]:
			return {"move":Vector2.RIGHT if d.player().z < 0.0 else Vector2.LEFT,"wait":0.32}
	return {"wait":0.12}


func next(beat: int, d: CreatureDirector, n: int, _elapsed: float) -> Dictionary:
	if d.mystery:
		return puzzle(d)
	var a := nearest(d)
	if a == null:
		return {"wait":0.08}
	var m := a.memory
	match beat:
		1,2,3:
			return _library(d,a,n)
		5:
			if m.has("root_lesson"):
				var lesson = m.root_lesson
				if lesson.moving:
					if d.course and not d.course.hunt.is_empty() and d.caster.pool.mana > 45.0 and d.course.hunt.phase in ["aim","run"]:
						# (its crest shows above the floor: a stone there brings it up)
						return {"school":"earth","aim":func() -> Vector3: return d.course.crest(a) if is_instance_valid(a) and a.alive and lesson.moving else Vector3.INF,"size":0.27,"delay":0.2}
					return {"wait":0.09}
				var tip := func() -> Vector3:
					if not is_instance_valid(a) or not a.alive:
						return Vector3.INF
					var p: Vector3 = lesson.focus()
					return p+a.torso.linear_velocity.limit_length(2.5)*minf(0.20,d.hand().distance_to(p)/30.0)
				return {"school":"earth" if lesson.glowing() else "fire","aim":tip,
					"size":0.29,"speed":1.24,"mana":22.0,"delay":0.27}
			return {"school":"fire","aim":a.pos,"size":0.30}
		6:
			return _greenheart(a)
		8:
			if d.course:
				# (he goes on with the one he has frosted, and keeps his stones while they whirl)
				for other: Creature in d.active:
					if other.age < float(other.memory.get("facet_frost_until",-1.0)):
						a = other
						m = a.memory
			var frosted := a.age < float(m.get("facet_frost_until",-1.0))
			if frosted and d.course and d.course.guards(a):
				return {"wait":0.08}
			return {"school":"earth" if frosted or m.get("cracked",false) else "ice","aim":func() -> Vector3: return Vector3.INF if not is_instance_valid(a) or not a.alive else (a.part_target("violet") if int(m.get("skin",0)) > 0 and a.active_part("violet") else a.pos()),
				"size":0.27,"delay":0.37}
		10:
			return _storm(d)
		12:
			# Don't chase a weaving head indefinitely. Bank enough mana for
			# the counter before spending a shot to stop the chain with ice.
			var counter := String(d.Ordinary._counter(m.first))
			var frozen: bool = a.brain is RuneSnakeBrain and a.brain.until("frozen")
			var setup := not frozen and counter != "ice" and n % 3 == 0
			var point := func() -> Vector3:
				if not is_instance_valid(a) or not a.alive:
					return Vector3.INF
				var head := a.part_target(m.head)
				var travel := minf(0.24, d.hand().distance_to(head) / 29.0)
				return head + a.torso.linear_velocity.limit_length(3.8) * travel
			return {"school":"ice" if setup else counter, "aim":point,
				"delay":0.22, "mana":42.0 if setup else 22.0, "size":0.27, "speed":1.6}
		14:
			# Sweep the far edge of the shelf when the real wand line is
			# blocked. Prefer a visible sun to repeatedly changing sides.
			var anchor: Vector3 = d.yard.spawns[0].position
			var seen := false
			for star: Creature in d.active:
				var hit: Dictionary = d.projectiles.raycast(d.hand(),star.pos())
				if hit.get("actor")==star:
					a = star
					seen = true
					break
			if n==0 or (not seen and n<9):
				var side := 1.0 if a.pos().z>=0.0 else -1.0
				return {"toward":anchor+Vector3(1.0,0,side*3.1),"stop":0.25,"timeout":1.8}
			return {"school":"telekinesis" if d.active.size()>1 and n<=3 else "arcane",
				"aim":tracking(a),"delay":0.53,"size":0.29}
		15:
			if d.Boss.Atlas.folded(a):
				return {"toward":m.fold.safest_side(),"stop":0.22,"timeout":1.85}
			if m.stage == 0:
				if m.burn_until > 0.0:
					return {"wait":0.10}
				return {"school":"fire", "aim":func(): return d.Boss.Atlas.ribbon(a), "delay":0.46}
			return {"school":"earth","aim":func(): return d.Boss.Atlas.cover(a),"size":0.28,"delay":0.45}
	return {"error":"Unexpected room %d" % beat}
