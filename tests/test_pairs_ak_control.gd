extends "res://tests/mouth_kit.gd"
## Two live controllers, an announced position and a physical dodge.
## The escape must remain valid after invulnerability expires.
## No assignment to charge, aim point, damage, time or target position.


func test_flank_charge_survives_a_real_side_step() -> void:
	await _sidestep("flank_draught")


func test_knee_charge_survives_a_real_side_step() -> void:
	await _sidestep("kneecap")


func test_edge_charge_survives_a_real_side_step() -> void:
	await _sidestep("rear_edge")


func _order(id: String) -> String:
	return GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])


func _both_draw(m: DuelMatch, id: String) -> bool:
	var a: CasterInput = m.inputs[0]
	var b: CasterInput = m.inputs[1]
	# As in rival_casts, the rival is given the two symbols of its hand.
	# Leave the player's book wide. A single practised path drives both pens.
	m.casters[1].symbols = BOOK[id].duplicate()
	var st := pair_stroke(m, BOOK[id], "bolt")
	a.press(a.wand_hand())
	b.press(b.wand_hand())
	var p := 1
	var elapsed := 0
	while true:
		elapsed += 1
		var stamp := float(elapsed) / HZ
		while p < st.size() and st.times[p] <= stamp:
			var delta := st.points[p] - st.points[p - 1]
			a.look(delta)
			b.look(delta)
			p += 1
		await frames(1)
		if stamp >= maxf(st.released_at, st.times[-1]) and p == st.size():
			break
	a.unpress(a.wand_hand())
	b.unpress(b.wand_hand())
	await frames(1)
	await Kit.steps(self, 6)
	return t.check(a.charged() and b.charged(), id + " both real pens prepared a bolt")


func _fire_charged(m: DuelMatch, seat: int, id: String, paid: CastEvent) -> Node:
	var ci: CasterInput = m.inputs[seat]
	aim_at(m, m.wizard(1 - seat).f.torso.global_position, seat)
	ci.press(ci.wand_hand())
	await frames(2)
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 2)
	var c: Node = pairs_of(m).last
	if not t.check(_story_receipt(c, id, "bolt") and c.ev == paid and c.source == m.wizard(seat).f
			and c.ev.slot == seat and not paid.auto_fired, id + " this exact hand fired and paid once"):
		return null
	return c


func _sidestep(id: String) -> void:
	var m := await duel()
	await lane(m, 5.9, 5.0)
	await _trade(m, id)
	await Kit.close(self, m)


func _trade(m: DuelMatch, id: String) -> void:
	var f := m.wizard(0).f
	var foe := m.wizard(1).f
	var caster: Caster = m.casters[0]
	var rival: Caster = m.casters[1]
	var ci: CasterInput = m.inputs[0]
	var dodge := DuelDodge.of_fighter(f)
	var home := caster.events.size()
	var away := rival.events.size()
	var taken := gravity_hits(m, f, _order(id))
	var given := gravity_hits(m, foe, _order(id))
	if not await _both_draw(m, id):
		return
	var own: CastEvent = caster.charge.ev
	var theirs: CastEvent = rival.charge.ev
	var incoming := await _fire_charged(m, 1, id, theirs)
	if incoming == null:
		return
	var gate: Dictionary
	var span: float
	if id == "flank_draught":
		if not t.check(incoming.gates.size() == 1, id + " one announced side jet"):
			return
		gate = incoming.gates[0]
		span = float(gate.span)
	else:
		if not t.check(incoming.marks.size() == 1, id + " one announced strike"):
			return
		var mark: Dictionary = incoming.marks[0]
		gate = mark.gate
		span = float(mark.r)
	var at: Vector3 = gate.at
	var aperture: Vector3 = gate.exit
	var start := f.torso.global_position
	var notes: Dictionary = incoming.told
	var entries: Dictionary = incoming.struck
	var taps := []
	incoming.body_affected.connect(func(body: Fighter): taps.append(body.get_instance_id()))
	if not t.check((start - at).slide(UP).length() <= span and gate.passes == 0
			and notes.has("exit") and taken.is_empty() and is_instance_valid(dodge)
			and dodge.can_dash(), id + " real, reachable danger before the dodge"):
		return
	# Keep the courtyards' centre fountain out of the lateral lane.
	var count := dodge.dashes.size()
	var charges := dodge.charges
	ci.move_axis = Vector2(1.0 if ci.cam.flat_right().z >= 0.0 else -1.0, 0.0)
	ci.dodge()
	ci.move_axis = Vector2.ZERO
	if not t.check(dodge.dashes.size() == count + 1 and dodge.charges == charges - 1
			and DuelDodge.passing(f), id + " exactly one dodge began from player input"):
		return
	if not t.check(await until(HZ, func(): return int(gate.passes) == 1), id + " opening fired on time"):
		return
	var now := f.torso.global_position
	t.check((now - at).slide(UP).length() > span and (now - start).slide(UP).length() > 1.7
			and not DuelDodge.passing(f), id + " physically outside as the opening fires, protection expired")
	await Kit.steps(self, HZ / 4)
	if not t.check(caster.charge != null and caster.charge.ev == own and ci.charged()
			and taken.is_empty() and not notes.has("paid_off"), id + " held spell and no late pressure"):
		return
	var response := await _fire_charged(m, 0, id, own)
	if response == null:
		return
	var returned: Dictionary = response.told
	var replies := []
	response.body_affected.connect(func(body: Fighter): replies.append(body.get_instance_id()))
	await Kit.steps(self, HZ + HZ / 3)
	t.check(gate.at == at and gate.exit == aperture and gate.passes == 1 and taken.is_empty()
			and taps.is_empty() and not entries.has(f.get_instance_id()) and not notes.has("paid_off"),
			id + " the opening stayed put and never reacquired the moving wizard")
	t.check(replies == [foe.get_instance_id()] and returned.get("paid_off") == foe
			and given.size() == 1 and given[0].h.momentum() > 0.0,
			id + " the same paid bolt aimed back landed on the stationary rival")
	t.check(caster.events.size() == home + 1 and rival.events.size() == away + 1
			and caster.events.back() == own and rival.events.back() == theirs,
			id + " exactly one release per wizard, no free second spell")


func test_a_closed_lane_before_the_drawing_selects_blades_first() -> void:
	for id: String in ["rear_edge", "cover_pass"]:
		var m := await duel()
		await lane(m, 8.2, 5.0)
		var defender := m.wizard(1).f
		var events := gravity_hits(m, defender, _order(id))
		# The original blade test inserts a wall after firing.
		# Here the same solid also intercepts the crosshair at release.
		var wall := flue_cover(m.court, Vector3(2.56, 1.4, 5.0), Vector3(0.41, 2.8, 3.7))
		await Kit.steps(self, 4)
		var c := await cast_pair(m, BOOK[id], "bolt", defender.torso.global_position)
		if t.check(_story_receipt(c, id, "bolt"), id + " a paid Bolt at the existing wall"):
			var face: Vector3 = c.ev.lock_point
			var edge := wall.global_position.x - 0.205
			var notes: Dictionary = c.told
			var taps := []
			c.body_affected.connect(func(body: Fighter): taps.append(body.get_instance_id()))
			t.check(absf(face.x - edge) < 0.036 and face.y < 2.8 and face.y > 0.0
					and defender.torso.global_position.x > edge + 1.42, id + " lock on near face, enemy behind it")
			await Kit.steps(self, 2 * HZ)
			if id == "cover_pass":
				if t.check(events.size() == 1 and notes.has("slit") and notes.has("through")
						and taps == [defender.get_instance_id()], "through one thin wall into this enemy"):
					var h: HitEvent = events[0].h
					t.check(h.has_meta(&"cover_exit") and h.point.x > edge + 0.41 and h.momentum() > 0.0
							and not h.can_sever, "the limited post-cover cut landed on the far side")
			else:
				t.check(events.is_empty() and taps.is_empty() and not notes.has("paid_off"),
						"reversing the signs cannot use a hidden victim as its ground mark")
		await Kit.close(self, m)
