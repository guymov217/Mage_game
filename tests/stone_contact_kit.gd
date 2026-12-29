extends RefCounted

const Guard := preload("res://scripts/duel/pairs/ossuary_guard.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const UP := Vector3.UP


static func _drawn(c: Node, at: Vector3) -> bool:
	var blocks := []
	c.paint(blocks)
	for block: Array in blocks:
		if (block[0] as Vector3).distance_to(at) <= 0.055:
			return true
	return false


# Move the rig with the torso. Stale planted feet otherwise drag the
# test wizard straight back into a real fist during the wind-up.
static func place(f: Fighter, foot: Vector3) -> void:
	var shift := foot - f.torso.global_position.slide(UP)
	f.teleport(foot, true)
	for pose: Variant in f.feet.values():
		if pose != null:
			for key: String in ["anchor", "from", "land"]:
				pose[key] += shift


static func check_hand(s: Node, m: DuelMatch, c: Node, g: Guard, mark: String, mode: String, hz: int) -> void:
	var label := mark + " " + mode
	var f := m.wizard(1).f
	var budget: float = c.budget
	var given: Dictionary = c._given
	var before := float(given.get(f.get_instance_id(), 0.0))
	var notes: Dictionary = c.told
	var hits := []
	var effects := []
	var order: String = c.spec.subject + "+" + c.spec.payload
	c.body_affected.connect(func(body: Fighter):
		if body == f:
			effects.append(body.get_instance_id()))
	m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, res: Dictionary):
		if body == f and h.caster_id == m.wizard(0).f.slot and h.get_meta(&"pair", "") == order:
			hits.append({"part":p, "at":h.point, "v":h.velocity, "J":h.momentum(),
				"ok":not res.is_empty() and not res.get("blocked", false)}))
	if not s.t.check(await s.until(3 * hz, func(): return is_instance_valid(g) and g.wind > 0.0 and g.target == f),
			label + " committed to the actual rival"):
		return
	var axis := g.stone_axis
	var side := axis.cross(UP)
	var anchor := g.global_position
	var cocked := g.stone_palm
	var hand := [cocked]
	var goal := g._stone_finish
	s.t.check(cocked.is_finite() and _drawn(c, cocked), label + " painted at the physics wrist")
	await Kit.steps(s, maxi(1, floori(g.wind * hz * 0.25)))
	s.t.check(hits.is_empty() and effects.is_empty() and g.wind > 0.0, label + " no injury during the tell")
	if mode == "dodge":
		var foot := f.torso.global_position.slide(UP)
		if g.walks:
			foot = anchor + (axis * 0.76 - side * 0.65).normalized() * 1.54
		else:
			foot += side * 1.12
		place(f, foot)
		var delta := (f.torso.global_position - anchor).slide(UP)
		if g.walks:
			s.t.check(delta.length() < float(c.cfg.reach_m) * g.k and delta.angle_to(axis) < 0.76,
				"sidestep remains in the old strike cone")
		else:
			s.t.check(g.gap(f.torso.global_position) < float(c.cfg.fist_m), "lateral step stays close to the rampart")
	elif mode == "cover":
		var wall := StaticBody3D.new()
		wall.collision_layer = VoxelPart.LAYER_WORLD
		var shell := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.8, 2.7, 0.05)
		shell.shape = box
		wall.add_child(shell)
		m.court.add_child(wall)
		wall.global_position = anchor + axis * (0.84 if g.walks else 0.64) + UP * 1.35
		wall.look_at(wall.global_position + axis, UP)
	elif mode == "life":
		c.home.touch("life", "bolt", g.frame.global_position)
		s.t.check(g.wind == 0.0 and not g.stone_palm.is_finite() and c.bones.is_empty(), "Life removes the winding arms")
		await Kit.steps(s, hz / 2)
		s.t.check(hits.is_empty() and effects.is_empty() and not notes.has(mark) and c.claws.is_empty(), "no stale contact")
		return
	var travel := 0.0
	var painted := false
	var ended := 0
	for _i in hz:
		await Kit.steps(s, 1)
		if not is_instance_valid(g):
			break
		if g.stone_palm.is_finite():
			hand.append(g.stone_palm)
			travel = maxf(travel, cocked.distance_to(g.stone_palm))
			if not painted and travel > 0.06:
				painted = _drawn(c, g.stone_palm)
		if g.wind <= 0.0:
			ended += 1
			if ended >= maxi(4, hz / 12):
				break
	if not s.t.check(ended > 0 and painted and g._stone_finish == goal, label + " visible sweep toward a fixed point, travel %s painted %s ended %s locked %s" % [travel, painted, ended, g._stone_finish == goal]):
		return
	var spent := float(given.get(f.get_instance_id(), 0.0))
	if mode == "strike":
		if not s.t.check(hits.size() == 1 and effects.size() == 1 and notes.get(mark) == f, label + " one contact"):
			return
		var hit: Dictionary = hits[0]
		var nearest := INF
		for palm: Vector3 in hand:
			nearest = minf(nearest, palm.distance_to(hit.at))
		s.t.check(hit.ok and not g.stone_hit.is_empty() and g.stone_hit.part == hit.part and hit.part.fighter == f
				and nearest < 0.46, label + " the visible fist touched the wounded body part")
		s.t.check(hit.J > 0.0 and hit.v.dot(axis) > 0.0 and f.alive and spent > before and spent <= budget + 0.001,
			label + " forward momentum within the original budget")
	else:
		s.t.check(notes.has("miss") and not notes.has(mark) and hits.is_empty() and effects.is_empty()
				and is_equal_approx(spent, before), label + " no damage or force after a missed stroke")
		if mode == "cover":
			s.t.check(not g._clear(g.stone_socket, goal), "the late wall blocks the original path")
		else:
			s.t.check(g._clear(g.stone_socket, goal), "the target escaped without cover")
			if g.walks:
				var end_delta := (f.torso.global_position - anchor).slide(UP)
				s.t.check(end_delta.length() < float(c.cfg.reach_m) * g.k and end_delta.angle_to(axis) < 0.76
					and absf(end_delta.dot(side)) > 0.72, "escaped hand, still inside old cone at impact")
	print("STONE HAND ", label, " travel ", travel, " hits ", hits.size(), " impulse ", spent - before)
