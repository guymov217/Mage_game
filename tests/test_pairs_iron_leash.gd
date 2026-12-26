extends "res://tests/pair_robe_kit.gd"
const BATCH := ["iron_leash"]


func test_iron_leash_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.iron_leash), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "telekinesis then metal")
	await forms_on_a_man(BATCH)


func test_iron_leash_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("iron_leash")


func test_iron_leash_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "telekinesis" and c.spec.payload == "metal" and c.spec.form == form, "paid " + form)


func test_iron_leash_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.iron_leash)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_iron_leash_steering_and_release() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var w := m.wizard(1)
	var f := w.f
	var wand := w.held_wand()
	var side := w.wand_side()
	var c := await cast_pair(m, BOOK.iron_leash, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("wand")), "bare robes leave only the wand"):
			t.check(not marks.has("plate") and not RuneTrap.claim_control(f, 0.1), "one control reservation")
			t.check(marks.has("reused") or marks.has("bracket"), "the hand obtained real iron")
			await Kit.steps(self, 24)
			if t.check(w.hauled.has(side), "arm motor follows the floating iron"):
				var old: Vector3 = w.hauled[side]
				aim_at(m, f.torso.global_position + Vector3.BACK * 8.1)
				await Kit.steps(self, 32)
				if t.check(w.hauled.has(side), "the same hand follows the live mouse"):
					var after: Vector3 = w.hauled[side]
					t.check(after.z - old.z > 0.42, "lateral aim changes the physical arm target")
					pairs_of(m).touch("arcane", "blunt", after)
					t.check(not w.hauled.has(side) and marks.has("broken"), "arcane breaks the grip immediately")
					t.check(marks.has("fallen_iron") and m.court.solid.live().any(func(p): return p.id == marks.fallen_iron and p.state == SolidPieces.LOOSE), "dropped physical bracket")
			t.eq(w.held_wand(), wand, "the wand stays held")
	await Kit.close(self, m)


func test_iron_leash_worn_plate_and_lightning() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica", "manica"])
	await Kit.steps(self, 6)
	t.check(f.armor_cells(["torso"]).on > 0, "plate fitted")
	var c := await cast_pair(m, BOOK.iron_leash, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("plate")), "grip a real tile"):
			var before := Knockback.com(f)
			await Kit.steps(self, 46)
			t.check(before.z - Knockback.com(f).z > 0.11, "plate leads the whole body sideways")
			t.check(m.wizard(1).hauled.is_empty(), "an armour grip leaves the casting arm free")
			if t.check(not c.leads.is_empty(), "plate still linked"):
				pairs_of(m).touch("lightning", "burn", c.leads[0].at)
				t.check(marks.has("scrambled") and c.leads.is_empty(), "lightning drops magnetism")
				t.check(not RuneTrap.claim_control(f, 0.1), "counterplay preserves control immunity")
	await Kit.close(self, m)


func test_iron_leash_imbue_bends_real_iron() -> void:
	var m := await lab_match(BOOK.iron_leash)
	await lane(m, 6.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK.iron_leash, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		var marks: Dictionary = c.told
		var at := f.torso.global_position
		var shot := stone_at(m, at, "metal")
		if t.check(shot != null and await until(HZ, func(): return marks.has("turned")), "coat caught incoming iron"):
			t.check(shot.in_flight() and absf(shot.vel.z) > 5.0 and c.coat <= 0.0, "one physical deflection spends the coat")
	await Kit.close(self, m)


func test_iron_leash_times_out() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var w := m.wizard(1)
	var c := await cast_pair(m, BOOK.iron_leash, "bolt", w.f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("wand")), "first held"):
			await Kit.steps(self, ceili(HZ * Tuning.f("combo.tk_metal.hold_s")) + 5)
			t.check(w.hauled.is_empty() and marks.has("released") and is_instance_valid(w.held_wand()), "motor released on time")
	await Kit.close(self, m)


func test_iron_leash_bot() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":true, "vel":Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "telekinesis+metal")
		t.check(offered.call(), "tug the writing hand")
		foe.drawing = false
		t.check(not offered.call(), "keep the hand until a caster starts")
		foe.ward = true
		foe.drawing = true
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)
