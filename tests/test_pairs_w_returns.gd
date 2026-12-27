extends "res://tests/pair_attacker_kit.gd"


func test_only_the_triggering_creature_gets_the_optical_contact() -> void:
	for id: String in ["flare", "rainbow"]:
		await coat_reply(id)
	await coat_reply("rainbow", "gone")


func test_radial_replies_reach_a_live_attacker() -> void:
	for id: String in ["heat_mirage", "scrapwind", "sunstone"]:
		await coat_reply(id, "area")


func test_spall_imbue_requires_a_stone_face() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await coat_in_room(d, a, BOOK.spall)
	if not t.check(is_instance_valid(c) and c.coat > 0.0 and c.lasting and c.ev.mana_before > c.ev.mana_after, "paid Spall in the zone budget"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	d.wizard.f.untouchable = false
	d.strike(a, "earth", 0.4)
	d.yard.hits.drain()
	t.check(notes.has("shed") and c.coat > 0.0 and not notes.has("flaked"), "a blow cannot conjure a mineral face")
	var hand: VoxelPart = c.casting_arm()
	if not t.check(is_instance_valid(hand), "the wand arm is present"):
		await shut(d)
		return
	var slab := StaticBody3D.new()
	slab.collision_layer = VoxelPart.LAYER_WORLD
	slab.collision_mask = 0
	slab.set_meta(&"material", "wood")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.20
	shape.shape = sphere
	slab.add_child(shape)
	d.yard.add_child(slab)
	slab.global_position = hand.global_position + hand.global_position.direction_to(d.wizard.tip()) * 0.68
	await Kit.steps(self, 12)
	t.check(c.coat > 0.0 and not notes.has("flaked"), "wood cannot feed the palm")
	slab.set_meta(&"material", "stone")
	slab.global_position = hand.global_position + hand.global_position.direction_to(d.wizard.tip()) * 0.68
	t.check(await until(HZ, func(): return notes.has("palm") and notes.has("flaked")), "real stone gives the charged hand a flake")
	await shut(d)


func test_a_new_flare_wall_checks_the_ward_before_its_first_flash() -> void:
	var m := await _pair_match("flare")
	await lane(m, 5.2)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[1]
	var hand := 1 - ci.wand_hand()
	ci.press(hand)
	await Kit.steps(self, 22)
	t.check(DuelWard.held(m.wizard(1)), "the pane faces the caster")
	var foot := f.torso.global_position.slide(UP)
	var c := await cast_pair(m, BOOK.flare, "wall", foot - Vector3.RIGHT * 0.61)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "paid screen"):
		var notes: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return notes.has("spark")), "the panel actually flashes")
		t.check(notes.has("ward") and not notes.has("paid_off"), "the pane took the physical crossing")
		t.check(not notes.has("flash") and not pairs_of(m).blinded(f), "no first-frame blind through the same pane")
		t.check(not preload("res://scripts/duel/pairs/flare_reveal.gd").marked(f), "no outline from the blocked panel")
	ci.unpress(hand)
	await Kit.close(self, m)
