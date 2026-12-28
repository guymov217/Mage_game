extends "res://tests/kiln_kit.gd"
const ID := "fossil"
const ORDER := "earth+alchemy"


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
	await kiln_bot(ORDER)
	await friendly_flue(ID, ORDER)




func test_a_local_stone_fragment_guards_and_cracks() -> void:
	await kiln_greave(ID, false, false)
	await kiln_reverse(ID)
	await payload_deflected(ID, "air")


func test_the_boot_needs_real_stone() -> void:
	for wood: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.62, 5.0)
		var f := m.wizard(1).f
		var spot := foot_of(f)
		if wood:
			kiln_wood(m, spot + UP * 0.041, Vector3(2.71, 0.08, 2.81))
			f.teleport(spot + UP * 0.091, true)
			await Kit.steps(self, 39)
		var c := await cast_pair(m, BOOK[ID], "rune", foot_of(f))
		if windy_paid(c, ID, "rune"):
			var notes: Dictionary = c.told
			if t.check(await until(2 * HZ, func(): return notes.has("stained")), "a live ankle struck"):
				await Kit.steps(self, 7)
				t.eq(notes.has("fused"), not wood, "a fragment binds to stone only")
				if not wood:
					t.check(not RuneTrap.claim_control(f, 0.07), "one control receipt")
					c.unmake(notes.fused, 0.88)
					t.check(notes.has("loose") and not notes.stained.has_meta(&"kiln_skin"), "release without restoring the wound")
		await Kit.close(self, m)


func test_burst_braces_the_caster_before_the_fan() -> void:
	var m := await duel()
	await lane(m, 2.1, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "burst", m.wizard(1).f.torso.global_position)
	if windy_paid(c, ID, "burst"):
		var notes: Dictionary = c.told
		t.check(notes.has("anchored") and c.stains.has(me.get_instance_id()) and not c.struck.has(me.get_instance_id()), "self brace without a self hit")
		await Kit.steps(self, HZ / 2)
		t.check(notes.has("pressure") and not c.struck.has(me.get_instance_id()), "outward reaction remains hostile only")
		await Kit.steps(self, HZ)
		t.check(c.stains[me.get_instance_id()].bond.is_empty(), "anchor times out")
	await Kit.close(self, m)
