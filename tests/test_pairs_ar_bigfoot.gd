extends "res://tests/measure_kit.gd"
const ID := "ar_bigfoot"
const ORDER := "arcane+size"
const FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]


func test_eight_drawn_endings_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), FORMS, "exact ordered book")
	for form: String in FORMS:
		if form != "imbue":
			await _form(ID, form)
	# The ordinary duel book excludes Raise and Imbue. Like _form's Raise,
	# use a School Lab duel, with a second paid drawing to test the shield.
	var m := await lab_match(BOOK[ID], {"foe": "still", "pairs_both_seats": true})
	await lane(m, 5.4, 5.0)
	var me := m.wizard(0).f
	var rival := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "imbue", me.torso.global_position, 0.16)
	if t.check(_story_receipt(c, ID, "imbue") and c.loads.size() == 1, "one paid off-hand shield"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.loads.front()
		var p: VoxelPart = q.part
		var side := "L" if m.wizard(0).wand_side() == "R" else "R"
		t.check(q.f == me and p in [me.by_name.get("hand" + side), me.arm[side].fore] and q.factor > 1.0, "only the free hand grew")
		var shot := await rival_casts(m, BOOK[ID])
		if t.check(_story_receipt(shot, ID, "bolt") and shot.source == rival, "second controller fired"):
			t.check(await until(HZ, func(): return notes.has("shed")), "a real rival hit spent the shield")
			t.check(notes.get("braced") == p, "the enlarged hand took the first blow")
			t.check(me.alive and (not is_instance_valid(c) or c.coat <= 0.0), "one-use guard")
	await Kit.close(self, m)
	await _close_guard()


func _close_guard() -> void:
	var m := await lab_match(BOOK[ID], {"foe": "still", "pairs_both_seats": true})
	# The existing distant shield case proves interception. Here the
	# shooter's body must also be close enough for the short counter.
	await lane(m, 1.5, 5.0)
	var me := m.wizard(0).f
	var rival := m.wizard(1).f
	var side := "L" if m.wizard(0).wand_side() == "R" else "R"
	var free_arm: VoxelPart = me.arm[side].fore
	var original := free_arm.mass
	var home := pairs_of(m)
	var answer := _watch_sweep(home, m.casters[0], rival, ID, "imbue")
	var counters := gravity_hits(m, rival, ORDER)
	var c := await cast_pair(m, BOOK[ID], "imbue", me.torso.global_position, 0.16)
	if not t.check(not answer.is_empty(), "shield witness") or not _paid_sweep(answer, m.casters[0], c, "close shield") \
			or not t.check(_story_receipt(c, ID, "imbue") and c.source == me and c.loads.size() == 1,
				"one exact paid off-hand shield"):
		await Kit.close(self, m)
		return
	var notes: Dictionary = c.told
	var given: Dictionary = c._given
	var budget: float = c.budget
	var q: Dictionary = c.loads.front()
	var raised := free_arm.mass
	var ok: bool = t.check(q.f == me and q.part == free_arm and q.factor > 1.0 and raised > original
			and free_arm.get_meta(&"measure_limb_owner", 0) == answer.release and me.has_meta(&"ar_bigfoot_guard"),
			"the shield physically loads only its owner's free arm")
	ok = t.check(not answer.affected and answer.struck.is_empty() and counters.is_empty(),
		"no response before the opponent attacks") and ok
	var attack := _watch_sweep(home, m.casters[1], me, ID, "bolt")
	var incoming := gravity_hits(m, me, ORDER)
	var shot := await rival_casts(m, BOOK[ID])
	if not t.check(not attack.is_empty(), "rival witness") or not _paid_sweep(attack, m.casters[1], shot, "rival Bolt") \
			or not t.check(_story_receipt(shot, ID, "bolt") and shot.source == rival, "the attacker drew and paid"):
		await Kit.close(self, m)
		return
	var speed := 0.0
	var lost := 0
	var scaled_rival := false
	for _frame in 2 * HZ:
		await get_tree().physics_frame
		if not rival.alive or not me.alive:
			break
		if rival.get_meta(&"measure_owner", 0) == answer.release and notes.get("scaled") == notes.get("hit"):
			scaled_rival = true
		speed = maxf(speed, rival.torso.linear_velocity.length())
		lost = maxi(lost, int(answer.before) - _voxels(rival))
	var opened := _open_cells(rival) - int(answer.opened)
	var spent := float(given.get(answer.target, 0.0))
	ok = t.check(incoming.size() == 1 and attack.landed and attack.struck.has(attack.target)
			and notes.get("braced") == free_arm and notes.has("shed"), "the real frontal Bolt spent the guard") and ok
	ok = t.check(me.alive and rival.alive and scaled_rival and counters.size() == 1 and answer.affected and answer.landed
			and answer.struck.has(answer.target) and notes.get("paid_off") == rival, "one reply to the actual attacker") and ok
	ok = t.check(given.size() == 1 and is_finite(spent) and spent > 0.0 and spent <= budget + 0.001
			and speed > 0.7 and (lost > 0 or opened > 0), "bounded physical response on the rival") and ok
	ok = t.check(not me.has_meta(&"ar_bigfoot_guard") and free_arm.get_meta(&"measure_limb_owner", 0) != answer.release
			and free_arm.mass < raised and (not is_instance_valid(c) or c.coat <= 0.0), "shield mass and guard are released") and ok
	for _step in 4 * HZ:
		if not is_instance_valid(c) or c.loads.is_empty():
			break
		await get_tree().physics_frame
	ok = t.check(not is_instance_valid(c) or c.loads.is_empty(),
		"the paid guard releases its final load") and ok
	ok = t.check(rival.get_meta(&"measure_owner", 0) != answer.release and counters.size() == 1,
		"no stale rival load or second retaliation") and ok
	if ok:
		print("WAVE %-12s %-6s  %.1f of %.0f N s, %.1f m/s, voxels %d, opened %d, blood %.0f, %s" % [
			ID, "imbue", spent, budget, speed, lost, opened, rival.blood, notes.keys()])
	await Kit.close(self, m)


func test_eight_drawn_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	for form: String in ["bolt", "imbue"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var start := a.pos()
		var w := _watch_sweep(pairs_in(d), d.caster, a, ID, form)
		var c := await coat_in_room(d, a, BOOK[ID]) if form == "imbue" else await cast_at(d, a, BOOK[ID])
		if _paid_sweep(w, d.caster, c, form) and t.check(_story_receipt(c, ID, form) and d.projectiles.event_for(w.trial) == c.ev, "exact director receipt"):
			var notes: Dictionary = c.told
			t.check(a.pos().distance_to(start) > 0.01, "the creature moved during the drawing")
			if form == "imbue":
				var me := d.wizard.f
				me.teleport(a.pos().slide(UP) + a.brain.gaze_axis().slide(UP).normalized() * 1.44, true)
				await Kit.steps(self, 3)
				me.untouchable = false
				d.strike(a, "earth", 0.4)
				d.yard.hits.drain()
				t.check(notes.has("shed") and w.struck.is_empty(), "one director strike, no nested hit")
			var landed := await until(2 * HZ, func(): return _sweep_loss(w, a))
			# Bolt and Imbue supplement the six forms already reported by forms_on_a_beast.
			if t.check(landed and notes.get("paid_off") == a, form + " removed its own cells from the actual attacker"):
				print("BEAST-EXTRA ", ID, " ", form, " cells ", w.lost, " ", notes.keys())
		await shut(d)
	await _changed_sides()


func _changed_sides() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, ID, "bolt")
	var received := []
	d.impact_landed.connect(func(_hit: HitEvent, body: Creature, p: VoxelPart, result: Dictionary, trial: int):
		if body == a and trial > 0 and trial == w.trial and not result.is_empty():
			# The director has taken cells. The rider has yet to check
			# that this is still an opponent when it spends the receipt.
			received.append(p)
			body.memory["summoner"] = d.wizard.f.slot)
	var c := await cast_at(d, a, BOOK[ID])
	if _paid_sweep(w, d.caster, c, "changed allegiance"):
		var notes: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return received.size() == 1), "actual director impact"):
			await Kit.steps(self, HZ / 2)
			t.check(a.visual.cell_count() < w.before and w.struck.has(w.target), "the blow landed before the switch")
			t.check(not w.affected and not notes.has("scaled") and not notes.has("paid_off") and not a.has_meta(&"measure_owner"), "no stale control or extra push on a new ally")
			a.memory.erase("summoner")
	await shut(d)


func test_rival_bolt_and_real_ward() -> void:
	for ward: bool in [false, true]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var me := m.wizard(0).f
		var ci := m.court.caster
		var hits := gravity_hits(m, me, ORDER)
		if ward:
			ci.press(1 - ci.wand_hand())
			await Kit.steps(self, 22)
			t.check(DuelWard.held(m.wizard(0)), "a real facing Ward")
		var w := _watch_sweep(pairs_of(m), m.casters[1], me, ID, "bolt")
		var c := await rival_casts(m, BOOK[ID])
		if _paid_sweep(w, m.casters[1], c, "rival Bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self, HZ)
			t.check(me.alive, "the player survives")
			if ward:
				t.check(notes.has("ward") and w.struck.is_empty() and hits.is_empty() and not w.affected and not notes.has("scaled"), "neither blow nor rider got through")
			else:
				t.check(w.affected and hits.size() == 1 and notes.get("paid_off") == me, "one paid enemy hit")
		if ward:
			ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


## The recoil folds the knee. Its thigh can hide the middle of the
## struck shin from both the camera and wand. Follow an exposed part of
## that same limb with normal aiming. Never write the beam, the contact,
## the victim's pose or the grace timer. If no skin is visible, miss.
func _follow_visible_part(m: DuelMatch, p: VoxelPart) -> void:
	var guide: Caster = m.casters[0]
	var shooter := m.wizard(0)
	for sample: Vector3 in [Vector3.ZERO, Vector3.DOWN * 0.72, Vector3.UP * 0.65,
			Vector3(0.55, -0.66, 0.0), Vector3(-0.55, -0.66, 0.0),
			Vector3(0.0, -0.66, 0.55), Vector3(0.0, -0.66, -0.55)]:
		aim_at(m, p.to_global(p.half_ext * sample))
		var sight := guide.aim_at()
		if sight.get("collider") == p and SpellPhysics.beam_contact(shooter.tip(), sight.point, shooter.f).get("part") == p:
			return
	aim_at(m, p.global_position)


func test_ray_sustains_one_load_then_releases() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	var ci := m.court.caster
	var hits := gravity_hits(m, f, ORDER)
	var applied := []
	pairs_of(m).said.connect(func(actor: Node, event: String):
		if actor.spec.form == "beam" and event == "scaled":
			applied.append(actor.get_instance_id()))
	var c := await cast_pair(m, BOOK[ID], "beam", f.by_name.shinL.global_position)
	if t.check(_story_receipt(c, ID, "beam"), "paid held Ray"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ / 4, func(): return notes.has("scaled")), "the ray actually touched a limb"):
			var q: Dictionary = c.loads.front()
			var p: VoxelPart = q.part
			var same := 0
			var max_gap := 0.0
			for i in HZ / 2:
				_follow_visible_part(m, p)
				await Kit.steps(self, 1)
				if c.ray.get("hit", {}).get("part") == p:
					same += 1
				max_gap = maxf(max_gap, c.age - float(q.last))
			print("BIGFOOT FOLLOW ", p.part_name, " same ", same, " longest interruption ", max_gap)
			t.check(same > 0 and max_gap <= float(c.cfg.beam_grace_s) + 0.0001
				and not notes.has("restored"), "physical contact and continuous ownership")
			t.check(ci.fire_held and notes.has("sustained") and c.loads.size() == 1 and c.loads.front().part == p, "continued contact on the same part")
			t.check(applied == [c.get_instance_id()] and hits.size() == 1 and hits.front().part == p and hits.front().h.momentum() <= cap + 0.001, "one real bounded blow and one claim")
		ci.unpress(ci.wand_hand())
		await Kit.steps(self, HZ / 4)
		t.check(not is_instance_valid(c) or c.loads.is_empty(), "release restores the joint")
	await Kit.close(self, m)


func test_held_ray_misses_and_detaches_without_a_second_load() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	var ci := m.court.caster
	var hits := gravity_hits(m, f, ORDER)
	var applied := []
	pairs_of(m).said.connect(func(actor: Node, event: String):
		if actor.spec.form == "beam" and event == "scaled":
			applied.append(actor.get_instance_id()))
	var c := await cast_pair(m, BOOK[ID], "beam", f.by_name.shinL.global_position)
	if t.check(_story_receipt(c, ID, "beam"), "paid held Ray for loss of contact"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ / 4, func(): return notes.has("scaled")), "the ray first binds a real part"):
			var q: Dictionary = c.loads.front()
			var part: VoxelPart = q.part
			var grace := float(c.cfg.beam_grace_s)
			var gone := 0
			for i in HZ / 2:
				aim_at(m, f.torso.global_position + Vector3.UP * 4.0)
				await Kit.steps(self, 1)
				if c.ray.get("hit", {}).get("part") == part:
					gone = 0
				else:
					gone += 1
			print("BIGFOOT LOST ", part.part_name, " away ", gone, " last contact ", c.age - float(q.last))
			t.check(ci.fire_held and m.casters[0].beam_held() and float(gone) / HZ > grace,
				"the player is still streaming but the beam no longer touches that limb")
			t.check(c.loads.is_empty() and notes.has("restored") and not part.has_meta(&"measure_bulk")
				and not f.has_meta(&"measure_owner"), "the load clears even before the button is released")
			t.check(applied == [c.get_instance_id()] and hits.size() == 1 and hits.front().part == part,
				"the held beam cannot transfer or duplicate a lost claim")
		ci.unpress(ci.wand_hand())
	await Kit.close(self, m)


func test_bot_reads_the_drawing_arm() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live pair book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": false, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, m.casters[1].forms_allowed):
				if row.pair == ORDER:
					if row.form == "bolt":
						t.check(row.get("arm", false) and not row.get("instant", false), "lead the wand arm")
					return row.form
			return ""
		t.eq(offer.call(), "", "no distant opening")
		foe.drawing = true
		t.eq(offer.call(), "bolt", "distant pen")
		foe.pos = me.pos + Vector3.LEFT * 5.1
		t.eq(offer.call(), "beam", "within reach")
		foe.pos = me.pos + Vector3.LEFT * 2.16
		t.eq(offer.call(), "burst", "near rush")
		foe.ward = true
		t.eq(offer.call(), "", "the Ward closes the opportunity")
	await Kit.close(self, m)


func test_uncoloured_wall_silhouettes_at_twelve_metres() -> void:
	await distinct_walls(["pry", "wand_pinch", ID])
