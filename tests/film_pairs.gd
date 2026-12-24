extends "res://tests/pair_kit.gd"
## Films of the unique pairs (main.gd -- --probe film_pairs; PAIR=wildfire). Not in the gate. The offline School Lab, the
## player's own camera, every spell drawn, paid and fired, and a foe who keeps walking.
const SHOTS := {
	"wildfire": {"arena": "library", "casts": [
		[["Y", "M"], "bolt", "foe", 3.0], [["M", "Y"], "bolt", "wood", 2.7], [["Y", "M"], "wall", "ahead", 0.3], [["wave"], "bolt", "hedge", 5.0]]},
	"rootline": {"arena": "library", "casts": [[["Y"], "tether", "lead", 3.6], [["Y"], "tether", "lead", 0.9, "burn"], [["M", "Y"], "bolt", "cord", 3.2]]},
	"lifeline": {"arena": "library", "casts": [[["heart", "C"], "bolt", "lead", 3.0], [["heart", "C"], "bolt", "lead", 2.2, "bolt_away"], [["heart", "C"], "imbue", "table", 2.4], [["heart", "C"], "raise", "near", 3.4]]},
	"bonesetter": {"arena": "library", "hurt": true, "casts": [[["C", "heart"], "bolt", "lead", 2.4], [["C", "heart"], "imbue", "ahead", 2.6], [["C", "heart"], "wall", "near", 3.0], [["C", "heart"], "beam", "lead", 2.4]]},
	"prism": {"arena": "library", "casts": [[["plus", "triangle"], "bolt", "now", 2.2], [["plus", "triangle"], "wall", "ahead", 2.6], [["plus", "triangle"], "bolt", "gem", 2.0], [["plus", "triangle"], "raise", "ahead", 3.6]]},
	"snowblind": {"arena": "library", "casts": [[["triangle", "plus"], "bolt", "head", 3.4], [["triangle", "plus"], "wall", "ahead", 3.0], [["triangle", "plus"], "imbue", "ahead", 2.0]]},
	"brand": {"arena": "library", "casts": [[["horseshoe", "M"], "bolt", "lead", 3.4], [["horseshoe", "M"], "wall", "ahead", 2.6], [["horseshoe", "M"], "raise", "near", 5.0]]},
	"splinter": {"arena": "library", "casts": [[["three_arcs", "triangle"], "bolt", "now", 2.6], [["three_arcs", "triangle"], "wall", "ahead", 2.0], [["three_arcs", "triangle"], "bolt", "now", 2.4], [["three_arcs", "triangle"], "raise", "near", 4.6]]},
	"wildfire_forms": {"arena": "library", "casts": [
		[["Y", "M"], "rune", "near", 2.6], [["Y", "M"], "burst", "foe", 2.4], [["Y", "M"], "nova", "ahead", 2.4], [["Y", "M"], "beam", "foe", 2.8],
		[["M", "Y"], "nova", "ahead", 2.2], [["M", "Y"], "wall", "ahead", 2.8], [["M", "Y"], "raise", "near", 3.0], [["Y", "M"], "raise", "near", 3.6]]},
}
var m: DuelMatch
var clock := 0
var pace := 1.0
var stills := OS.get_environment("STILLS")     # a folder: only these moments are drawn (seconds after the release), as PNG
var _due: Array = []
var _since := -1.0
var _frame := 0
var _shot := 0


func _ready() -> void:
	t = self
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.6
	get_viewport().disable_3d = true     # (the court is built and the bow made unseen: a film starts at the cast)
	_run.call_deferred()


func check(ok: bool, what: String) -> bool:
	print("FILM ", "ok " if ok else "BAD ", what)
	return ok


## The kit draws one sample row a rendered frame. A film renders 30 of them a second, so this one keeps the physics clock.
func draw(c: Courtyard, st: Stroke, h := R) -> void:
	var ci := c.caster
	ci.press(h)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while fr / 120.0 < end_t or i < st.size():
		fr += 1
		while i < st.size() and st.times[i] <= fr / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(h)
	await get_tree().physics_frame


func _physics_process(_dt: float) -> void:
	if not is_instance_valid(m) or m.phase != "fight" or m.court.wizards.size() < 2:
		return
	clock += 1
	var foe := m.wizard(1)
	if is_instance_valid(foe) and is_instance_valid(foe.f) and foe.f.alive:
		# He paces across the lane and looks at whoever casts at him.
		var z := foe.f.torso.global_position.z
		if absf(z) > 1.7:
			pace = -signf(z)
		m.inputs[1].move_axis = Vector2(-pace * 0.85, 0.0)
		aim_at(m, m.wizard(0).f.torso.global_position, 1)


func _process(dt: float) -> void:
	_frame += 1
	if _frame % 20 == 0:
		print("FILM f ", _frame, " ms ", Time.get_ticks_msec(), " drawn ", Engine.get_frames_drawn())
	if get_tree().paused:
		var desk := get_tree().root.find_child("SchoolPicker", true, false)
		if desk != null:
			desk.close()
	if _since < 0.0 or stills == "":
		return
	_since += dt
	if not _due.is_empty() and _since >= float(_due[0]):
		var at := float(_due.pop_front())
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%02d_%03d.png" % [stills, OS.get_environment("PAIR") + OS.get_environment("CAST"), _shot, roundi(at * 100.0)])
		get_viewport().disable_3d = true


func _run() -> void:
	var id := OS.get_environment("PAIR")
	var shot: Dictionary = SHOTS[id]
	var casts: Array = shot.casts
	if OS.get_environment("CAST") != "":
		casts = Array(OS.get_environment("CAST").split(",")).map(func(i): return shot.casts[int(i)])
	m = await lab_match(casts[0][0], {"headless": false, "arena": String(shot.get("arena", "courtyard")) if OS.get_environment("ARENA") == "" else OS.get_environment("ARENA"), "round_s": 300.0, "final_test_at_s": 290.0})
	m.inputs[0].frame_clock = true
	for at: Vector3 in shot.get("wood", []):
		m.court.add_wood_screen(at, 0.5)
	if shot.get("hurt", false):
		var arm: VoxelPart = m.wizard(0).f.by_name["forearmL"]
		arm.fracture = 2
		arm.fractured = true
	await Kit.steps(self, 30)
	print("FILM from frame ", _frame)
	if stills == "":
		get_viewport().disable_3d = false
	for row: Array in casts:
		m.casters[0].pool.mana = Tuning.f("mana.max")
		var foe := m.wizard(1).f
		await _choose(row[0])
		aim_at(m, foe.torso.global_position)
		await draw(m.court, pair_stroke(m, row[0], row[1]), m.court.caster.wand_hand())
		if not check(m.court.caster.charged(), "%s %s drawn" % [row[0], row[1]]):
			continue
		await Kit.steps(self, 24)
		await _clear_shot(String(row[2]), foe)
		aim_at(m, _spot(String(row[2]), foe))
		if row[1] == "beam":
			m.court.caster.press(m.court.caster.wand_hand())
			await get_tree().physics_frame
		else:
			await tap(m.court, m.court.caster.wand_hand())
		_since = 0.0
		_shot += 1
		_due = Array(OS.get_environment("AT").split_floats(",")) if stills != "" else []
		var n := roundi(float(row[3]) * HZ)
		for i in n:
			if row.size() > 4 and row[4] == "bolt_away" and i in range(130, 150):
				# He bolts for the wall.
				for p: VoxelPart in foe.parts:
					if is_instance_valid(p) and not p.freeze:
						p.linear_velocity.x = maxf(p.linear_velocity.x, 6.0)
			if row[1] == "beam" and i < 200:
				aim_at(m, foe.torso.global_position)
			elif row[1] == "beam" and i == 200:
				m.court.caster.unpress(m.court.caster.wand_hand())
			await get_tree().physics_frame
		var c: Variant = null
		for x: Variant in pairs_of(m).casts if pairs_of(m) != null else []:
			if is_instance_valid(x):
				c = x
				var g: Variant = x.get("roots")
				print("FILM told ", x.name, " ", x.spec.form, " ", x.told.keys(), " nodes ", g.pos.size() if g != null else 0, " char ", Array(g.state).filter(func(q): return q >= 2).size() if g != null else 0)
		if OS.get_environment("DBG") != "" and is_instance_valid(c):
			var g: Variant = c.roots
			for i in g.pos.size():
				if g.state[i] != 0 or i % 10 == 0:
					print("N ", i, " s", g.state[i], " ", (g.pos[i] as Vector3).snapped(Vector3.ONE * 0.01), " links ", g.links[i], " lit ", snappedf(g.lit_at[i], 0.01), " born ", snappedf(g.born[i], 0.01), " front ", g.front.has(i))
			print("age ", g.age, " mps ", g.cfg.fire_mps, " front ", g.front.size())
	get_tree().quit()


## The lab reads the two chosen symbols. The film changes books between spells the way the desk does.
func _choose(symbols: Array) -> void:
	var desk: Variant = m.court.get_node_or_null("SchoolPicker")
	if desk == null or desk._choices == symbols:
		return
	desk._choices = symbols.duplicate()
	desk._apply()
	await Kit.steps(self, 4)


## A player does not shoot into a table. He waits a moment for the man to walk out from behind it.
func _clear_shot(where: String, foe: Fighter) -> void:
	if where not in ["head", "now", "lead"]:
		return
	for i in 110:
		var from: Vector3 = m.wizard(0).tip()
		var q := PhysicsRayQueryParameters3D.create(from, _spot(where, foe), VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
		q.hit_from_inside = true
		var side := from.direction_to(_spot(where, foe)).cross(UP) * 0.3
		var open := true
		for k in [-1.0, 1.0]:
			for y in [-0.25, 0.1]:
				q.from = from + side * k
				q.to = _spot(where, foe) + side * k + UP * y
				open = open and m.court.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		if open:
			return
		aim_at(m, _spot(where, foe))
		await Kit.steps(self, 1)


func _spot(where: String, foe: Fighter) -> Vector3:
	var a := m.wizard(0).f.torso.global_position
	var at := foe.torso.global_position
	match where:
		"foe":
			# A player leads a walking man.
			return at + (foe.torso.linear_velocity.slide(UP) * 1.1).limit_length(2.0)
		"gem": return Vector3(lerpf(a.x, at.x, 0.72), 1.05, at.z)
		"head": return at + UP * 0.25 + (foe.torso.linear_velocity.slide(UP) * 0.55).limit_length(1.2)
		"lead": return at + (foe.torso.linear_velocity.slide(UP) * 0.7).limit_length(1.3)
		"now": return at    # (light needs no lead)
		"wood": return Vector3(3.3, 0.7, -1.7)   # (the reading table)
		"table": return Vector3(-2.2, 0.0, -2.6)
		"hedge":
			for x: Variant in pairs_of(m).casts:
				if is_instance_valid(x) and x.spec.form == "wall":
					return x.posts[x.posts.size() / 2].foot + UP * 1.5
			return at
		"cord":
			var c: Variant = null
			for x in pairs_of(m).casts:
				if is_instance_valid(x) and x.spec.form == "tether" and x.base != null:
					c = x
			return c.base.at() if c != null else at
		"near": return Vector3(at.x - 1.0, 0.0, at.z)
		"ahead": return Vector3(lerpf(a.x, at.x, 0.72), 0.0, at.z)
	return at
