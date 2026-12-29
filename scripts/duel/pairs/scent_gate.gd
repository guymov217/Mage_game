extends RefCounted
## A hound can use a door only on the heels of an observed, successful
## player crossing. No ordinary teleport or distant mark creates a pass.
const Gate := preload("res://scripts/duel/school_portals.gd")
const Cub := preload("res://scripts/duel/pairs/field_runner.gd")
const UP := Vector3.UP


static func observe(c: Node,body: Cub,f: Fighter) -> void:
	if c.duel==null or f is Creature or body.count>0:
		return
	var id := f.get_instance_id()
	var now: float = c.duel.clock
	var here := f.torso.global_position
	if body.route.tracking==id and body.route.door.is_empty():
		for gate: Node in c.court.solid.blade_walls:
			if not gate is Gate or not gate._live() or gate.gates.size()!=2 or now>=gate._until:
				continue
			var expiry := float(gate._ready_after.get(id,-1.0))
			if expiry<=now or expiry<=float(body.route.stamp):
				continue
			body.route.stamp = expiry
			for i in 2:
				var a: Vector3 = gate.gates[i].at
				var b: Vector3 = gate.gates[1-i].at
				var before: Vector3 = body.route.last
				if (before-a).slide(UP).length()>1.56 or (here-b).slide(UP).length()>2.03 or before.distance_to(here)<1.8:
					continue
				var n: Vector3 = gate.gates[i].n
				n *= -1.0 if (before-a).dot(n)<0.0 else 1.0
				body.route.door = {"gate":gate,"at":a,"end":b,"slot":i,"axis":n,"until":minf(expiry,float(gate._until))}
				c.note("scent_gate",a)
				break
	body.route.tracking = id
	body.route.last = here


static func step(c: Node,body: Cub) -> Vector3:
	var q: Dictionary = body.route.door
	if q.is_empty():
		return Vector3.INF
	var gate: Gate = q.gate if is_instance_valid(q.gate) else null
	if gate==null or not gate._live() or gate.gates.size()!=2 or c.duel.clock>=q.until or gate.gates[q.slot].at!=q.at or gate.gates[1-int(q.slot)].at!=q.end:
		q.clear()
		return Vector3.INF
	var a: Vector3 = q.at
	if (body.global_position-a).slide(UP).length()>0.37:
		return a
	var cut := Gate.trace(gate.gates,a+q.axis*0.45+UP*0.352,-q.axis*0.9,Vector2(0.224,0.192))
	if cut.is_empty() or cut.slot!=q.slot or not cut.has("exit") or not gate._mouth_clear(cut,0.244):
		return a
	var exit_at: Vector3 = q.end+cut.normal*0.39
	var foot := body.floor_at(exit_at+UP*0.084)
	if not foot.is_finite() or absf(foot.y-exit_at.y)>0.112 or not gate._free(foot+UP*0.352,Vector3(0.237,0.205,0.237),Basis.IDENTITY,[]):
		return a
	var was := body.global_position
	body.global_position = foot
	body.face = cut.rotation*body.face
	body.count += 1
	body.wake.clear()
	gate._ready_after[body.get_instance_id()] = c.duel.clock+Gate.REENTRY_S
	gate._pass(was,foot)
	c.note("followed",foot)
	q.clear()
	return foot
