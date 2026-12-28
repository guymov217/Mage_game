extends "res://tests/gravity_kit.gd"
const ID := "deluge"
const ORDER := "gravity+water"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gravity_bot(ORDER)


func test_mark_escape_cover_and_floating_catch() -> void:
	await gravity_warning(ID, ORDER)


func test_the_same_paid_school_lab_pen_owns_both_live_orders() -> void:
	const PenRoom := preload("res://tests/test_school_tides.gd")
	var scene := PenRoom.new()
	scene.t = t
	add_child(scene)
	for id: String in ["maelstrom", "deluge"]:
		for native: bool in [true, false]:
			var m := await scene._room() if native else await duel()
			if not native:
				await lane(m, 6.1, 5.0)
			var f := m.wizard(1).f
			var cs: Caster = m.casters[0]
			var home := pairs_of(m)
			if t.check(is_instance_valid(home), "the live registry stays attached") and await scene._draw(m, BOOK[id]):
				var mana := cs.pool.mana
				var ev := cs.last_event
				var before: int = home.serial
				t.check(cs.fire({"point": f.torso.global_position}), "actual Pen release")
				t.check(is_equal_approx(mana, cs.pool.mana), "one payment")
				if native:
					var lab: Node = m.court.get_node("PartyMagic").lab
					var ticket := int(ev.get_meta(&"tide_cast", -1))
					t.check(ticket > 0 and ticket == lab.serial and is_instance_valid(lab.tide), "the native tide owns the first-seat Academy Bolt")
					t.check(home.serial == before and not ev.has_meta(&"unique_pair") and home.row_of(ev).is_empty(), "no second delivery from the registry")
					t.check(lab.launch(ev) and lab.serial == ticket and ev.get_meta(&"tide_cast", -1) == ticket, "re-entry consumes no second serial")
				else:
					var c: Node = home.last
					if windy_paid(c, id, "bolt"):
						var marks: Dictionary = c.told
						t.check(c.ev == ev and ev.has_meta(&"unique_pair") and not ev.has_meta(&"tide_cast") and home.serial == before + 1, "one registered route only")
						t.check(await until(2 * HZ, func(): return marks.get("paid_off") == f), "the real ordered spell lands")
			await Kit.close(self, m)
	scene.queue_free()


func test_ice_lands_as_solid_mass_without_a_wave() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "real marker"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("ice", "bolt", c.marks[0].at + UP)
		await Kit.steps(self, HZ)
		t.check(marks.has("block") and hits.size() == 1 and not marks.has("slam") and not marks.has("wave"), "solid impact without water or trip")
	await Kit.close(self, m)


func test_levitated_drop_intercepts_a_real_crossing_shot() -> void:
	var m := await duel()
	await lane(m, 8.2, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt") and t.check(c.marks.size() == 1, "stationary landing"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("levitation", "bolt", c.marks[0].at + UP)
		if t.check(await until(HZ, func(): return marks.has("beads")), "falling water opens a floating screen"):
			var count: int = c.beads.size()
			var shot := stone_at(m, c.beads[count / 2].at)
			if t.check(shot != null, "real enemy projectile"):
				t.check(await until(HZ, func(): return marks.get("caught_shot", -1) == shot.id), "the arc crosses a held droplet")
				t.check(shot.outcome == "screen" and c.beads.size() == count - 1 and not marks.has("wave"), "exactly one droplet lost and no delayed slam")
	await Kit.close(self, m)


func test_jump_the_shin_wave_which_still_douses_wood() -> void:
	for jump: bool in [false, true]:
		var m := await duel()
		# Keep the intended impact clear of the column at (3, 3.5).
		await lane(m, 6.0, 6.96)
		var f := m.wizard(1).f
		var start := f.torso.global_position
		var aim := foot_of(f) + Vector3.FORWARD * 1.52
		var hits := gravity_hits(m, f, ORDER)
		var board := m.court.add_wood_screen(aim + Vector3.FORWARD * 1.14, 0.0)
		var c := await cast_pair(m, BOOK[ID], "bolt", aim)
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			m.court.matter.contact_prop(board, board.global_position + UP * 0.25, "fire")
			t.check(m.court.matter.prop_state(board).burning, "actual fire")
			if t.check(await until(HZ, func(): return marks.has("wave")), "outgoing crest"):
				if jump:
					t.check(m.wizard(1).jump(), "jump at splash")
				var origin: Vector3 = marks.wave
				var foot := f.torso.global_position
				var direction := (foot - origin).slide(UP).normalized()
				t.check(direction.dot(Vector3.BACK)>0.92 and origin.distance_to(aim)<0.33, "the real crest travels from the aimed patch towards the opponent")
				var after := Vector3.INF
				var travelled := 0.0
				var fastest := 0.0
				for tick in HZ:
					await get_tree().physics_frame
					if marks.get("breaker") == f:
						if not after.is_finite():
							after = f.torso.global_position
						travelled = maxf(travelled, (f.torso.global_position - after).dot(direction))
						fastest = maxf(fastest, f.torso.linear_velocity.dot(direction))
				t.check(hits.is_empty() and not marks.has("slam"), "rim has no damaging second blow")
				t.check(marks.has("quenched") and not m.court.matter.prop_state(board).burning, "wood doused by the crossing")
				if jump:
					t.check(not marks.has("breaker"), "clear the crest")
				else:
					t.check(marks.get("breaker") == f and travelled>0.06 and fastest>0.1 and (f.torso.global_position - start).dot(Vector3.BACK) > 0.06, "shin push goes outward")
		await Kit.close(self, m)
