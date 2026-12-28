extends "res://tests/kiln_kit.gd"
const ID := "daub"
const ORDER := "alchemy+water"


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




func test_a_whole_piece_sags_off() -> void:
	await kiln_greave(ID, true, true)
	await kiln_reverse(ID)
	await arc_bead(ID)


func test_no_free_cover_real_rubble_and_one_hit() -> void:
	for mode: String in ["empty", "fire", "ice", "strip"]:
		var m := await duel()
		await lane(m, 8.5, 5.0)
		var a := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
		var c := await cast_pair(m, BOOK[ID], "bolt", a)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("marker")), "bead touches the active floor"):
				await Kit.steps(self, 2)
				t.check(c.slabs.is_empty(), "empty paving cannot become a berm")
				if mode != "empty":
					var spot: Vector3 = notes.marker
					var chip := hour_stone(m, spot + Vector3.FORWARD * 0.63 + UP * 0.12)
					if t.check(await until(HZ / 2, func(): return notes.has("packed")), "one loose pickup packs"):
						var q: Dictionary = c.slabs[0]
						var b: Breakable = q.b
						var at: Vector3 = q.at + UP * 0.46
						t.check(b.kind == "clay" and b.collision_layer != 0 and not chip.is_in_group(&"ammo") and c.wet_at(at), "actual wet cover and unique rubble lease")
						if mode == "strip":
							c.unmake(at, 0.5)
						else:
							pairs_of(m).touch(mode, "bolt", at)
							t.check(q.hard and not c.wet_at(at), "fired or frozen cover stops conducting")
							var d: Vector3 = c.flat_aim()
							SpellPhysics.bolt({"cast":954,"school":"earth","caster":m.wizard(0).f,
								"from":at - d * 0.94,"to":at,"size":1,"draw":false,"speed":16.0,"J":22.0})
							t.check(await until(HZ, func(): return notes.has("pottery")), "incoming bolt breaks that section")
						await Kit.steps(self, 5)
						t.check(notes.get("unpacked") == chip and chip.is_in_group(&"ammo") and not chip.has_meta(&"hour_debris"), "same pickup and no hidden copy")
						t.check(not is_instance_valid(b) or b.broken, "cover removed")
		await Kit.close(self, m)


func test_three_paid_shallow_arcs() -> void:
	var m := await duel()
	await lane(m, 5.52, 5.0)
	var c := await cast_pair(m, BOOK[ID], "burst", m.wizard(1).f.torso.global_position)
	if windy_paid(c, ID, "burst"):
		t.check(c.thrown.size() == 3 and c.thrown.all(func(p): return p.g > 0.0 and not p.can_sever), "three separate lobbed beads")
	await Kit.close(self, m)
