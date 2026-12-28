extends "res://tests/pair_robe_kit.gd"
## A real bite followed by matter loss on the attacking creature.
## Danger to robes or a note about recoil does not prove this running
## Director credited the exact cast at the point that lost material.


func _physical_reply(id: String, signature: String, gap := 1.44) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var watch := _watch_sweep(pairs_in(d), d.caster, a, id, "imbue")
	var c := await coat_in_room(d, a, BOOK[id])
	if not t.check(not watch.is_empty(), id + " missing from DIRECT_SWEEP") \
			or not _paid_sweep(watch, d.caster, c, id + " coat") \
			or not t.check(_story_receipt(c, id, "imbue") and c.lasting and c.coat > 0.0, id + " armed"):
		await shut(d)
		return
	var key := a.get_instance_id()
	var notes: Dictionary = c.told
	var axis := a.brain.gaze_axis().slide(UP).normalized()
	f.teleport(a.pos().slide(UP) + axis * gap, true)
	await Kit.steps(self, 3)
	if not t.check(int(watch.trial) > 0 and not watch.affected and watch.struck.is_empty()
			and a.visual.cell_count() == int(watch.before), id + " creature intact until contact"):
		await shut(d)
		return
	var hits := []
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _p: VoxelPart, _result: Dictionary) -> void:
		if body == f and h.school == "earth":
			hits.append(preload("res://scripts/duel/pairs/pair_forms.gd").coat_hit(h, h.point).beast))
	f.untouchable = false
	d.strike(a, "earth", 0.4)
	d.yard.hits.drain()
	t.check(hits == [key] and notes.has("shed") and not watch.affected and watch.struck.is_empty(),
		id + " one real bite precedes the deferred response")
	var lost := await until(HZ, func(): return _sweep_loss(watch, a))
	t.check(lost and watch.struck.has(key) and notes.get("paid_off") == a,
		"%s requires its own physical reply to this creature, trial %d, cells %d, marks %s" % [id, watch.trial, watch.lost, notes.keys()])
	t.check(notes.has(signature), id + " expected " + signature)
	if id in ["blood_scent", "bruise_bleed"]:
		t.check(is_instance_valid(c) and c.coat > 0.0 and c.struck.has(key), "the fist stays coated but remembers this target")
	else:
		t.check(not is_instance_valid(c) or c.coat <= 0.0, id + " spends one response")
	print("BODY-RETURN ", id, " trial ", watch.trial, " cells ", watch.lost, " ", notes.keys())
	await shut(d)


func test_red_crust_returns_a_blade() -> void:
	await _physical_reply("red_crust", "grab_cut")


func test_blood_scent_uses_the_real_attacker() -> void:
	await _physical_reply("blood_scent", "knuckles")


func test_bruise_bleed_counters_a_bite_with_the_knuckles() -> void:
	await _physical_reply("bruise_bleed", "knuckles")


func test_impale_replies_to_the_biting_limb() -> void:
	await _physical_reply("impale", "caught")


func test_pry_replies_without_an_imaginary_weapon() -> void:
	await _physical_reply("pry", "rebutted", 1.37)


func test_keystone_return_reaches_the_biter() -> void:
	await _physical_reply("keystone_return", "shed")


func test_supercool_catches_the_attacking_part() -> void:
	await _physical_reply("supercool", "seized", 1.42)
