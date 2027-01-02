extends "res://tests/film_furniture.gd"
## Pictures and the film of the wizard who truly grows (scripts/ordan/growing_wizard.gd). Not a suite.
##   -- --probe film_grow scout      (headless) what hangs low enough for a 2.9 m man to meet, in each social court
##   -- --probe film_grow drawing    what is meant, from real frames: ORDAN_FILM_OUT
##   -- --probe film_grow film       the film
const Growing := preload("res://scripts/ordan/growing_wizard.gd")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	if OS.has_environment("ORDAN_FILM_OUT"):
		out = OS.get_environment("ORDAN_FILM_OUT")
	only = OS.get_environment("ORDAN_FILM_ONLY")
	var args := OS.get_cmdline_user_args()
	stills = args.has("drawing")
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 1.0
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	Engine.max_physics_steps_per_frame = 8
	if args.has("scout"):
		_scout.call_deferred()
	elif stills:
		_drawing.call_deferred()
	else:
		_grow_film.call_deferred()


func _scout() -> void:
	for arena: String in ["courtyard", "bell_market", "graveyard", "alchemy_lab", "greenhouse", "lake"]:
		var m := await _court(arena, 4 if arena == "lake" else 2)
		var space: PhysicsDirectSpaceState3D = Match.dss(m.wizard(0).f.torso)
		var seen := {}
		for ix in range(-36, 37):
			for iz in range(-28, 29):
				var at := Vector3(ix * 0.3, 1.5, iz * 0.3)
				var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at - UP_ * 1.6, VoxelPart.LAYER_WORLD))
				if down.is_empty() or down.position.y > 0.2:
					continue
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + UP_ * 1.5, VoxelPart.LAYER_WORLD))
				if hit.is_empty():
					continue
				var n := "%s %s" % [hit.collider.name, hit.collider.get("model") if hit.collider is Breakable else hit.collider.get_class()]
				if not seen.has(n):
					seen[n] = [hit.position, hit.collider.get("hp"), 0]
				seen[n][2] += 1
		for n: String in seen:
			print("OVER ", arena, " ", n, " ", seen[n])
		print("FURN ", arena, " ", Breakable.all.filter(func(b): return is_instance_valid(b) and m.court.is_ancestor_of(b) and b.is_in_group("party_furniture")).map(func(b): return [b.name, b.model, b.global_position]))
		await Kit.close(self, m)
	get_tree().quit()


const UP_ := Vector3.UP


func _tick(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Real frames beside one another: a dwarf, himself, a giant, and the one great hand at rest, flat, closed and about to flick.
func _drawing() -> void:
	var m := await _court("courtyard")
	var b := m.wizard(1)
	for row: Array in [["1", 0.9, ""], ["2", 1.8, ""], ["3", 2.9, ""], ["4", 1.8, "rest"], ["5", 1.8, "slap"], ["6", 1.8, "fist"], ["7", 1.8, "flick_load"]]:
		if OS.get_environment("ONLY") != "" and not OS.get_environment("ONLY").contains(row[0]):
			continue
		_stand(m, 0, Vector3(4.2, 0, -3.0), Vector3(4.2, 0, 4.0))
		_stand(m, 1, Vector3(5.7, 0, -3.0), Vector3(5.7, 0, 4.0))
		await _tick(70)
		if absf(row[1] - 1.8) > 0.05:
			Growing.grow(b, row[1], {"by": self})
		if row[2] != "":
			Growing.hand(b, "L", 5.5, {"by": self})
			Growing.pose(b, "L", row[2])
		await _tick(150)
		if row[2] == "":
			_see(Vector3(5.2, 1.75, 4.2), Vector3(5.2, 1.62, -3.0), 32.0)
		else:
			_see(Vector3(6.0, 1.5, 1.2), Vector3(6.1, 1.25, -3.0), 34.0)
		get_viewport().disable_3d = false
		await _snap("grow_" + row[0])
		get_viewport().disable_3d = true
		Growing.let_go(b, self)
		Growing.hand_go(b, "L", self)
		await _tick(90)
		print("BACK ", b.f.grown, " ", b.f.growing)
	get_tree().quit()


func _gone(b: Variant) -> bool:
	return not is_instance_valid(b) or b.broken


func _apart(m: DuelMatch) -> float:
	return (m.wizard(0).f.torso.global_position - m.wizard(1).f.torso.global_position).slide(UP_).length()


func _say(what: String, m: DuelMatch) -> void:
	for s in 2:
		var f := m.wizard(s).f
		print("FILM ", what, " ", s, " ", f.state, " at ", f.torso.global_position.snappedf(0.01), " ", snappedf(Growing.metres(f), 0.01), " m ", f.growing.knocks.map(func(k): return [k.what, snappedf(k.J, 1.0), k.broke]) if f.growing != null else [])


func _look_at(m: DuelMatch, slot: int, at: Vector3) -> void:
	var d := at - m.wizard(slot).f.torso.global_position
	m.cams[slot].yaw = atan2(d.x, d.z)


func _grow_film() -> void:
	Tuning.entry("party.first_s").value = 80.0
	if _scene("dwarf"):     # (the other shoots at his chest; where his chest was the cabinet behind him is)
		var m := await _court()
		note.text = ""
		var at := Vector3(6.1, 0, 1.75)
		var from := Vector3(3.5, 0, 1.75)
		_stand(m, 0, at, from)
		_stand(m, 1, from, at)
		await _tick(90)
		_shot(Vector3(4.7, 1.15, 5.5), Vector3(5.2, 1.15, 1.7), 46.0, m.wizard(0).f, 0.5)
		_roll(true)
		await _tick(40)
		Growing.grow(m.wizard(0), 0.9, {"by": self, "s": 0.45})
		await _tick(50)
		var tip := m.wizard(1).tip()
		SpellPhysics.bolt({"school": "earth", "caster": m.wizard(1).f, "from": tip, "to": Vector3(7.6, 1.5, 1.85), "size": 2, "charge": 2.5, "J": 110.4, "speed": 15.0, "cast": 800300})
		await _tick(85)
		_say("small", m)
		for i in 210:       # (and up to him, as far as his belt)
			await _tick(1)
			_look_at(m, 0, m.wizard(1).f.torso.global_position)
			_look_at(m, 1, m.wizard(0).f.torso.global_position)
			m.cams[1].pitch = move_toward(m.cams[1].pitch, -0.5, 0.01)
			m.inputs[0].move_axis = Vector2(0, 1) if i > 15 and _apart(m) > 0.8 else Vector2.ZERO
		_say("before him", m)
		Growing.let_go(m.wizard(0), self)
		for i in 150:       # (and is himself again, into his face: the other starts back)
			await _tick(1)
			_look_at(m, 0, m.wizard(1).f.torso.global_position)
			_look_at(m, 1, m.wizard(0).f.torso.global_position)
			m.cams[1].pitch = move_toward(m.cams[1].pitch, 0.0, 0.02)
			m.inputs[1].move_axis = Vector2(0, -1) if i > 24 and _apart(m) < 1.7 else Vector2.ZERO
		m.inputs[1].move_axis = Vector2.ZERO
		_say("himself", m)
		_roll(false)
		print("FILM study ", Breakable.all.filter(func(b): return is_instance_valid(b) and m.court.is_ancestor_of(b) and b.is_in_group("party_furniture") and not b.broken).map(func(b): return b.name))
		await Kit.close(self, m)
	if _scene("roof"):
		var m := await _court("bell_market")
		var stall := _prop(m, "party_stall")
		# (The awning's edge is 1.64 m up: a man of 1.8 has no room there, his hat stood through it. A small one has.)
		var front := stall.global_basis.z.normalized()
		var at := stall.global_position * Vector3(1, 0, 1) + front * 0.52
		var side := front.cross(UP_)
		_stand(m, 1, at + front * 1.2, at + front * 4.0)
		_stand(m, 0, at + front * 2.4 - side * 1.3, at)
		await _tick(30)
		Growing.grow(m.wizard(1), 0.9, {"by": self, "s": 0.2})
		await _tick(60)
		_stand(m, 1, at, at + front * 4.0)
		await _tick(130)      # (till what the floor lost under him lies)
		get_viewport().disable_3d = false      # (and its crumbs, which fall only while they are drawn)
		await _tick(150)
		_say("under", m)
		_shot(at + front * 4.9 + side * 1.9 + UP_ * 1.4, at - side * 0.25 + UP_ * 1.5, 46.0)
		_roll(true)
		await _tick(55)
		Growing.grow(m.wizard(1), 2.9, {"by": self})
		for i in 280:       # (the other gives way before him, and looks up)
			await _tick(1)
			_look_at(m, 0, m.wizard(1).f.torso.global_position)
			m.cams[0].pitch = move_toward(m.cams[0].pitch, 0.4, 0.006)
			m.inputs[0].move_axis = Vector2(0, -1) if i > 70 and _apart(m) < 3.0 else Vector2.ZERO
		m.inputs[0].move_axis = Vector2.ZERO
		_say("giant", m)
		_roll(false)
		await Kit.close(self, m)
	if _scene("table"):
		var m := await _court()
		_shot(Vector3(4.5, 1.7, 1.7), Vector3(5.9, 1.6, -2.6), 60.0)     # (the cabinet beside the lens, not before it)
		follow = m.wizard(1).f
		follow_k = 0.4
		_stand(m, 1, Vector3(5.6, 0, -2.6), Vector3(3.6, 0, -2.7))
		if not OS.has_environment("PLAIN"):
			Growing.grow(m.wizard(1), 2.9, {"by": self})
		await _tick(100)
		await _throw(m, Vector3(3.4, 0, -2.9), Vector3(5.6, 0, -2.6), atan2(7.75 - 5.6, -1.95 + 2.6), 3.0, {}, "giant over the table")
		_say("thrown", m)
		await Kit.close(self, m)
	if _scene("hand"):      # (the palm toward us: the finger is seen drawn back behind the thumb; the tea is laid behind the other)
		var m := await _court()
		var a := m.wizard(0)
		var at := Vector3(5.9, 0, -2.4)
		_shot(Vector3(4.9, 1.75, 2.3), Vector3(3.6, 1.4, -2.4), 46.0)
		follow = m.wizard(1).f
		follow_k = 0.7
		_stand(m, 0, at - Vector3(2.35, 0, 0), at)
		_stand(m, 1, at, at - Vector3(2.35, 0, 0))
		await _tick(90)
		_roll(true)
		await _tick(20)
		Growing.hand(a, "L", 5.5, {"by": self})
		await _tick(60)
		for i in 110:       # (he comes to see what it is)
			m.inputs[1].move_axis = Vector2(0, 0.8) if absf(m.wizard(1).f.torso.global_position.x - a.f.torso.global_position.x) > 1.68 else Vector2.ZERO
			if i == 50:
				Growing.flick(a, "L")
			await _tick(1)
		m.inputs[1].move_axis = Vector2.ZERO
		await _tick(255)
		_say("flick", m)
		_roll(false)
		print("FILM tea ", Breakable.all.filter(func(b): return is_instance_valid(b) and m.court.is_ancestor_of(b) and b.is_in_group("party_furniture") and b.broken).map(func(b): return b.name), " of ", Breakable.all.filter(func(b): return is_instance_valid(b) and m.court.is_ancestor_of(b) and b.is_in_group("party_furniture")).map(func(b): return [b.name, b.global_position.snappedf(0.1)]))
		await Kit.close(self, m)
	get_tree().quit()
