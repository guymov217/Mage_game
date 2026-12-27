extends "res://tests/life_reply_kit.gd"
## Frost Cocoon's block and next hit are covered by test_pairs_frost_cocoon.


func test_spring_breeze_reaches_the_biter() -> void:
	await life_reply("spring_breeze", "shed")


func test_fan_leaf_strikes_with_a_pod() -> void:
	await life_reply("fan_leaf", "pod")


func test_rime_hoop_returns_a_chill() -> void:
	await life_reply("rime_hoop", "chilled")


func test_wound_root_cuts_the_biter() -> void:
	await life_reply("wound_root", "cut")


func test_razorleaf_keeps_the_rescue_after_a_bite() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var watch := _watch_sweep(pairs_in(d), d.caster, a, "razorleaf", "imbue")
	var c := await coat_in_room(d, a, BOOK.razorleaf)
	if not t.check(not watch.is_empty(), "razorleaf in DIRECT_SWEEP") \
			or not _paid_sweep(watch, d.caster, c, "razorleaf") \
			or not t.check(_life_coat_receipt(c, "razorleaf") and c.lasting and c.coat > 0.0, "armed sleeve"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	f.untouchable = false
	d.strike(a, "earth", 0.4)
	d.yard.hits.drain()
	t.check(notes.has("shed") and c.coat > 0.0 and not notes.has("spent"), "the bite only strips the outer skin")
	# Supply a real timed grip as a fixture after the bite. The toad
	# does not cast a binding spell. Only the normal coat can free it.
	var ends := []
	var grip: Variant = c.hold(f, foot_of(f), 0.85, {"slow":0.42})
	if t.check(is_instance_valid(grip) and grip.is_in_group(&"pair_grips"), "a live restraint"):
		grip.ended.connect(func(why: String): ends.append(why))
		if t.check(await until(HZ / 3, func(): return not ends.is_empty()), "the restraint ended before its timeout"):
			t.check(ends == ["rescued"] and notes.get("rescued") == f and notes.get("spent") == f, "only this wearer was freed once")
			t.check(f.slow_timer <= 0.0 and not RuneTrap.claim_control(f, 0.1), "freedom without another control claim")
	t.check(not watch.affected and watch.struck.is_empty() and not notes.has("paid_off"), "no invented retaliation")
	await shut(d)
