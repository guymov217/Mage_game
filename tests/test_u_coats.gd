extends "res://tests/pair_contact_kit.gd"


func test_necromancy_coats_take_a_real_creature_hit() -> void:
	for id: String in ["pyre", "emberhold", "undertide", "keelbone", "backstop", "bellows"]:
		await story_contact(id)


func test_bone_replies_do_not_attach_to_a_bystander() -> void:
	for id: String in ["pyre", "emberhold", "undertide"]:
		await story_contact(id, true)


func contact_effect(id: String, marks: Dictionary, _cast: Node) -> void:
	match id:
		"pyre":
			t.check(marks.has("bare") or marks.has("raised") or marks.has("no_room"), "the pyre sought real bone")
		"emberhold":
			t.check(not marks.has("raised") and not marks.has("hug"), "the plates answer without a free skeleton")
		"undertide":
			t.check(marks.get("soaked") == marks.paid_off and (marks.has("pool") or marks.has("no_room")),
				"a wet answer tries to plant the pool at the aggressor")
		"keelbone":
			t.check(marks.get("soaked") == marks.paid_off and not marks.has("rose"), "splash only, no free walker")
		"backstop", "bellows":
			t.check(marks.get("pressure") == marks.paid_off, "the counter-gust reaches the creature")
			if id == "bellows":
				t.check(marks.has("breath"), "the cannon breathes outward")
