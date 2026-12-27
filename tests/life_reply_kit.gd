extends "res://tests/pair_robe_kit.gd"
## Complements the identity and wrong-origin tests in pair_contact_kit.
## Keep the paid release before start() and require real matter leaving
## the same creature, credited to that cast, after its own Director hit.


func _life_coat_receipt(c: Node, id: String) -> bool:
	return is_instance_valid(c) and c.ev.stroke != null and c.spec.form == "imbue" and c.home.room.spent(c.ev) \
			and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) \
			and c.ev.mana_after < c.ev.mana_before


func life_reply(id: String, signature: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var watch := _watch_sweep(pairs_in(d), d.caster, a, id, "imbue")
	var c := await coat_in_room(d, a, BOOK[id])
	if not t.check(not watch.is_empty(), id + " missing from DIRECT_SWEEP") \
			or not _paid_sweep(watch, d.caster, c, id + " coat") \
			or not t.check(_life_coat_receipt(c, id) and c.lasting and c.coat > 0.0, id + " armed"):
		await shut(d)
		return
	var key := a.get_instance_id()
	var notes: Dictionary = c.told
	var axis := a.brain.gaze_axis().slide(UP).normalized()
	f.teleport(a.pos().slide(UP) + axis * 1.44, true)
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
	t.check(hits == [key] and c.coat <= 0.0 and not watch.affected and watch.struck.is_empty(),
		id + " one real bite consumes the coat before its response")
	var lost := await until(HZ, func(): return _sweep_loss(watch, a))
	t.check(lost and watch.struck.has(key) and notes.get("paid_off") == a,
		"%s requires its own physical reply to this creature, trial %d, cells %d, marks %s" % [id, watch.trial, watch.lost, notes.keys()])
	t.check(notes.has(signature), id + " expected " + signature)
	print("LIFE-RETURN ", id, " trial ", watch.trial, " cells ", watch.lost, " ", notes.keys())
	await shut(d)
