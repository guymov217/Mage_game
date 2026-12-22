extends "res://tests/duel_a_kit.gd"

const Marks := preload("res://scripts/duel/school_marks.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func _play(slot: int, trigger: String) -> void:
	var lab := Lab.open(self, true) as Lab
	await Kit.steps(self, 55)
	var c := lab.court
	var marks := c.get_node("SchoolMarks") as Marks
	var f: Fighter = c.wizards[1].f
	c.caster.frame_clock = true
	t.check(lab.select_target(0), "aim at live wizard")
	var events := []
	c.hits.landed.connect(func(ev, target, _limb, _result):
		if target == f:
			events.append(ev))
	var name_id := "air" if slot == Slate.AIR_MARK else "telekinesis"
	await draw(c, Slate.example(slot))
	if t.check(c.casting.charge != null, "illustrated %s tick charges" % name_id):
		var ev := c.casting.charge.ev
		t.eq([ev.spec.subject, ev.spec.form, ev.spec.mass_kg], [name_id, "mark", 0.0], "inert inscription")
		t.check(ev.spec.mana_cost > 0.0, "paid before aiming")
		lab.select_target(0)
		await tap(c)
		await Kit.steps(self, 115) # the slower dart needs 80 ticks in this court
		var s := marks.active_stamp()
		if t.check(s != null and s.target == f, "the drawn dart reaches the other wizard"):
			t.check(events.is_empty() and s.fx.nf is MarkFx and s.fx.nf.school == name_id, "seated without impact")
			var at := s.point()
			c.matter.surface._cloud(c.matter, 904, at)
			c.matter.surface._cloud(c.matter, 905, at + 11.0 * Vector3.RIGHT)
			t.check(lab.select_target(0), "track opponent for follow-up")
			await draw(c, stroke(trigger, "bolt", 0.23, 0.0, 12))
			if t.check(c.casting.charge != null and c.casting.charge.ev.spec.form == "bolt", "one separate paid Bolt"):
				await tap(c)
				await Kit.steps(self, 136)
				var motion := c.knock.record.filter(func(q): return q.f == f)
				var steam := c.matter.clouds.map(func(q): return q.id)
				var blocked := trigger == "square"
				print("MARK_LIVE ", name_id, " ", trigger, " events=", events.size(), " det=", marks.detonated, " steam=", steam, " motions=", motion.size(), " grip=", motion.any(func(q): return q.has("grip")))
				t.check(not marks.armed(), "stamp consumed")
				t.check(905 in steam, "distant cloud untouched")
				if blocked:
					t.check(904 in steam and marks.detonated == 0 and marks.cleared == 1, "earth unravels wind without a gust")
					# The rock sheds its own smaller fragments. None can
					# re-arm a gust, amplify or substitute a second school.
					t.check(not events.is_empty() and events.all(func(e): return e.school == "earth" and not e.has_meta(&"mark_motion")), "only unmodified earth hits")
				elif t.check(marks.detonated == 1, "one detonation"):
					t.check(marks.last.extra > 0.0 and marks.last.extra <= marks.last.base, "single bounded momentum")
					t.check(events.size() == 1 and events[0].get_meta(&"mark_motion","") == name_id, "redirect on original hit")
					if slot == Slate.AIR_MARK:
						t.check(904 not in steam and not motion.is_empty() and not motion[0].tk, "gust scatters steam with no grip")
					else:
						t.check(904 in steam and motion.size() >= 2 and motion[0].has("grip") and not c.knock.gripped(f), "hand closes then releases without clearing steam")
						if not motion.is_empty() and not events.is_empty():
							var axis: Vector3 = events[0].velocity.slide(Vector3.UP).normalized()
							t.check(motion[-1].dir.slide(Vector3.UP).normalized().dot(axis) > 0.98, "throw follows the triggering Bolt")
	lab.queue_free()
	await Kit.steps(self, 4)


func test_air_inscription_scatters_only_local_steam() -> void:
	await _play(Slate.AIR_MARK, "wave")


func test_earth_grounds_an_air_inscription_without_amplification() -> void:
	await _play(Slate.AIR_MARK, "square")


func test_hand_inscription_grips_then_throws_along_the_trigger() -> void:
	await _play(Slate.TK_MARK, "wave")


func test_paid_arcane_shot_releases_a_hand_without_a_second_throw() -> void:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["C","infinity"]})
	if not t.check(await Kit.fight(self, m), "Telekinesis and Arcane in local laboratory"):
		await Kit.close(self, m)
		return
	var f := m.wizard(1).f
	f.teleport(Vector3(6, 0, -1.5), true)
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await Kit.steps(self, 48)
	var marks := m.court.get_node("SchoolMarks") as Marks
	var caster: Caster = m.casters[0]
	await draw(m.court, Slate.example(Slate.TK_MARK))
	if t.check(caster.charge != null and caster.fire({"point":f.torso.global_position}), "aim the hand"):
		await Kit.steps(self, 52)
		if t.check(marks.armed(), "hand planted"):
			await draw(m.court, stroke("infinity", "bolt", 0.23, 0.0, 12))
			if t.check(caster.charge != null and caster.fire({"point":f.torso.global_position}), "aim Arcane"):
				await Kit.steps(self, 60)
				t.eq([caster.last_event.spec.subject, caster.last_event.spec.form], ["arcane","bolt"], "Arcane shot paid")
				t.check(not marks.armed() and marks.cleared == 1 and marks.detonated == 0, "Arcane strips the hand")
				t.check(not m.court.knock.record.any(func(q): return q.f == f and q.has("grip")), "never a grip")
	await Kit.close(self, m)
