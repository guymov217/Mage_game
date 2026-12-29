extends "res://tests/pair_robe_kit.gd"


func _hand_stance(f: Fighter, at: Vector3) -> void:
	# Move the planted feet along with the test body so they do not pull it
	# back toward its previous stance while the skeleton is aiming.
	var shift := at - foot_of(f)
	f.teleport(at,true)
	for pose: Variant in f.feet.values():
		if pose != null:
			for point: String in ["anchor","from","land"]:
				pose[point] += shift


func _hand_cover(m: DuelMatch, at: Vector3, axis: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var shell := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.8, 2.5, 0.08)
	shell.shape = box
	wall.add_child(shell)
	m.court.add_child(wall)
	wall.global_position = at + axis * 0.54 + UP * 1.2
	wall.look_at(wall.global_position + axis, UP)
	return wall


func _wrist_drawn(c: Node, palm: Vector3) -> bool:
	# The first two metacarpals straddle the world-space wrist.
	var cubes := []
	c.paint(cubes)
	var near_hand := 0
	for block: Array in cubes:
		if (block[0] as Vector3).distance_to(palm) < 0.038:
			near_hand += 1
	return near_hand >= 2


func _watch_hand(m: DuelMatch, c: Node, e: Dictionary, mode: String, mark: String) -> void:
	var w: Node3D = e.w
	var f := m.wizard(1).f
	var order: String = c.spec.subject + "+" + c.spec.payload
	var notes: Dictionary = c.told
	var given: Dictionary = c._given
	var before := float(given.get(f.get_instance_id(), 0.0))
	var budget: float = c.budget
	var blows := []
	var reactions := []
	c.body_affected.connect(func(body: Fighter):
		if body == f:
			reactions.append(body.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, part: VoxelPart, result: Dictionary):
		if body == f and h.caster_id == m.wizard(0).f.slot and h.get_meta(&"pair", "") == order:
			blows.append({"part":part, "at":h.point, "v":h.velocity, "J":h.momentum(),
				"accepted":not result.is_empty() and not result.get("blocked", false)}))
	if not t.check(await until(2 * HZ, func(): return is_instance_valid(w) and float(e.wind) > 0.0),
			mark + " starts a visible wind-up"):
		return
	var label := mark + " " + mode
	var axis: Vector3 = w.face
	var side := axis.cross(UP).normalized()
	var start: Vector3 = w.global_position
	var distance: float = c.flat_gap(f, start)
	var reach: float = c.cfg.swing_m
	var cocked: Vector3 = w.palm
	if not t.check(e.target == f and cocked.is_finite() and distance <= reach + 0.03 and distance > 0.8,
			label + " begins inside arm reach with a locked target"):
		return
	t.check(_wrist_drawn(c, cocked), label + " the raised hand is painted at the physics wrist")
	await Kit.steps(self, maxi(1, floori(float(c.cfg.telegraph_s) * HZ * 0.24)))
	t.check(blows.is_empty() and reactions.is_empty() and not notes.has(mark), label + " no damage on the tell")
	var wall: StaticBody3D
	if mode == "dodge":
		# The target stays within reach. The attack must not track its new bearing.
		_hand_stance(f,start.slide(UP) + (axis * 0.42 - side * 0.91).normalized() * distance)
	elif mode == "cover":
		wall = _hand_cover(m, start, axis)
	var progress := 0.0
	var shown := false
	var speed := 0.0
	var nearest := INF
	var ended := 0
	var palms: Array[Vector3] = [cocked]
	for _step in HZ:
		await Kit.steps(self, 1)
		if not is_instance_valid(w):
			break
		var palm: Vector3 = w.palm
		if palm.is_finite():
			palms.append(palm)
			progress = maxf(progress, cocked.distance_to(palm))
			if not shown and float(e.wind) > 0.0 and progress > 0.065:
				shown = _wrist_drawn(c, palm)
		if not blows.is_empty():
			speed = maxf(speed, f.torso.linear_velocity.dot(axis))
		if float(e.wind) <= 0.0:
			ended += 1
			if ended >= maxi(4, HZ / 12):
				break
	if not t.check(ended > 0 and shown and progress > 0.08, label + " the rendered hand follows a completed sweep"):
		return
	var spent := float(given.get(f.get_instance_id(), 0.0))
	if mode == "strike":
		if not t.check(blows.size() == 1 and reactions.size() == 1 and notes.get(mark) == f, label + " one paid contact"):
			return
		var hit: Dictionary = blows[0]
		for hand: Vector3 in palms:
			nearest = minf(nearest, hand.distance_to(hit.at))
		t.check(hit.accepted and is_instance_valid(hit.part) and hit.part.fighter == f and nearest < 0.42,
			label + " the hand reached the wounded limb")
		t.check(hit.J > 0.0 and hit.v.dot(axis) > 0.0 and speed > 0.15 and f.alive, label + " forward momentum reaches the body")
		t.check(spent > before and spent <= budget + 0.001, label + " the original cast pays once")
	else:
		var delta := (f.torso.global_position - start).slide(UP)
		t.check(delta.length() <= reach + 0.19 and delta.dot(axis) > 0.0, label + " still within the old proximity test")
		if mode == "dodge":
			t.check(delta.dot(side) < -0.58 and w.clear_to(f.torso.global_position), label + " lateral escape without cover")
		else:
			t.check(is_instance_valid(wall) and not w.clear_to(f.torso.global_position), label + " obstruction arrived after aiming")
		t.check(notes.has("miss") and not notes.has(mark) and blows.is_empty() and reactions.is_empty()
				and is_equal_approx(spent, before), label + " no phantom grip, damage or impulse")
	print("HURL HAND ", label, " travel ", progress, " contacts ", blows.size(), " budget delta ", spent - before)
