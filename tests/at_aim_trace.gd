extends "res://tests/duel_bot_batch.gd"
## Diagnostic only. Keep the ordinary runner, real controllers, physics, actors and receipt counters.
const TraceActor := preload("res://scripts/duel/pairs/pair_cast.gd")
const TRACK := ["space+size","illusion+size"]


func _enter_tree() -> void:
	get_tree().node_added.connect(_at_added)


func _at_added(n: Node) -> void:
	if not n is TraceActor:
		return
	var c := n as TraceActor
	if c.spec == null or c.spec.subject+"+"+c.spec.payload not in TRACK or not is_instance_valid(c.duel):
		return
	if not c.home.is_connected(&"said", _at_said):
		c.home.connect(&"said", _at_said)
	if not c.court.hits.landed.is_connected(_at_hit):
		c.court.hits.landed.connect(_at_hit)
	c.body_affected.connect(_at_body.bind(c))
	c.tree_exiting.connect(_at_exit.bind(c))
	_at_trace(c, "release")


func _at_body(f: Fighter, c: Node) -> void:
	_at_trace(c, "body", {"receiver":f.slot})


func _at_said(c: Node, what: String) -> void:
	if c.spec.subject+"+"+c.spec.payload in TRACK:
		_at_trace(c, what)


func _at_hit(h: HitEvent, f: Fighter, part: VoxelPart, result: Dictionary) -> void:
	var id := String(h.get_meta(&"pair", ""))
	if id not in TRACK:
		return
	print("AT_HIT ",JSON.stringify({"pair":id,"shooter":h.caster_id,"receiver":f.slot,
			"part":String(part.part_name),"damage":result.get("dmg",0.0),"momentum":h.momentum(),
			"blocked":result.get("blocked",false),"tick":Engine.get_physics_frames()}))


func _at_exit(c: Node) -> void:
	if is_instance_valid(c):
		_at_trace(c, "end", {"events":c.told.keys()})


func _at_trace(c: Node, what: String, extra := {}) -> void:
	if not is_instance_valid(c.source) or not is_instance_valid(c.duel) or not is_instance_valid(c.court):
		return
	var slot := int(c.source.slot)
	if slot not in [0,1]:
		return
	var id := String(c.spec.subject)+"+"+String(c.spec.payload)
	var row := {"event":what,"pair":id,"serial":c.cast_id,"form":c.spec.form,"shooter":slot,
			"court_seed":c.court.build_seed,"age":c.age,"tick":Engine.get_physics_frames()}
	row.merge(extra)
	var rival: Wizard = c.duel.wizard(1-slot)
	if is_instance_valid(rival) and is_instance_valid(rival.f) and is_instance_valid(rival.f.torso):
		var f: Fighter = rival.f
		var pos := f.torso.global_position
		var pos2 := pos.slide(Vector3.UP)
		row["dodging"] = DuelDodge.passing(f)
		row["blocked"] = c.blocked.has(f.get_instance_id())
		row["struck"] = c.struck.has(f.get_instance_id())
		row["speed"] = f.torso.linear_velocity.slide(Vector3.UP).length()
		row["range"] = pos.distance_to(c.ev.tip)
		row["lock_gap"] = pos2.distance_to((c.ev.lock_point as Vector3).slide(Vector3.UP))
		row["lock_y"] = c.ev.lock_point.y
		var v: Variant = c.told.get(what)
		if v is Vector3:
			row["event_gap"] = pos2.distance_to((v as Vector3).slide(Vector3.UP))
		if id=="space+size" and what in ["marker","opened","blocked_exit","ward","scaled_lane"]:
			var samples := []
			for q: Dictionary in c.marks+c.fields:
				if not q.has("exit"):
					continue
				var origin: Vector3 = q.at
				var mouth: Vector3 = q.exit
				samples.append({"entrance_gap":pos2.distance_to(origin.slide(Vector3.UP)),"reach":q.r,
						"exit_gap":pos2.distance_to(mouth.slide(Vector3.UP)),"exit_reach":q.get("radius",0.0),
						"due":q.due,"passes":q.gate.passes})
			row["gates"] = samples
	print("AT_PATH ",JSON.stringify(row))
