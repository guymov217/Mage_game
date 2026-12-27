extends "res://tests/pair_robe_kit.gd"
## Exercise actual directed attacks and the same wound flow used by the
## fighter. Zero delta reads the instantaneous rate without advancing it.


func _current_cut(p: VoxelPart) -> float:
	return p.bleed_step(0.0, 0.0, 0.0, 0.0, 0.0)


func test_chilblain_seals_new_flow_on_contact_until_fire_reaches_the_wearer() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var watch := _watch_sweep(pairs_in(d), d.caster, a, "chilblain", "imbue")
	var c := await coat_in_room(d, a, BOOK.chilblain)
	if not t.check(not watch.is_empty(), "chilblain in DIRECT_SWEEP") \
			or not _paid_sweep(watch, d.caster, c, "chilblain") \
			or not t.check(_story_receipt(c, "chilblain", "imbue") and c.lasting and c.coat > 0.0, "armed sleeve"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var victim := f.get_instance_id()
	var deadline := -1.0
	# Fresh bleed fixtures on independent parts force the coat to react
	# to the hit, instead of relying on automatic treatment at release.
	f.untouchable = false
	for part: String in ["shinL", "shinR"]:
		var limb: VoxelPart = f.by_name[part]
		limb.bleed = 3.6
		t.check(not limb.has_meta(&"chilblain_hold") and _current_cut(limb) > 0.0, part + " exposed before this bite")
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		if not t.check(c.seals.has(victim) and limb.has_meta(&"chilblain_hold") and limb.get_meta(&"chilblain_hold") == c
				and is_zero_approx(_current_cut(limb)), part + " frozen by this paid coating"):
			break
		if deadline < 0.0:
			deadline = float(c.seals[victim].end)
			await Kit.steps(self, 5)
		else:
			t.check(is_equal_approx(float(c.seals[victim].end), deadline), "a second bite cannot extend the seal")
	t.check(notes.has("shed") and notes.get("sealed") == f, "the shell protects its wearer")
	pairs_in(d).touch("fire", "burn", f.torso.global_position)
	t.check(notes.get("heated") == f and c.coat <= 0.0, "heat opens the shell")
	var leg: VoxelPart = f.by_name.shinR
	t.check(leg.bleed > 0.0 and _current_cut(leg) > leg.bleed, "the newly frozen cut surges on thaw")
	t.check(not watch.affected and watch.struck.is_empty() and not notes.has("paid_off"), "no hit to the toad")
	await shut(d)
