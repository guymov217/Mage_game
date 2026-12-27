extends "res://tests/pair_robe_kit.gd"
const BATCH := ["ink"]


func test_ink_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.ink), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "water+shadow")
	await forms_on_a_man(BATCH)


func test_ink_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("ink")


func test_ink_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "water" and c.spec.payload == "shadow" and c.spec.form == form, "paid " + form)


func test_ink_ward_keeps_the_floor_clear() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.ink)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("pool"), "the pane stops both the shot and its stain")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_ink_bot_opportunity() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3(5.0, 0.0, 0.0)}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "water+shadow")
		t.check(offered.call(), "the rival is drawing over dry ground")
		foe.drawing = false
		t.check(not offered.call(), "the wand is down")
		foe.drawing = true
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_ink_pool_hides_the_author_not_his_opponent_and_survives_the_wind() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var author := m.wizard(0)
	var reader := m.wizard(1)
	var c := await cast_pair(m, BOOK.ink, "nova", reader.f.torso.global_position)
	if _paid(c, "nova"):
		var a: Vector3 = c.feet_point()
		await Kit.steps(self, HZ / 3)
		t.check(c.wet_at(a) and not m.court.can_read_trace(reader, author), "outside cannot read in")
		t.check(m.court.can_read_trace(author, author) and m.court.can_read_trace(author, reader), "no loss of own aim or of the outside trace")
		c.home.touch("air", "", a)
		t.check(c.wet_at(a) and not m.court.can_read_trace(reader, author), "wind leaves the pool alone")
		c.cold(a, 1.45)
		t.check(not c.wet_at(a) and c.ice.has(a) and not m.court.can_read_trace(reader, author), "black ice keeps the secret")
		c.felt("light", a, 1.45, 0.0, Vector3.INF)
		t.check(m.court.can_read_trace(reader, author) and c.ice.has(a), "light makes the line readable without melting ice")
		c.retire()
		t.check(m.court.can_read_trace(reader, author), "retired casts cannot conceal another line")
	await Kit.close(self, m)


func test_ink_wet_charge_then_dry_flakes() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var c := await cast_pair(m, BOOK.ink, "nova", m.wizard(1).f.torso.global_position)
	if _paid(c, "nova"):
		await Kit.steps(self, HZ / 3)
		var a: Vector3 = c.feet_point()
		c.home.touch("lightning", "burn", a, 0.0, Vector3.INF, null, 1)
		t.check(c.told.has("conducted") and not c.sparks.is_empty(), "the charge follows connected cells")
		var art := []
		c.paint(art)
		t.check(art.size() > 30, "the arc and wet edge have a physical surface")
		c.home.touch("fire", "burn", a)
		t.check(c.told.has("flaked") and not c.wet_at(a), "dry stone no longer conducts")
	await Kit.close(self, m)


func test_ink_rune_stains_a_face_water_cleans_it() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var a := foot_of(f)
	f.teleport(a + Vector3.BACK * 3.5, true)
	var c := await cast_pair(m, BOOK.ink, "rune", a)
	if _paid(c, "rune"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		f.teleport(a, true)
		if t.check(await until(HZ, func(): return marks.has("ink_face")), "the armed rune reaches a real face"):
			t.check(c.home.blinded(f), "brief sight penalty")
			c.home.touch("water", "", f.head.global_position)
			t.check(marks.has("washed") and not c.home.blinded(f), "fresh water clears the face")
	await Kit.close(self, m)


func test_ink_face_wiped_with_the_free_hand() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(0).f
	var ci := m.court.caster
	var c := await rival_casts(m, BOOK.ink, "bolt", "head")
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("ink_face")), "the other seat hit the brow"):
			ci.press(1 - ci.wand_hand())
			t.check(await until(HZ, func(): return marks.has("wiped")), "the off hand clears the shade early")
			ci.unpress(1 - ci.wand_hand())
			t.check(not pairs_of(m).blinded(f) and not f.has_meta(&"wipe_ink"), "no lingering view or hand pose")
	await Kit.close(self, m)
