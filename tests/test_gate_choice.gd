extends "res://tests/duel_a_kit.gd"
## Same paid shot and defender in each comparison. Only the order on
## the wand, the cover behind the dummy or its response changes.
const Kit := preload("res://tests/duel_c_kit.gd")
const Route := preload("res://tests/spell_route.gd")
const Guide := preload("res://tests/test_school_picker.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Gate := preload("res://scripts/duel/gate_beast.gd")
const FRONT := Vector3.BACK # Positive Z, from the dummy towards the caster.


func _cover(c: Courtyard, at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(3.6, 2.8, 0.12)
	collision.shape = slab
	wall.add_child(collision)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	c.add_child(wall)
	wall.global_position = Vector3(at.x, 1.4, at.z - 1.05)
	return wall


func _face(m: DuelMatch, direction: Vector3) -> void:
	var yaw := atan2(direction.x, direction.z)
	m.wizard(1).face_yaw = yaw
	m.cams[1].yaw = yaw


func _aim(c: Courtyard, target: Vector3) -> void:
	# Converge the over-the-shoulder camera. The normal click chooses
	# the surface under its crosshair. Never inject a lock or a target.
	var cam := c.magister
	for i in 7:
		var delta := target - cam.global_position
		cam.yaw = atan2(delta.x, delta.z)
		cam.pitch = atan2(delta.y, Vector2(delta.x, delta.z).length())
		cam.place(0.0)


func _cast(m: DuelMatch, w: Route.Witness, order: Array, row: Dictionary) -> CastEvent:
	var ids := ["claws", "two_bars"] if order[0] == "beasts" else ["two_bars", "claws"]
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(ids[-1])
	var path := pen.draw({"symbols":ids, "ending":"bolt", "noise":0.0, "size":0.23,
		"speed":1.2, "comma_s":0.55, "events":true, "hz":120, "screen":get_viewport().get_visible_rect().size})
	var c := m.court
	var ci := c.caster
	w.watch(m)
	_aim(c, w.foe.torso.global_position)
	await draw(c, path, ci.wand_hand())
	if not t.check(ci.charged() and w.strokes.size() == 1 and w.refused.is_empty(), "one charged stroke"):
		return null
	var ev := c.casting.charge.ev as CastEvent
	await frames(15)
	var target := w.foe.torso.global_position
	row.range_m = snappedf(target.distance_to(m.wizard(0).f.torso.global_position), 0.001)
	_aim(c, target)
	await tap(c, ci.wand_hand())
	if not t.check(ev != null and ev.stroke == w.strokes[0] and w.casts == [ev] and w.releases == [ev] \
			and not ev.auto_fired and ev.fired_at > ev.charged_at and ev.charged_at >= 0.0, "one aimed release"):
		return null
	row.mana = ev.mana_before - ev.mana_after
	t.check(row.mana > 0.0 and is_equal_approx(row.mana, ev.spec.mana_cost) and ev.blood_debt == 0.0, "full cost paid")
	t.check(ev.slot == 0 and ev.caster == m.wizard(0) and ev.lock_point.distance_to(target) < 0.5, "aim at the same body")
	t.eq([ev.spec.subject, ev.spec.payload], order, "ordered schools")
	if not t.check(Gate.matches(ev) and ev.result.glyphs.size() == 2 and w.ticket == "beast_ticket" \
			and w.launch_serial == w.serial_before + 1 and w.launch_serial == w.lab.serial \
			and w.effects.is_empty() and is_instance_valid(w.lab.beast), "one clean paid gate spell"):
		return null
	t.eq([ev.result.glyphs[0].symbol, ev.result.glyphs[1].symbol], ids, "actual recognized symbols")
	return ev


func _trial(m: DuelMatch, order: Array, wall: bool, guard: String, row: Dictionary) -> void:
	var ci := m.court.caster
	ci.human = false
	ci.frame_clock = true
	m.court.magister.frame_clock = true
	if not t.check(await Kit.fight(self, m), "live School Lab"):
		return
	var foe := m.wizard(1).f
	foe.teleport(Vector3(6.0, 0.0, -1.0), true)
	_face(m, FRONT)
	await Kit.steps(self, 48)
	var cover := _cover(m.court, foe.torso.global_position) if wall else null
	await Kit.steps(self, 4)
	var pane := DuelWard.of(m.wizard(1))
	var defender: CasterInput = m.inputs[1]
	var w := Route.Witness.new()
	var hits := []
	m.court.hits.landed.connect(func(_ev, f, _part, _res): hits.append(f.slot))
	var ev := await _cast(m, w, order, row)
	if ev == null:
		return
	var b := w.lab.beast
	var gullet: bool = order[0] == "beasts"
	var denied := wall and not gullet
	var defended := (gullet and guard == "front") or (not gullet and guard == "turned")
	m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, info: Dictionary):
		if piece == w.lab.last_body and piece.cast == w.launch_serial and info.first:
			row.ward_up = pane.up)
	t.check(b.source == m.wizard(0).f and b.foe == foe and b.gullet == gullet, "right owner, target and order")
	t.check(w.lab._clear(ev.tip, b.mark) and pane.facing().dot(FRONT) > 0.98, "open front, same starting direction")
	# Identify the actual obstruction along the chosen exit. A wall on
	# the incoming lane or an arbitrary failed summon earns no credit.
	var origin := foe.torso.global_position if gullet else b.mark
	var ray := PhysicsRayQueryParameters3D.create(origin, b.gate, Gate.WALL)
	var obstruction := m.court.get_world_3d().direct_space_state.intersect_ray(ray)
	t.check(obstruction.get("collider") == cover and obstruction.is_empty() != wall, "only the test wall blocks the exit")
	t.check(b.exit_live != wall and b.stage == ("" if denied else ("run" if gullet else "warn")), "expected telegraph")
	row.exit_open = b.exit_live
	await Kit.steps(self, 24)
	t.check(w.lab.last_body == null and hits.is_empty(), "no damage during the warning")
	if guard != "none":
		if guard == "turned":
			_face(m, -b.forward) # turn only once the exit is locked
		defender.press(1 - defender.wand_hand())
	await Kit.steps(self, 4)
	t.eq(pane.up, guard != "none", "actual Ward input")
	var hp := pane.hp
	# Observe the entire lifetime, including any second jump. Keep the
	# first contact even if the actor retires the bite on that same tick.
	var ticks := ceili(float(b.cfg.time_s) * Engine.physics_ticks_per_second)
	for i in ticks:
		await Kit.steps(self, 1)
		w.observe_spawn()
	if guard != "none":
		defender.unpress(1 - defender.wand_hand())
	var blows := []
	for blow: Dictionary in m.court.solid.blows:
		if blow.cast == w.launch_serial:
			blows.append(blow)
	var p := w.trial_body
	var contact: Dictionary = w.contacts.get(p, {}) if p != null else {}
	row.result = b.last.result
	row.via = b.last.via
	row.attempts = b.attempts
	row.hits = hits.size()
	row.ward_cost = snappedf(hp - pane.hp, 0.01)
	row.spawn_ticks = w.spawn_ticks
	row.contact_ticks = contact.get("travel_ticks", -1)
	row.part = contact.get("part", "")
	row.applied_ns = snappedf(float(blows[0].J), 0.001) if blows.size() == 1 else 0.0
	t.check(b.stage.is_empty() and b.last.returned == 0 and w.casts == [ev] and w.releases == [ev], "one completed cast")
	if denied:
		t.check(b.last.result == "wall" and b.attempts == 0 and p == null and w.contacts.is_empty(), "wall denied the gate before a bite")
	else:
		if not t.check(p != null and w.owns_body(ev, p) and p.caster == ev.caster.f and p.school == "beasts" and p.form == "bolt" \
				and p.has_meta(&"school_trial") and b.attempts == 1 and not contact.is_empty(), "one actual bite reached a surface"):
			return
		t.eq(row.get("ward_up"), guard != "none", "Ward state at the instant of contact")
		row.side_cos = snappedf(b.mark.direction_to(b.launch).slide(Vector3.UP).normalized().dot(FRONT), 0.001)
		t.check(row.side_cos > 0.7 if gullet else row.side_cos < -0.7, "physical approach from the intended side")
		t.check(w.spawn_ticks > 24 and row.contact_ticks >= w.spawn_ticks and p.p0 <= float(b.last.budget) + 0.001,
			"delayed sweep inside the original momentum budget")
	if denied or defended:
		t.check(hits.is_empty() and blows.is_empty() and w.reactions.is_empty() and b.last.via == "", "no leaked hit")
		if defended:
			t.check(b.last.result == "ward" and contact.ward and p.ward_f == foe.get_instance_id() \
				and pane.strikes.size() == 1 and pane.strikes[0].school == "beasts" and row.ward_cost > 0.0, "pane paid once")
		return
	t.check(b.last.result == "spent" and b.last.via == ("bite" if gullet else "flank"), "real bite resolved")
	t.check(hits == [1] and w.carrier_landed and contact.hit_target and not contact.ward and contact.impulse_ns > 0.0 \
			and blows.size() == 1 and blows[0].fighter == foe and blows[0].at == w.struck_at \
			and blows[0].school == "beasts" and blows[0].part == row.part and row.applied_ns > 0.0, "single physical blow on the intended body")
	t.check(pane.strikes.is_empty() and row.ward_cost == 0.0 and w.reactions == order, "ordered reaction, no Ward cost")


func _compare(wall: bool, guard: String) -> void:
	var rows := []
	for order: Array in [["beasts", "space"], ["space", "beasts"]]:
		var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
			"school_symbols":["claws", "two_bars"], "clear_lane":true, "arena":"courtyard",
			"foe":"dummy", "seed":7, "headless":true, "round_s":120.0, "final_test_at_s":110.0})
		var row := {"order":order, "wall":wall, "guard":guard}
		await _trial(m, order, wall, guard, row)
		await Kit.close(self, m)
		print("ORDAN_GATE_CHOICE ", JSON.stringify(row))
		if row.has("mana"):
			t.check(absf(row.range_m - 6.0) <= 0.75, "matched midrange")
			rows.append(row)
	if rows.size() == 2:
		t.check(absf(rows[0].range_m - rows[1].range_m) < 0.10, "same range for either order")
		t.check(is_equal_approx(rows[0].mana, rows[1].mana), "same mana cost for either order")


func test_open_back_allows_both_physical_bites() -> void:
	await _compare(false, "none")


func test_back_to_wall_denies_the_flank_but_not_the_forward_bite() -> void:
	await _compare(true, "none")


func test_front_ward_only_catches_the_forward_bite() -> void:
	await _compare(false, "front")


func test_turning_after_the_cue_reverses_the_ward_matchup() -> void:
	await _compare(false, "turned")
