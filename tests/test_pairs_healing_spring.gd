extends "res://tests/pair_contact_kit.gd"
const ORDER := "healing_spring"


func test_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ORDER]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ORDER])


func test_moving_creature_and_dedicated_coat() -> void:
	await forms_on_a_beast([ORDER])
	await beast_bolt_and_coat(ORDER)
	await story_contact(ORDER)
	await story_contact(ORDER, true)


func contact_effect(_id: String, marks: Dictionary, _cast: Node) -> void:
	t.check(marks.has("shed") and marks.get("soaked") == marks.paid_off, "only the real attacking beast is splashed")


func test_rival_and_live_ward() -> void:
	await from_the_other_seat([ORDER])
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK[ORDER])
	if paid_leaf(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("puddle"), "Ward stops both body and planted water")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func paid_leaf(c: Node, form: String) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == GlyphBank.school_of(BOOK[ORDER][0]) and c.spec.payload == GlyphBank.school_of(BOOK[ORDER][1])
		and c.spec.form == form, "paid " + ORDER + " " + form)


func test_burn_the_flying_seed_and_leave_no_spring() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK[ORDER], "bolt", m.wizard(1).f.torso.global_position)
	if paid_leaf(c, "bolt") and t.check(not c.thrown.is_empty(), "a moving seed"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("fire", "burn", p.pos + UP * 3.0)
		t.check(p.in_flight(), "a distant flame cannot reach")
		pairs_of(m).touch("fire", "burn", p.pos)
		await Kit.steps(self, HZ)
		t.check(marks.has("burnt_seed") and not p.in_flight() and not marks.has("paid_off") and not marks.has("puddle"), "fire caught the seed before it opened")
	await Kit.close(self, m)


func test_real_teammate_gets_spaced_care_not_a_push() -> void:
	var m := await duel()
	await lane(m, 6.2, 5.0)
	var ally := m.wizard(1).f
	ally.set_meta(&"duel_side", 0)
	ally.set_meta(&"duel_players", 4)
	var c := await cast_pair(m, BOOK[ORDER], "bolt", ally.torso.global_position)
	if paid_leaf(c, "bolt"):
		var marks: Dictionary = c.told
		var struck_: Dictionary = c.struck
		ally.torso.bleed = 1.67
		ally.by_name.shinL.bleed = 1.68
		ally.by_name.shinR.bleed = 1.69
		Fire.add_spot(ally.torso, "fire", 2.0, ally.torso.global_position)
		if t.check(await until(HZ, func(): return marks.has("mended")), "first stitch needs wet feet"):
			t.check(not Fire.is_burning(ally) and marks.has("doused"), "water also puts out his real fire")
			t.check(struck_.is_empty() and not marks.has("paid_off"), "never hits a friend")
			var span := Tuning.f("combo.life_water.heal_s")
			await Kit.steps(self, floori(span * HZ * 0.7))
			t.check(marks.mended == 1, "one stitch at a time")
			t.check(await until(HZ, func(): return int(marks.mended) == 2), "next pulse mends a different wound")
			await Kit.steps(self, ceili(span * HZ) + 20)
			t.check(marks.mended == 2, "remaining in the pool cannot bypass its cap")
	await Kit.close(self, m)


func test_the_owner_shares_the_charge_and_cannot_heal_on_ice() -> void:
	var m := await duel()
	await lane(m, 7.6, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ORDER], "nova", me.torso.global_position)
	if paid_leaf(c, "nova"):
		var marks: Dictionary = c.told
		await Kit.steps(self, 36)
		var at := foot_of(me)
		t.check(c.wet_at(at), "the owner stands on the spring")
		pairs_of(m).touch("lightning", "spark", at, 0.0, Vector3.INF, null, 1)
		t.check(marks.get("shocked") == me and c.left_for(me) < c.budget, "the enemy's current finds the owner on a connected cell")
		pairs_of(m).touch("ice", "cold", at)
		me.torso.bleed = 1.7
		await Kit.steps(self, 26)
		t.check(marks.has("frozen") and marks.has("slips") and not c.wet_at(at), "wet cells became real slippery ice")
		t.check(me.torso.bleed > 0.0 and not marks.has("mended"), "no healing from frozen roots")
	await Kit.close(self, m)


func test_walking_out_ends_the_weed_not_a_second_claim() -> void:
	var m := await duel()
	await lane(m, 6.5, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ORDER], "bolt", f.torso.global_position)
	if paid_leaf(c, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return marks.has("weed")), "an enemy contacts duckweed"):
			var id := f.get_instance_id()
			var start := foot_of(f)
			var g: Node = c.knots[id]
			t.check(float(g.look.slow) > 0.7 and float(g.look.slow) < 1.0 and marks.has("soaked"), "light drag, never a hard lock")
			f.teleport(start + Vector3.FORWARD * 3.5, true)
			await Kit.steps(self, 20)
			t.check(g.done and c.knots.is_empty(), "dry boots escape")
			f.teleport(start, true)
			await Kit.steps(self, 20)
			t.check(c.wet_at(start) and c.knots.is_empty() and c.rooted.has(id) and not marks.has("mended"), "no repeated claim or hostile healing")
	await Kit.close(self, m)


func test_sap_coat_closes_only_one_cut() -> void:
	var m := await lab_match(BOOK.healing_spring)
	await lane(m, 5.8, 5.0)
	var me := m.wizard(0).f
	me.torso.bleed = 1.74
	me.by_name.shinL.bleed = 2.23
	var c := await cast_pair(m, BOOK[ORDER], "imbue", me.torso.global_position, 0.16)
	if paid_leaf(c, "imbue"):
		t.check(c.told.get("mended") == 1 and me.torso.bleed == 0.0 and me.by_name.shinL.bleed > 0.0, "the nearest wound closes once")
		t.check(c.coat > 0.0 and not c.told.has("paid_off") and c.pool.cells.is_empty(), "wet sap waits on the body without a free floor spring")
		if is_instance_valid(Matter.current):
			t.check(float(Matter.current.read(me.torso).wet) > 0.0, "the cool sap actually wets the robe")
	await Kit.close(self, m)
