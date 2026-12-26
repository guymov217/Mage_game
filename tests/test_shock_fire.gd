extends "res://tests/pair_robe_kit.gd"
const BATCH := ["shock_fire"]


func test_shock_fire_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.shock_fire), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "Lightning before Fire")
	await forms_on_a_man(BATCH)


func test_shock_fire_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("shock_fire")


func test_shock_fire_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "lightning" and c.spec.payload == "fire" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "lightning+fire":
			blows.append({"part": p, "heat": h.heat, "school": h.school, "charge": h.charge_e, "j": h.momentum()}))
	return blows


func test_shock_fire_two_contacts_one_allowance() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var blows := _observe(m, f)
	var c := await cast_pair(m, BOOK.shock_fire, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var cap: float = c.budget
		var thermal: float = c.share.fire
		await Kit.steps(self, 10)
		t.check(marks.has("paid_off") and marks.has("exit") and marks.exit.y < marks.entry.y - 0.3, "a path down to a grounded heel")
		if t.check(blows.size() == 2, "two real impacts"):
			var upper: Dictionary = blows[0] if blows[0].school == "lightning" else blows[1]
			var lower: Dictionary = blows[0] if blows[0].school == "fire" else blows[1]
			t.check(upper.part != lower.part and upper.charge > 0.0 and lower.charge == 0.0, "one electrical entry and a distinct fire exit")
			t.check(upper.heat > 0.0 and lower.heat > upper.heat, "the hem gets more flame")
			t.check(upper.j + lower.j <= cap + 0.001 and upper.heat + lower.heat <= thermal + 0.001, "one paid impulse and heat allowance")
		var art := []
		c.paint(art)
		t.check(art.size() > 80 and c.flares.any(func(s): return s.kind == "hem"), "the spark meets the climbing fire at the lower contact")
	await Kit.close(self, m)


func test_shock_fire_a_wet_robe_vents_instead_of_igniting() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var blows := _observe(m, f)
	# Drench the same body on release, after the time spent drawing.
	m.casters[0].cast.connect(func(_ev: CastEvent): Matter.current.wet_part(f.torso, 0.98), CONNECT_ONE_SHOT)
	var c := await cast_pair(m, BOOK.shock_fire, "bolt", f.torso.global_position)
	if _paid(c):
		await Kit.steps(self, 9)
		t.check(c.told.has("bent") and c.told.has("steam") and not c.told.has("exit"), "wet conductor hisses at the boots")
		t.check(blows.size() == 1 and blows[0].charge > 0.0 and blows[0].heat == 0.0, "still a jolt but no fire")
		t.check(c.flares.size() == 1 and c.flares[0].kind == "steam", "no orange wick on a soaked body")
	await Kit.close(self, m)


func test_shock_fire_raised_feet_break_the_return_path() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var blows := _observe(m, f)
	# Lift both boots just before the electrical step. The original
	# wand ray still intersects the torso, with air below both soles.
	m.casters[0].cast.connect(func(_ev: CastEvent): f.teleport(foot_of(f) + UP * 0.36, true), CONNECT_ONE_SHOT)
	var c := await cast_pair(m, BOOK.shock_fire, "bolt", f.torso.global_position + UP * 0.36)
	if _paid(c):
		await Kit.steps(self, 7)
		t.check(c.told.has("airborne") and not c.told.has("exit"), "there is no grounded part")
		t.check(blows.size() == 1 and blows[0].heat > 0.0 and blows[0].heat < float(c.share.fire) * 0.5, "only the entry dose survives")
	await Kit.close(self, m)


func test_shock_fire_beam_spreads_one_dose_across_beats() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.shock_fire, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		var beats: Dictionary = c._beats
		var given: Dictionary = c._given
		var cap: float = c.budget
		var dose: float = c.share.fire
		var id := f.get_instance_id()
		for i in HZ:
			aim_at(m, f.torso.global_position)
			await Kit.steps(self, 1)
		t.check(int(beats.get(id, 0)) >= 2, "the held ray reaches more than once")
		t.check(float(given.get(id, INF)) <= cap and float(marks.get("heat", INF)) <= dose + 0.001, "the ray cannot spend a second Bolt")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_shock_fire_ward_cuts_the_circuit() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.shock_fire)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 18)
		t.check(marks.has("ward") and not marks.has("entry") and not marks.has("exit"), "no burn behind the live pane")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_shock_fire_earth_breaks_the_fence_in_sections() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.shock_fire, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.0)
	if _paid(c, "wall") and t.check(c.poles.size() > 4, "separate copper poles"):
		var n: int = c.poles.size()
		var gap: Vector3 = c.poles[n / 2]
		var before := []
		await Kit.steps(self, HZ)
		c.paint(before)
		pairs_of(m).touch("earth", "blunt", gap)
		var after := []
		c.paint(after)
		t.check(c.told.has("grounded") and not c.poles.has(gap) and c.poles.size() < n, "a real gap through the conductor")
		t.check(after.size() > 25 and after.size() < before.size(), "the wires on the surviving sections stay visible")
	await Kit.close(self, m)


func test_shock_fire_rune_turns_the_flash_upward() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at + Vector3.FORWARD * 4.4, true)
	var c := await cast_pair(m, BOOK.shock_fire, "rune", at)
	if _paid(c, "rune"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(not marks.has("entry"), "the switch waits for physical contact")
		f.teleport(at, true)
		if t.check(await until(HZ, func(): return marks.has("exit")), "a real return arc"):
			t.check(marks.has("sprung") and marks.entry.y + 0.6 < marks.exit.y, "the current starts at the sole and emerges at the hat")
	await Kit.close(self, m)


func test_shock_fire_bot_looks_for_a_dry_landing() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 6.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false, "airborne":false, "down":false, "drawing":true, "vel":Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "lightning+fire")
		t.check(offered.call(), "stationary on dry ground")
		foe.airborne = true
		t.check(not offered.call(), "no boots on the ground")
		foe.airborne = false
		pairs_of(m).water_floor.lay(foot_of(m.wizard(0).f), 0.8, 3.0)
		t.check(not offered.call(), "do not try to ignite a pool")
	await Kit.close(self, m)
