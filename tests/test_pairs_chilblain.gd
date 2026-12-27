extends "res://tests/pair_contact_kit.gd"
const BATCH := ["chilblain"]


func _paid(c: Node, form: String) -> bool:
	if not t.check(is_instance_valid(c) and c.ev.stroke != null and c.home.room.spent(c.ev)
			and c.spec.form == form and c.spec.subject == "ice" and c.spec.payload == "blood", "paid chilblain " + form):
		return false
	return t.check(c.ev.mana_after < c.ev.mana_before and c.ev.blood_debt <= 0.0, "Ice pays mana")


func test_chilblain_every_form_in_a_duel() -> void:
	t.eq(Pairs.forms_of(BOOK.chilblain), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "ice+blood in order")
	await forms_on_a_man(BATCH)


func test_chilblain_every_form_on_a_moving_toad() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("chilblain")


func test_chilblain_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.chilblain)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("sealed") and not marks.has("paid_off"), "Ward intercepts the whole cast")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_chilblain_bot_reads_the_visible_lane() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "wide book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "first look has a delay")
		var seen: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(seen.has("drawing") and seen.has("ward"), "real opponent visible"):
			var axis := ((seen.pos as Vector3) - (me.pos as Vector3)).normalized()
			seen.merge({"vel": axis * 4.0, "pos": me.pos + axis * 9.0, "airborne": false,
				"ward": false, "open_cut": true, "down": false, "drawing": false}, true)
			t.eq(_choice(m, me, seen), "bolt", "allow for the flight to a running target")
			seen.vel = Vector3.ZERO
			seen.drawing = true
			seen.pos = me.pos + axis * 5.0
			t.eq(_choice(m, me, seen), "beam", "intercept a nearby pen")
			seen.pos = me.pos + axis * 2.3
			seen.vel = axis * 4.0
			t.eq(_choice(m, me, seen), "burst", "use the short fan in reach")
			seen.ward = true
			t.eq(_choice(m, me, seen), "", "respect a raised Ward")
			seen.ward = false
			seen.open_cut = false
			t.eq(_choice(m, me, seen), "", "a clean opponent cannot bleed double")
			seen.open_cut = true
			seen.airborne = true
			t.eq(_choice(m, me, seen), "burst", "the fan can still reach the open wound")
	await Kit.close(self, m)


func _choice(m: DuelMatch, me: Dictionary, seen: Dictionary, forms := []) -> String:
	for row: Dictionary in m.bot._pairs.reasons(me, seen, forms):
		if row.pair == "ice+blood":
			t.check(not row.get("instant", false), "travelled dart")
			return row.form
	return ""


func _flow(p: VoxelPart) -> float:
	return p.bleed_step(0.0, 0.0, 0.0, 0.0, 0.0)


func test_chilblain_a_shared_thaw_ticks_twice_and_expires_normally() -> void:
	var m := await duel()
	await lane(m, 6.3, 5.0)
	var f := m.wizard(1).f
	var a: VoxelPart = f.by_name.shinL
	var b: VoxelPart = f.by_name.shinR
	var c := await cast_pair(m, BOOK.chilblain, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		a.bleed = 1.28
		b.artery = 0.53
		a.set_meta(&"razor_wet_until", VoxelPart.clock() + 5.0)
		if t.check(await until(HZ, func(): return marks.has("sealed")), "the shard seals its victim"):
			t.check(a.has_meta(&"chilblain_hold") and b.has_meta(&"chilblain_hold"), "all open wounds carry their own seals")
			t.check(not a.has_meta(&"razor_wet_until"), "the frozen cut cannot stack the wet crescent's multiplier")
			var flow := a.bleed
			var arterial := b.artery
			var before := f.blood
			await Kit.steps(self, HZ / 3)
			t.check(is_zero_approx(_flow(a)) and is_zero_approx(_flow(b)) and is_equal_approx(a.bleed, flow)
				and is_equal_approx(b.artery, arterial) and f.blood >= before - 0.001, "real drain and clotting paused together")
			if t.check(await until(3 * HZ, func(): return marks.has("thawed")), "all seals thaw on the clock"):
				t.check(marks.has("expired") and is_equal_approx(_flow(a), 2.0 * a.bleed)
					and is_equal_approx(_flow(b), 2.0 * b.artery), "both rates double on one tick")
				pairs_of(m).touch("life", "", a.global_position)
				t.check(not marks.has("mended") and a.bleed > 0.0, "the special rescue window ends at thaw")
				var last := f.blood
				await Kit.steps(self, HZ / 4)
				t.check(f.blood < last and a.bleed <= flow and b.artery <= arterial, "the body actually loses blood, no stored bonus")
				t.check(await until(2 * HZ, func(): return not a.has_meta(&"chilblain_hold")), "bounded thaw window")
				t.check(not b.has_meta(&"chilblain_hold") and is_equal_approx(_flow(a), a.bleed)
					and is_equal_approx(_flow(b), b.artery), "ordinary clotting and drain remain")
	await Kit.close(self, m)


func test_chilblain_a_fresh_stab_alone_never_surges() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.chilblain, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("pierced")), "first wound"):
			await Kit.steps(self, 3)
			var p: VoxelPart = marks.pierced
			if p.bleed + p.artery > 0.0:
				t.check(p.has_meta(&"chilblain_hold") and _flow(p) == 0.0, "the new stab freezes")
				pairs_of(m).touch("fire", "burn", f.torso.global_position)
				t.check(marks.has("heated") and is_equal_approx(_flow(p), p.bleed + p.artery), "heat brings back only normal flow")
			else:
				t.check(not marks.has("sealed"), "whole cloth creates no imaginary wound")
	await Kit.close(self, m)


func test_life_heals_while_frozen_and_a_new_cut_cannot_be_peeled() -> void:
	var m := await duel()
	await lane(m, 6.3, 5.0)
	var f := m.wizard(1).f
	var a: VoxelPart = f.by_name.shinL
	var b: VoxelPart = f.by_name.forearmR
	var c := await cast_pair(m, BOOK.chilblain, "bolt", f.torso.global_position)
	if _paid(c, "bolt"):
		var marks: Dictionary = c.told
		a.bleed = 1.32
		b.bleed = 0.75
		if t.check(await until(HZ, func(): return marks.has("sealed")), "two real rates"):
			b.open_wound(Vector3.ZERO, UP, false)
			t.check(not c.peel_cut(b) and is_equal_approx(_flow(b), b.bleed), "older seal cannot strip a newer cut")
			pairs_of(m).touch("life", "", a.global_position)
			t.check(marks.has("mended") and is_zero_approx(a.bleed) and not a.has_meta(&"chilblain_hold"), "Life closes the frozen wound")
			await Kit.steps(self, 3 * HZ)
			t.check(a.bleed == 0.0 and not b.has_meta(&"chilblain_hold"), "no saved wound is ever written back")
	await Kit.close(self, m)


func test_beam_release_or_body_heat_thaws_before_the_timer() -> void:
	for warm: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.9, 5.0)
		var f := m.wizard(1).f
		var p: VoxelPart = f.by_name.shinL
		p.bleed = 2.9
		var c := await cast_pair(m, BOOK.chilblain, "beam", f.torso.global_position)
		if _paid(c, "beam"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ / 3, func(): return marks.has("sealed")), "the beam entered the wound"):
				t.check(is_zero_approx(_flow(p)), "the beam pauses flow")
				if warm:
					pairs_of(m).touch("fire", "burn", f.torso.global_position)
				else:
					m.court.caster.unpress(m.court.caster.wand_hand())
				t.check(await until(HZ / 5, func(): return marks.has("heated" if warm else "released")), "thaw follows the actual interruption")
				t.check(is_equal_approx(_flow(p), p.bleed * 2.0), "brief surge on either release")
				c.retire()
				t.check(not p.has_meta(&"chilblain_hold") and is_equal_approx(_flow(p), p.bleed), "early retirement removes the modifier")
		m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.close(self, m)


func test_chilblain_gamble_is_on_the_caster() -> void:
	for form: String in ["imbue", "nova"]:
		var m := await lab_match(BOOK.chilblain, {"foe": "still"}) if form == "imbue" else await duel()
		await lane(m, 2.0, 5.0)
		var me := m.wizard(0).f
		var limb: VoxelPart = me.by_name.shinL
		limb.bleed = 3.6
		var c := await cast_pair(m, BOOK.chilblain, form, m.wizard(1).f.torso.global_position, 0.16 if form == "imbue" else 0.23)
		if _paid(c, form):
			t.check(c.told.get("sealed") == me and _flow(limb) == 0.0, "own wound held")
			if form == "imbue":
				t.check(c.coat > 0.0 and c.struck.is_empty(), "defensive coat only")
			pairs_of(m).touch("fire", "burn", me.torso.global_position)
			t.check(c.told.get("heated") == me and is_equal_approx(_flow(limb), 2.0 * limb.bleed), "own thaw carries a risk")
		await Kit.close(self, m)


func test_chilblain_fire_melts_a_flying_shard() -> void:
	var m := await duel()
	await lane(m, 7.9, 5.0)
	var c := await cast_pair(m, BOOK.chilblain, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c, "bolt") and t.check(not c.thrown.is_empty(), "one real projectile"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("fire", "burn", p.pos)
		await Kit.steps(self, HZ)
		t.check(marks.has("melted") and not marks.has("pierced") and not marks.has("sealed"), "no damage after a melt")
	await Kit.close(self, m)
