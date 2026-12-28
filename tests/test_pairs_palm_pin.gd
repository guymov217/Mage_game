extends "res://tests/gravity_kit.gd"
const Pilot := preload("res://tests/test_school_trawl.gd")
const ID := "palm_pin"
const ORDER := "gravity+telekinesis"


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



func test_warn_step_roof_levitate_and_pay_once() -> void:
	await gravity_warning(ID, ORDER)


func test_original_school_pilot_pins_a_real_wand_side() -> void:
	var pilot := Pilot.new()
	add_child(pilot)
	pilot.t = t
	for mode: String in ["swap", "early", "rescue"]:
		var m := await duel()
		await lane(m, 6.1, 5.0)
		var f := m.wizard(1).f
		var ci: CasterInput = m.inputs[1]
		var original := ci.wand_hand()
		var side := CastBody.side_of(original)
		var fore: VoxelPart = f.arm[side].fore
		var hits := gravity_hits(m, f, ORDER)
		var home := pairs_of(m)
		var before_serial: int = home.serial
		var ev := await pilot._shoot(m, "reverse")
		var c: Node = home.last
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			t.check(c.ev == ev and ev.has_meta(&"unique_pair") and not ev.has_meta(&"palm_cast") and not ev.has_meta(&"trawl_cast") and home.serial == before_serial + 1 and home.row_of(ev).is_empty(), "one paid palm in the duel and no native ticket")
			t.check(marks.has("marker") and hits.is_empty() and not ci.held_from("draw"), "the old hand is targeted during the warning")
			if mode == "early":
				t.check(ci.swap_hand(), "start real swap before the palm lands")
				await Kit.steps(self, HZ)
				t.check(ci.wand_hand() != original and marks.has("switched") and not marks.has("pinned") and hits.is_empty(), "a switched hand cannot be chased")
			else:
				if mode == "swap":
					ci.press(original)
					ci.look(Vector2(39.0, -16.0))
					t.check(ci.drawing, "a real live stroke")
				if t.check(await until(HZ, func(): return marks.has("pinned")), "wand arm pressed"):
					await Kit.steps(self, 2)
					t.check(hits.size() == 1 and hits[0].part == fore and hits[0].h.velocity.y < -1.0, "one downward blow on the correct forearm")
					t.check(marks.get("pinned") == fore and ci.held_from("draw") and not ci.drawing and not ci.held_from("move"), "the pen alone is paused")
					if mode == "swap":
						ci.unpress(original)
						t.check(ci.swap_hand(), "real hand swap during the hold")
						await Kit.steps(self, ceili(Tuning.f("casting.hand_swap_s") * HZ) + 5)
						t.check(ci.wand_hand() != original, "other hand now holds the wand")
					else:
						home.touch("levitation", "bolt", fore.global_position)
						t.check(marks.has("rescued"), "levitation lifts the pressing palm")
					t.check(marks.has("released") and not f.has_meta("palm_pin_" + side) and not ci.held_from("draw"), "the released hand is usable immediately")
					await Kit.steps(self, HZ)
					t.check(hits.size() == 1, "no rebound")
		await Kit.close(pilot, m)
	pilot.free()


func test_school_palm_keeps_the_first_seat_bolt_and_serial() -> void:
	var pilot := Pilot.new()
	add_child(pilot)
	pilot.t = t
	var m := await pilot._room()
	var home := pairs_of(m)
	var lab: Node = m.court.get_node("PartyMagic").lab
	if t.check(is_instance_valid(home) and is_instance_valid(lab), "both routes are mounted in the original lesson"):
		var before: int = home.serial
		var prior: int = lab.serial
		var ev := await pilot._shoot(m, "reverse")
		if t.check(ev != null and ev.slot == 0, "the first seat releases its own paid lesson"):
			var ticket := int(ev.get_meta(&"palm_cast", -1))
			var shot: SolidPieces.Piece = lab.last_body
			t.check(ticket == prior + 1 and lab.serial == ticket and not ev.has_meta(&"trawl_cast"), "one native ticket in the drawn order")
			t.check(is_instance_valid(shot) and shot.cast == ticket and shot.has_meta(&"school_trial"), "the actual school projectile carries the ticket")
			t.check(home.serial == before and not ev.has_meta(&"unique_pair") and home.row_of(ev).is_empty(), "the registry never claims the lesson")
			t.check(lab.launch(ev) and lab.serial == ticket and lab.last_body == shot and ev.get_meta(&"palm_cast", -1) == ticket, "re-entry cannot launch another body")
	await Kit.close(pilot, m)
	pilot.free()
