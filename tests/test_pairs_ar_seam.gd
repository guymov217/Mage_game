extends "res://tests/boil_kit.gd"
const ID := "ar_seam"


func test_paid_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], "Blood then Size")
	await forms_on_a_man([ID])


func test_trial() -> void:
	await forms_on_a_beast([ID])
	await blood_beast(ID)
	await boil_director_contact(ID)


func test_defense() -> void:
	await from_the_other_seat([ID])
	await boil_ward(ID)


func test_choices() -> void:
	await boil_choice("blood+size")


func test_real_rival_hits_the_coat() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still","pairs_both_seats":true})
	await lane(m, 1.61, 5.0)
	var enemy := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "imbue", enemy.torso.global_position, 0.16)
	if boil_paid(c, ID, "imbue"):
		var marks: Dictionary = c.told
		var victims := []
		c.body_affected.connect(func(who: Fighter): victims.append(who.get_instance_id()))
		await rival_casts(m, ["square"])
		var incoming: CastEvent = m.casters[1].last_event
		t.check(incoming != null and incoming.spec.subject == "earth" and incoming.mana_before > incoming.mana_after, "actual paid incoming stone")
		t.check(await until(HZ, func(): return marks.has("opened")) and marks.has("shed"), "a real attack triggers the edge")
		t.eq(victims, [enemy.get_instance_id()], "one return to its sender")
	await Kit.close(self, m)
