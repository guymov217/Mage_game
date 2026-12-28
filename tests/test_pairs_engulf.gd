extends "res://tests/measure_kit.gd"
const ID := "engulf"
const ORDER := "size+water"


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
	await measure_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_no_shell_at_short_range_or_with_a_reversed_body() -> void:
	await ranged(ID, false)


func test_engulf_is_punctured_by_a_real_blow_or_frozen_then_cracked() -> void:
	for ice in [false,true]:
		var m := await duel()
		await lane(m, 9.17, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("engulfed")), "head and chest inside one moving globe"):
				t.check(f.has_meta(&"measure_globe") and c.used.is_empty(), "the shell takes no control")
				m.court.hits.drain()
				if ice:
					pairs_of(m).touch("ice", "bolt", f.torso.global_position)
					t.check(notes.has("froze") and c.frozen(f) != null, "one short light ice shell")
				var h := HitEvent.new()
				h.school = "earth"
				h.kind = "blunt"
				h.velocity = Vector3.RIGHT * 3.1
				h.mass_kg = 1.0
				h.point = f.torso.global_position
				h.caster_id = m.wizard(0).f.slot
				HitQueue.current.push(h, f, f.torso, h.momentum(), h.point, 712, Vector3.RIGHT)
				m.court.hits.drain()
				await Kit.steps(self, 4)
				t.check(notes.has("popped") and not f.has_meta(&"measure_globe"), "a new hit releases sight and hearing")
				if ice:
					t.check(notes.has("cracked") and c._given[f.get_instance_id()] <= c.budget, "real ice break shares the original impulse")
				else:
					t.check(notes.has("pool") and not notes.has("froze"), "the burst leaves water instead of ice")
		await Kit.close(self, m)


func test_a_new_ally_no_longer_carries_the_moving_globe() -> void:
	var m := await duel()
	await lane(m, 9.17, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("engulfed")), "paid large droplet enclosed the enemy"):
			t.check(f.has_meta(&"measure_globe"), "this is a live shell")
			f.set_meta(&"duel_players", 4)
			f.set_meta(&"duel_side", 0)
			await Kit.steps(self, 4)
			t.check(not f.has_meta(&"measure_globe") and not notes.has("froze") and not notes.has("popped"), "no stale shell or second burst on the new ally")
			f.remove_meta(&"duel_side")
			f.remove_meta(&"duel_players")
	await Kit.close(self, m)


func test_the_old_caster_cannot_resize_or_retire_a_captured_droplet() -> void:
	# Raise belongs to the school lab. A restricted duel correctly
	# refuses the sentry before any enemy shot could be captured.
	var m := await lab_match(BOOK.catcher, {"foe":"still","pairs_both_seats":true})
	await lane(m, 8.87, 5.0)
	var centre := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK.catcher, "raise", centre)
	if windy_paid(c, "catcher", "raise"):
		var hand: Dictionary = c.told
		var sender := await rival_casts(m, BOOK[ID])
		if windy_paid(sender, ID, "bolt") and t.check(sender.thrown.size() == 1, "one paid enemy droplet"):
			var notes: Dictionary = sender.told
			var p: SolidPieces.Piece = sender.thrown[0]
			if t.check(await until(2 * HZ, func(): return p.has_meta(&"catcher_hold")), "the real sentry arrested the droplet"):
				var mass := p.mass_kg
				var width := p.radius
				var serial := p.id
				sender.retire()
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"), "old actor retirement leaves the held object alive")
				if t.check(await until(HZ, func(): return hand.has("sent_back")), "the hand actually returned the droplet"):
					t.check(hand.sent_back == serial and p.cast == c.cast_id and p.caster == c.source, "return owns that same object")
					t.check(is_equal_approx(width, p.radius) and is_equal_approx(mass, p.mass_kg) and not notes.has("engulfed"), "no second growth or shell while the enemy holds it")
	await Kit.close(self, m)
