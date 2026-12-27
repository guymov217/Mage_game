extends "res://tests/seed_bed_kit.gd"
const BATCH := ["cautery"]


func test_cautery_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.cautery), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire+life")
	await forms_on_a_man(BATCH)


func test_cautery_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("cautery")


func test_cautery_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await seed_ward("cautery")


func test_cautery_bot_choice() -> void:
	await seed_choice("fire+life")


func test_cautery_dry_and_wet_ally() -> void:
	for wet: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.7, 5.0)
		var f := m.wizard(1).f
		f.set_meta(&"duel_side", 0)
		f.set_meta(&"duel_players", 4)
		var a := f.torso
		var b := RuneTrap.shins_of(f)[0] as VoxelPart
		a.artery = 1.0
		b.bleed = 2.0
		b.fracture = 1
		if wet:
			Matter.current.wet_part(a, 1.0)
		var c := await cast_pair(m, BOOK.cautery, "bolt", a.global_position)
		if seed_paid(c, "cautery", "bolt"):
			var marks: Dictionary = c.told
			var hits: Dictionary = c.struck
			await Kit.steps(self, HZ)
			t.check(hits.is_empty() and not marks.has("paid_off") and not marks.has("gripped"), "no ally push, blow or bind")
			t.eq(b.fracture, 1, "heat never repairs bone")
			if wet:
				t.check(marks.has("wet") and not marks.has("sealed") and a.artery > 0.0 and b.bleed > 0.0, "water prevents both seals")
			else:
				t.check(int(marks.get("sealed", 0)) == 2 and marks.has("singe") and a.artery == 0.0 and b.bleed == 0.0, "two wounds seared in one paid contact")
		await Kit.close(self, m)


func test_cautery_foe_tradeoff_and_fire_escape() -> void:
	var m := await duel()
	await lane(m, 5.3, 5.0)
	var f := m.wizard(1).f
	f.torso.artery = 1.0
	var c := await cast_pair(m, BOOK.cautery, "bolt", f.torso.global_position)
	if seed_paid(c, "cautery", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("gripped")), "a standing opponent is caught"):
			var knot: Node = c.grips[0]
			t.check(marks.has("paid_off") and marks.has("sealed") and f.torso.artery == 0.0, "enemy also gains the seal")
			t.check(knot.burning and knot.left <= Tuning.f("life.grip_s") * Tuning.f("combo.payload_share") + 0.001, "short burn-off only")
			pairs_of(m).touch("fire", "bolt", knot.anchor + Vector3.UP * 0.12)
			t.check(knot.done and marks.get("released") == "burnt", "a separate flame frees the feet immediately")
			t.check(float(c._given[f.get_instance_id()]) <= c.budget, "one impact allowance")
	await Kit.close(self, m)


func test_cautery_water_turns_the_flying_ball() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK.cautery, "bolt", m.wizard(1).f.torso.global_position)
	if seed_paid(c, "cautery", "bolt") and t.check(not c.thrown.is_empty(), "a swept fireball"):
		var p: SolidPieces.Piece = c.thrown[0]
		var start := p.vel.normalized()
		var marks: Dictionary = c.told
		pairs_of(m).touch("water", "bolt", p.pos + Vector3.BACK * 0.12)
		t.check(marks.has("deflected") and p.vel.normalized().dot(start) < 0.97, "the moving ball changes direction")
		await Kit.steps(self, HZ)
		t.check(not marks.has("gripped") and not marks.has("sealed"), "wet impact cannot bind or seal")
	await Kit.close(self, m)


func test_cautery_warm_coat_keeps_searing_new_cuts() -> void:
	var m := await lab_match(BOOK.cautery, {"foe":"still"})
	await lane(m, 5.2, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK.cautery, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if seed_paid(c, "cautery", "imbue"):
		var p := f.torso
		p.bleed = 1.0
		tap_coat(m, p)
		var marks: Dictionary = c.told
		t.check(await until(30, func(): return marks.has("shed") and marks.has("sealed")), "coil answers the first hit")
		var first := int(marks.get("sealed", 0))
		p.artery = 1.0
		t.check(await until(30, func(): return int(marks.get("sealed", 0)) > first and p.artery == 0.0), "a second fresh cut is treated too")
		t.check(marks.has("singe") and not marks.has("paid_off"), "each seal has a cost and never shoves the caster")
	await Kit.close(self, m)


func test_warm_coat_treats_the_wearer_after_a_real_creature_blow() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, a, BOOK.cautery)
	if seed_paid(c, "cautery", "imbue") and t.check(c.coat > 0.0 and c.lasting, "real armed coat"):
		var marks: Dictionary = c.told
		var affected := []
		c.body_affected.connect(func(target: Fighter): affected.append(target.get_instance_id()))
		f.untouchable = false
		var before := int(marks.get("sealed", 0))
		f.torso.bleed = 1.7
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		t.check(marks.has("shed") and int(marks.get("sealed", 0)) == before, "the actual blow precedes the seal")
		t.check(await until(24, func(): return int(marks.get("sealed", 0)) > before), "a real bleeding cut is sealed")
		t.check(f.torso.bleed <= 0.001 and marks.has("singe") and c.coat > 0.0, "each wound is seared and the warm coat remains")
		t.check(affected.is_empty() and c.struck.is_empty() and not marks.has("paid_off"), "a restorative coat does not splash a bystander")
	await shut(d)
