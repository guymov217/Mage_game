extends "res://tests/pair_robe_kit.gd"
## A real creature-room hit with a second, closer toad in reach. The
## retaliatory contact is separate from any area flash or travelling gust.
const ReplyForms := preload("res://scripts/duel/pairs/pair_forms.gd")


func coat_reply(id: String, mode := "direct") -> void:
	var d := await room("alchemy_toad")
	var first: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, first, BOOK[id])
	if not t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after
			and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
			and c.spec.form == "imbue" and c.coat > 0.0 and c.lasting, id + " paid Imbue in the zone budget"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var struck: Dictionary = c.struck
	var axis := first.brain.gaze_axis().slide(UP).normalized()
	f.teleport(first.pos().slide(UP) + axis * 1.15, true)
	await Kit.steps(self, 3)
	var attacker := first
	var direct := mode in ["direct", "gone"]
	if direct:
		var at := d.player().slide(UP) + UP * first.pos().y + axis * 1.47
		attacker = d.spawn("alchemy_toad", at)
		if not t.check(is_instance_valid(attacker) and first != attacker and d.active.has(first), id + " two live toads"):
			await shut(d)
			return
		t.check(d.player().distance_to(first.pos()) < d.player().distance_to(attacker.pos()), id + " bystander is closer")
		t.check(c.brushes(first, d.player(), 1.8) != null and c.brushes(attacker, d.player(), 1.8) != null, id + " both in reach")
	var shooter := attacker.get_instance_id()
	var bystander := first.get_instance_id()
	var receipts := []
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, _result: Dictionary) -> void:
		if body == f and h.school == "earth":
			receipts.append(ReplyForms.coat_hit(h, h.point)))
	f.untouchable = false
	if mode == "anonymous":
		t.check(d.strike_at(d.player() + UP * 2.0, "earth", 0.4), id + " falling rock reaches the coat")
	else:
		d.strike(attacker, "earth", 0.4)
	d.yard.hits.drain()
	t.eq(receipts.size(), 1, id + " one incoming blow")
	t.check(c.coat <= 0.0 and struck.is_empty() and not notes.has("paid_off"), id + " paid response waits for the queue")
	if direct and not receipts.is_empty():
		t.check(ReplyForms.coat_from(attacker, receipts[0]) and not ReplyForms.coat_from(first, receipts[0]), id + " the attacker has its own identity")
	if mode == "gone":
		d.defeat(attacker, false)
	if mode in ["gone", "anonymous"]:
		await Kit.steps(self, 18)
		t.check(struck.is_empty() and not notes.has("paid_off"), id + " no fallback onto the bystander")
	elif t.check(await until(HZ, func(): return notes.has("paid_off")), id + " a real return contact"):
		t.check(notes.paid_off == attacker and struck.has(shooter), id + " struck the creature that hit the wizard")
		if direct:
			t.check(not struck.has(bystander), id + " never hit the nearer toad")
	await shut(d)
