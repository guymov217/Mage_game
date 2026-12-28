extends "res://tests/hour_lane_kit.gd"
const ID := "boomerang"
const ORDER := "telekinesis+time"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await hour_bot(ORDER)


func test_actual_ammo_returns_and_the_next_spell_can_spend_it() -> void:
	var m := await duel()
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	var stone := hour_stone(m, m.wizard(0).f.torso.global_position + Vector3(1.28, -0.54, 0.56))
	var token := stone.get_instance_id()
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		t.check(marks.get("gripped") == token and not stone.is_in_group(&"ammo"), "one genuine loose prop")
		if t.check(await until(HZ, func(): return marks.has("rest")), "object reaches its first contact"):
			var rest: Vector3 = marks.rest
			var lag := Tuning.f("combo.time.replay_s")
			t.check(marks.has("pressure"), "first hit")
			await Kit.steps(self, int(HZ * lag * 0.72))
			t.check(not marks.has("reversing") and rest.distance_to(stone.global_position) < 0.02, "wait at the landing, no instant second hit")
			t.check(await until(HZ, func(): return marks.has("reversing")), "turns on the clock")
			var a := stone.global_position
			await Kit.steps(self, 6)
			t.check(stone.global_position.x < a.x - 0.13 and absf(stone.global_position.z - a.z) < 0.19, "actually travels backward")
			if t.check(await until(HZ, func(): return marks.has("rearmed")), "back into the hand"):
				t.check(marks.rearmed == token and not marks.has("crossed"), "the original unadvancing foe isn't struck twice")
				var next := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
				if windy_paid(next, ID, "bolt"):
					t.check(next.told.get("reused") == token and stone.get_meta(&"hour_debris", 0) == next.get_instance_id(), "same prop changes owner exactly once")
					next.retire()
					t.check(stone.is_in_group(&"ammo") and not stone.has_meta(&"hour_debris") and not stone.freeze, "retirement frees held ammo")
	await Kit.close(self, m)


func test_rewind_only_hits_a_new_crossing_of_the_return_line() -> void:
	for step_off: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var foot := foot_of(f)
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			var totals: Dictionary = c._given
			var cap: float = c.budget
			var id := f.get_instance_id()
			if t.check(await until(HZ, func(): return marks.has("rest")), "one outbound hit"):
				var first := float(totals.get(id, 0.0))
				t.check(first > 0.0, "paid pressure")
				f.teleport(foot + Vector3(-1.83, 0.0, 1.57 if step_off else 0.0), true)
				t.check(await until(2 * HZ, func(): return marks.has("rewound")), "end of one rewind")
				var spent := float(totals.get(id, 0.0))
				if step_off:
					t.check(not marks.has("crossed") and is_equal_approx(spent, first), "sidestep is safe")
				else:
					t.check(marks.get("crossed") == id and spent > first, "advancing on the line meets the shuttle again")
					t.check(spent <= cap + 0.001 and spent <= first * (1.0 + Tuning.f("combo.payload_share")) + 0.001, "the second blow stays inside the price")
		await Kit.close(self, m)


func test_drop_and_break_rewind_are_different() -> void:
	for school: String in ["arcane", "chaos"]:
		var m := await duel()
		await lane(m, 5.8, 5.0)
		var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
		if windy_paid(c, ID, "bolt") and t.check(not c.flights.is_empty(), "live outbound"):
			var marks: Dictionary = c.told
			pairs_of(m).touch(school, "bolt", c.flights[0].at)
			await Kit.steps(self, 2 * HZ)
			t.check(marks.has("dropped" if school == "arcane" else "unwound") and not marks.has("reversing"), "no return")
			t.check(marks.has("pressure") == (school == "chaos"), "chaos breaks time, Arcane breaks the throw")
		await Kit.close(self, m)


func test_the_stone_is_held_but_the_walking_beast_is_not() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var cells: int = a.visual.cell_count()
	var motion := []
	var listen := func(target: Fighter, info: Dictionary) -> void:
		if target == a and info.get("school", "") == "telekinesis":
			motion.append(info)
	var knocks := Knockback.current
	if not t.check(is_instance_valid(knocks), "the room has a live knockback stream"):
		await shut(d)
		return
	knocks.pushed.connect(listen)
	var c := await cast_at(d, a, BOOK[ID])
	if windy_paid(c, ID, "bolt") and t.check(_story_receipt(c, ID, "bolt"), "one real throw"):
		var paid_id: int = c.trial_id
		if t.check(await until(2 * HZ, func(): return not motion.is_empty() and a.visual.cell_count() < cells), "the director processed the actual impact"):
			t.check(a.last_spell_id == paid_id and motion.all(func(q): return q.has("tk") and not q.tk), "blunt contact kept its school and skipped telekinetic hold")
			t.check(not a.reactor().gripped(), "the victim is not cargo")
	knocks.pushed.disconnect(listen)
	await shut(d)


func test_plain_hand_still_grips_the_living_target() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var motion := []
	var listen := func(target: Fighter, info: Dictionary) -> void:
		if target == a and info.get("school", "") == "telekinesis":
			motion.append(info)
	var knocks := Knockback.current
	if not t.check(is_instance_valid(knocks), "room knockback for plain hand"):
		await shut(d)
		return
	knocks.pushed.connect(listen)
	var before := d.caster.events.size()
	# Same draw and release as Boomerang, with no second glyph. No pair
	# actor is expected. Follow the normal caster and the affected toad.
	var actor := await cast_at(d, a, [BOOK[ID][0]])
	var paid := d.caster.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(actor == null and paid.size() == 1, "one ordinary paid release"):
		var ev: CastEvent = paid[0]
		t.check(ev.stroke != null and ev.spec.subject == "telekinesis" and ev.spec.payload == "" and ev.spec.form == "bolt", "real single Telekinesis Bolt")
		if t.check(await until(HZ * 2, func(): return not motion.is_empty() and a.reactor().gripped()), "the plain hand still lifts a live target"):
			t.check(motion[0].get("tk", false) and a.alive, "grip is from the ordinary hit")
			t.check(await until(HZ, func(): return not a.reactor().gripped()), "the ordinary hand lets go")
	knocks.pushed.disconnect(listen)
	await shut(d)
