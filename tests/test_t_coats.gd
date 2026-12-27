extends "res://tests/pair_contact_kit.gd"


func test_shadow_coats_take_a_real_creature_hit() -> void:
	for id: String in ["rolling_smoke", "snuffer", "hood_down", "shadow_stake", "blind_hem", "dark_slit"]:
		await story_contact(id, false, "burst_coat" if id == "dark_slit" else "shed")


func test_shadow_replies_ignore_unowned_impacts() -> void:
	for id: String in ["shadow_stake", "blind_hem", "dark_slit"]:
		await story_contact(id, true, "burst_coat" if id == "dark_slit" else "shed")


func test_shared_razor_returns_on_a_later_step() -> void:
	for id: String in ["cleaver", "frostbite", "glass_cut", "jetcut", "searing", "wet_line"]:
		await story_contact(id, false, "burst_coat")
		await story_contact(id, true, "burst_coat")
	await story_contact("cleaver", false, "burst_coat", true)
	await story_contact("dark_slit", false, "burst_coat", true)


func test_held_and_unheld_bodies_are_distinct() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var grip := Forms.coat_grab(a, d.player())
	var hand := Forms.coat_grab(f, d.player())
	var empty := Forms.coat_grab(null, d.player())
	t.check(Forms.coat_from(a, grip) and not Forms.coat_from(f, grip), "a creature owns its own grab")
	t.check(Forms.coat_from(f, hand) and not Forms.coat_from(a, hand), "a wizard owns his own grab")
	t.check(not Forms.coat_from(a, empty) and not Forms.coat_from(f, empty), "a missing holder has no target")
	await shut(d)


func contact_effect(id: String, marks: Dictionary, cast: Node) -> void:
	match id:
		"rolling_smoke":
			t.check(marks.has("front") and marks.has("pressure"), "the impact launches a real smoke front")
		"snuffer":
			t.check(marks.has("snuff"), "the wearer sheds a pocket")
		"shadow_stake":
			t.check(marks.has("puff") or (is_instance_valid(cast) and cast.palms.size() == 1), "one palm or a puff when the shadow is missing")
		"blind_hem":
			t.check(marks.has("nick"), "the return cut leaves a nick")
		"dark_slit":
			t.check(marks.has("slit") and marks.has("caught") and marks.has("stain"), "one slit and a dark cut on the attacker")
