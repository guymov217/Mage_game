extends "res://tests/pair_wave_kit.gd"
## The standard moving-beast sweep skips Imbue. Exercise the real body
## hook, a hostile hit with no caster slot and its delayed return.
func story_coat(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var ci := d.yard.caster
	look(d, a.pos())
	var c: Node
	var symbols: Array = BOOK[id]
	var recipe := {"symbols": symbols, "ending": "imbue", "noise": 0.0, "size": 0.16, "speed": 1.2,
		"comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	for i in 32:
		var pen := HookPen.new(first_hand + i)
		pen.body = ci.cam.unproject_position(f.torso.global_position)
		var path := pen.draw(recipe)
		var shift := path.crosshair - path.points[0]
		for j in path.points.size():
			path.points[j] += shift
		var preview := d.caster.recognizer.recognize(path, d.caster.read_opts())
		if preview.quality != RecognitionResult.Quality.CLEAN or preview.ending != "imbue" or preview.glyphs.map(func(g): return g.symbol) != symbols:
			continue
		await draw(d.yard, path, ci.wand_hand())
		if ci.charged():
			d.caster.drop_charge("dropped")
		await Kit.steps(self, 3)
		if is_instance_valid(pairs_in(d).last) and pairs_in(d).last.spec.form == "imbue":
			c = pairs_in(d).last
			break
		await Kit.steps(self, 38)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after and c.coat > 0.0, "a paid coat made from a real object"):
		var told: Dictionary = c.told
		var expected := d.player().direction_to(a.pos())
		f.untouchable = false
		t.check(d.strike_at(a.pos(), "earth", 0.4), "the creature delivered its own hit")
		d.yard.hits.drain()
		t.check(told.has("burst_coat") and c.coat <= 0.0 and c.thrown.is_empty() and c.struck.is_empty(), "coat consumed with no nested blow")
		if t.check(await until(HZ, func(): return told.has("charges")), "one return from the unnumbered creature blow"):
			t.check(told.charges == 1 and (told.aim as Vector3).dot(expected) > 0.82, "follows incoming direction rather than guessing a seat")
	await shut(d)
