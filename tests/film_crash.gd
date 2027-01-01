extends "res://tests/film_furniture.gd"
## Films of what a crash leaves on a man (CrashWounds). Not a suite.
##   -- --probe film_crash film      ORDAN_FILM_ONLY=wall,study,...   ORDAN_GORE=reduced (the setting that draws plain insides)
## Each scene: him from near before it; the throw from the side, limp and big in the picture; and, once he stands, the marks
## from near. The spell is drawn by hand, the part he is taken by is aimed at, the rest is the game's.
## name, arena, the thrower's place, the rival's, by what part, how he stands (turned from facing the thrower, degrees), the
## bystander's place, field of view, how high over the thing the thrower looks, the thing (the furniture nearest him, or a spot).
const CRASHES := [
	["wall", "courtyard", [5.6, -4.4], [7.9, -4.8], "torso", 0.0, [8.0, -7.3], 46.0, 1.0, [9.9, -4.9]],
	["face", "courtyard", [5.6, -4.4], [7.9, -4.8], "torso", 180.0, [8.0, -7.3], 46.0, 1.0, [9.9, -4.9]],
	["study", "courtyard", [3.3, 2.5], [5.7, 2.0], "head", 0.0, [6.4, 4.7], 48.0, 1.2, null],
	["tea", "courtyard", [3.6, -2.4], [5.6, -2.0], "shinL", 0.0, [6.4, -4.8], 48.0, 1.2, null],
]


func _film() -> void:
	if OS.get_environment("ORDAN_GORE") == "reduced":
		var set_: Dictionary = (Save.get_value("settings", {}) as Dictionary).duplicate()
		set_.gore = "reduced"
		Save.set_value("settings", set_)
		print("FILM gore ", Anatomy.gore())
	Tuning.entry("party.first_s").value = 80.0
	for row: Array in (JSON.parse_string(OS.get_environment("ORDAN_FILM_CRASH")) if OS.has_environment("ORDAN_FILM_CRASH") else CRASHES):
		if _scene(row[0]):
			var m := await _court(row[1], 2)
			note.text = ""
			await _crash(m, row)
			await Kit.close(self, m)
	get_tree().quit()


func _crash(m: DuelMatch, row: Array) -> void:
	var flat := func(a: Array) -> Vector3: return Vector3(a[0], 0, a[1])
	var ci: CasterInput = m.inputs[0]
	var f := m.wizard(1).f
	var part: VoxelPart = f.by_name[row[4]]
	var him: Vector3 = flat.call(row[3])
	var goal := Vector3.INF
	if row[9] != null:
		goal = flat.call(row[9])
	else:
		for b: Breakable in Breakable.all:
			if b.is_in_group(&"party_furniture") and m.court.is_ancestor_of(b) and b.position.distance_to(him) < goal.distance_to(him):
				goal = b.position
	_stand(m, 0, flat.call(row[2]), him)
	_stand(m, 1, him, flat.call(row[2]))
	m.cams[1].yaw += deg_to_rad(float(row[5]))
	await Kit.steps(self, 90)
	var way := (goal - him).slide(Vector3.UP).normalized()
	var back := way
	# Before: the side of him that will meet it, whole.
	var chest := f.torso.global_position
	_shot(chest + (back * 1.75 + back.cross(Vector3.UP) * 0.7) + Vector3.UP * 0.4, chest + Vector3.UP * 0.12, 46.0)
	_roll(true)
	await Kit.steps(self, 150)
	_roll(false)
	var cam: MagisterCam = ci.cam
	await _gaze(cam, func(): return f.torso.global_position, 20)
	m.casters[0].pool.mana = Tuning.f("mana.max")
	await _draw_c(ci)
	await Kit.steps(self, 12)
	_shot((flat.call(row[6]) as Vector3) + Vector3.UP * 1.45, him.lerp(goal, 0.45) + Vector3.UP * 1.05, row[7], f, 0.0)
	_roll(true)
	await _gaze(cam, func(): return Grip.aim(part), 26)
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	var knock: Knockback = m.court.knock
	for k in 120:
		await Kit.steps(self, 1)
		if not knock.grips.is_empty():
			break
	print("FILM grip frame ", frame, " ", knock.grips.size())
	await _gaze(cam, func(): return goal + Vector3.UP * float(row[8]), 28)
	var hit := -1
	for k in 700:
		await Kit.steps(self, 1)
		cam_to = cam_to.lerp(f.torso.global_position + Vector3.UP * 0.1, 0.05)
		if hit < 0 and not knock.crash.log.is_empty():
			hit = k
			print("FILM crash frame ", frame)
		if hit >= 0 and k - hit > 24:   # (he who stands by steps up)
			var off := (cam_at - f.torso.global_position).slide(Vector3.UP)
			if off.length() > 1.9:
				cam_at -= off.normalized() * minf(off.length() - 1.9, 1.5 / 120.0)
		if hit >= 0 and k - hit > 60 and f.state == "stand":
			break
	print("FILM wounds ", knock.crash.log.map(func(w): return [w.part, w.kind, snappedf(w.speed, 0.01), snappedf(w.J, 0.1), w.took, w.opened]), " state ", f.state, " alive ", f.alive)
	await Kit.steps(self, 40)
	_roll(false)
	# And after: he stands there with it. The two hardest wounds from near, one after the other.
	var log_ := knock.crash.log.duplicate()
	var show_ := func(w: Dictionary) -> int: return w.took + (0 if String(w.part).begins_with("shin") else 60)
	log_.sort_custom(func(a, b): return show_.call(a) > show_.call(b))
	for w: Dictionary in log_.slice(0, 2):
		var p: VoxelPart = f.by_name[w.part]
		var from := _clear(f, p.global_transform * (w.on as Vector3), p, way)
		_shot(from, p.global_transform * (w.on as Vector3), 34.0 if p == f.head else 42.0)
		await Kit.steps(self, 10)
		_roll(true)
		for k in 170:
			await Kit.steps(self, 1)
			cam_to = p.global_transform * (w.on as Vector3)
		_roll(false)
	print("FILM end ", f.state, " alive ", f.alive)


## A place near the wound from which nothing stands before it: straight out from it if it can be, else further round.
func _clear(f: Fighter, at: Vector3, p: VoxelPart, way: Vector3) -> Vector3:
	var out_ := (at - f.torso.global_position).slide(Vector3.UP) if p != f.head else (at - p.global_position).slide(Vector3.UP)
	out_ = out_.normalized() if out_.length() > 0.03 else -way
	for turn: float in [20.0, -20.0, 45.0, -45.0, 70.0, -70.0, 100.0, -100.0]:
		for far: float in [1.5, 1.2]:
			var to := at + out_.rotated(Vector3.UP, deg_to_rad(turn)) * far + Vector3.UP * (0.25 if at.y > 0.7 else 0.55)
			var ask := PhysicsRayQueryParameters3D.create(at + (to - at).normalized() * 0.06, to, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY)
			var ball := PhysicsShapeQueryParameters3D.new()
			ball.shape = SphereShape3D.new()
			(ball.shape as SphereShape3D).radius = 0.25
			ball.transform.origin = to
			ball.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
			var space := f.get_world_3d().direct_space_state
			if space.intersect_ray(ask).is_empty() and space.intersect_shape(ball, 1).is_empty():
				return to
	return at + out_ * 1.2 + Vector3.UP * 0.6
