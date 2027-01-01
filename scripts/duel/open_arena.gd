extends RefCounted
## One clock, persistent world, fresh bodies. The server decides credit,
## distance and timing. A replica only restores lives from its snapshots.
var m: DuelMatch
var beasts: Node3D
var _last := {}
var _departed := {}


func _init(duel: DuelMatch) -> void:
	m = duel
	for values: Array in [m.life, m.return_at, m.protected_until]:
		values.resize(m.score.size())
		values.fill(0)


func begin() -> void:
	beasts = preload("res://scripts/duel/open_creatures.gd").new()
	beasts.name = "OpenCreatures"
	m.court.add_child(beasts)
	beasts.setup(m)
	for slot in m.score.size():
		m.wizard(slot).f.set_meta(&"open_match", m)
		var input: CasterInput = m.inputs[slot]
		input.stroke_started.connect(_drawing.bind(slot))


func _drawing(_hand: int, _point: Vector3, slot: int) -> void:
	if not m.opts.get("replica", false) and m.protected_until[slot] > 0.0:
		_clear_shield(slot)


func _clear_shield(slot: int) -> void:
	m.protected_until[slot] = 0.0
	m.wizard(slot).f.untouchable = false


func credit(victim: int, attacker: int) -> void:
	if m.phase != "fight" or m.opts.get("replica", false) or attacker == victim or attacker < 0 \
			or attacker >= m.score.size() or _departed.has(attacker) or m.is_out(victim) \
			or m.protected_until[victim] > m.clock:
		return
	_last[victim] = {"attacker": attacker, "time": m.clock}


func leave(slot: int) -> void:
	if slot < 0 or slot >= m.score.size() or m.opts.get("replica", false):
		return
	_departed[slot] = true
	m.return_at[slot] = 0.0
	_clear_shield(slot)
	_last.erase(slot)
	if not m.is_out(slot):
		m.court.rules._out(m.wizard(slot), "left")


func eliminated(w: Wizard, cause: String) -> void:
	if m.opts.get("replica", false) or m.decided:
		return
	var slot := w.slot
	_clear_shield(slot)
	var hit: Dictionary = _last.get(slot, {})
	_last.erase(slot)
	if cause == "left" or _departed.has(slot):
		_departed[slot] = true
		m.return_at[slot] = 0.0
		return
	m.return_at[slot] = m.clock + Tuning.f("open.respawn_s")
	if hit.is_empty() or _departed.has(hit.attacker) or m.clock - float(hit.time) > Tuning.f("open.credit_s") + 1e-6:
		return
	var points := Tuning.i("open.hands_points" if cause == "hands" else "open.ko_points")
	var attacker := int(hit.attacker)
	m.score[attacker] += points
	m._log("point", {"slot": attacker, "victim": slot, "points": points, "cause": cause})
	if m.score[attacker] >= Tuning.i("open.score_target"):
		_finish(attacker, "score")


func tick(dt: float) -> void:
	if m.opts.get("replica", false) or m.decided or m.court.rules.over:
		return
	if m.clock >= m.round_s() - 1e-6:
		var leader := -1
		var high := -1
		for i in m.score.size():
			if _departed.has(i):
				continue
			if m.score[i] > high:
				high = m.score[i]
				leader = i
			elif m.score[i] == high:
				leader = -1
		_finish(leader, "time" if leader >= 0 else "draw")
		return
	beasts.advance(dt)
	for i in m.score.size():
		if m.protected_until[i] > 0.0 and m.clock >= m.protected_until[i] - 1e-6:
			_clear_shield(i)
		if m.return_at[i] > 0.0 and m.clock >= m.return_at[i] - 1e-6:
			var at := _destination(i)
			if at.is_finite():
				m.respawn(i, at, atan2(-at.x, -at.z))


func _finish(winner: int, cause: String) -> void:
	var rules := m.court.rules
	rules.over = true
	rules.cause = cause
	rules.winner_slot = winner
	m.return_at.fill(0.0)
	rules.round_over.emit(winner, -1, cause)


## Score the closest live opponent horizontally. Prefer the home gate
## when it meets the separation target. If every gate is contested,
## maximize distance on solid ground, including reserve locations.
func _destination(slot: int) -> Vector3:
	var positions := PackedVector2Array()
	for i in m.score.size():
		if i != slot and not m.is_out(i):
			var p := m.wizard(i).f.torso.global_position
			positions.append(Vector2(p.x, p.z))
	var best := Vector3.INF
	var farthest := pow(2.0 * Tuning.f("open.return_margin_m"), 2)
	var wanted := pow(Tuning.f("open.return_m"), 2)
	var points := m.court.return_points()
	for i in points.size():
		var point: Vector3 = points[(i + slot) % points.size()]
		var pos := Vector2(point.x, point.z)
		var nearest := INF
		for rival in positions:
			nearest = minf(nearest, pos.distance_squared_to(rival))
		if nearest <= farthest or not beasts.clear_of_creatures(point) or not m.court.safe_return(point):
			continue
		best = point
		farthest = nearest
		if nearest >= wanted:
			break
	return best


func restore(slot: int, at: Vector3, yaw: float) -> void:
	var court := m.court
	var old := m.wizard(slot)
	var ci: CasterInput = m.inputs[slot]
	var cs: Caster = m.casters[slot]
	var cam: MagisterCam = m.cams[slot]
	var old_ward := DuelWard.of(old)
	var old_dash := DuelDodge.of(old)
	# The seat, its network callbacks, camera, book, music and HUD persist.
	# Remove the old physics participants before the new skeleton appears.
	m._stop_slot(slot)
	if is_instance_valid(Combat.current):
		Combat.current.fighters.erase(old.f)
	old_ward.seal(true)
	ci.ward_button.disconnect(old_ward.press)
	ci.jump_pressed.disconnect(old_ward._on_jump)
	ci.dodge_pressed.disconnect(old_dash.dodge)
	ci.jump_pressed.disconnect(old_dash._on_jump)
	for node: Node in [old_ward, old_dash, old]:
		court.remove_child(node)
		node.queue_free()
	var target := at + Vector3(sin(yaw), 0, cos(yaw))
	var fresh := court.spawn_wizard(slot, at, target, m.opts.get("room_looks", []))
	fresh.f.set_meta(&"open_match", m)
	court.wizards[slot] = fresh
	(court.get_node("DuelSpells") as DuelSpells).rebind_owner(old, fresh)
	court.rules.replace_wizard(old, fresh)
	if is_instance_valid(m._music):
		m._music.watch(fresh.f)
	m.life[slot] += 1
	m.return_at[slot] = 0.0
	m.protected_until[slot] = m.clock + Tuning.f("open.protection_s")
	fresh.f.untouchable = true
	_last.erase(slot)
	m.last_contacts.erase(slot)
	cam.reset_life(fresh)
	ci.reset_life(fresh)
	cs.reset_life(fresh)
	DuelWard.attach(fresh, ci, cs.pool)
	DuelDodge.attach(fresh, ci)
	DuelMatch.HatHand.attach(fresh, ci)
	DuelMatch.Book.attach(fresh, ci, m.opts.get("replica", false))
	if m.opts.training and slot > 0:
		var retired := m.training_bots[slot - 1]
		court.remove_child(retired)
		retired.queue_free()
		m.training_bots[slot - 1] = DuelBot.drive(court, cs, retired.tier, hash([m.opts.seed, slot, m.life[slot]]))
	if slot == int(m.opts.get("local_slot", 0)) and not m.opts.get("dedicated", false):
		cam.current = true
	m._log("respawn", {"slot": slot, "life": m.life[slot], "at": at})
	m.respawned.emit(slot)
