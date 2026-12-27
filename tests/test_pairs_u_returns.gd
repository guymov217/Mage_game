extends "res://tests/pair_attacker_kit.gd"
## Two live creatures, one ordinary blow and one paid Imbue. The first
## contact is checked independently of later walking, burns and splashes.


func test_u_targeted_coats_keep_the_farther_attackers_identity() -> void:
	for id: String in ["pyre", "emberhold", "undertide"]:
		await _u_reply(id, "target")


func test_u_targeted_coats_never_choose_a_neighbour_for_a_stray_blow() -> void:
	for id: String in ["pyre", "emberhold", "undertide"]:
		await _u_reply(id, "stray")


func test_u_keelbone_splashes_both_sides_but_obeys_the_local_radius() -> void:
	await _u_reply("keelbone", "splash")
	await _u_reply("keelbone", "outside")


func test_u_gusts_follow_the_incoming_line_even_without_a_named_source() -> void:
	for id: String in ["backstop", "bellows"]:
		await _u_reply(id, "cone")
		await _u_reply(id, "reverse")


func _u_witness(c: Node, a: Creature) -> Dictionary:
	var state := {"trial": c.trial_id, "before": a.visual.cell_count(), "target": a.get_instance_id(),
		"struck": c.struck, "affected": false, "lost": 0, "contacts": 0}
	c.body_affected.connect(func(body: Fighter) -> void:
		if body.get_instance_id() == state.target:
			state.affected = true
			state.contacts += 1)
	a.died.connect(func(body: Fighter, _cause: String) -> void:
		_sweep_loss(state, body as Creature))
	return state


func _u_reply(id: String, mode: String) -> void:
	var d := await room("alchemy_toad")
	var nearby: Creature = d.active[0]
	var me := d.wizard.f
	var label := id + " " + mode
	var pen := d.caster
	var first := pen.events.size()
	var c := await coat_in_room(d, nearby, BOOK[id])
	var paid := []
	for ev: CastEvent in pen.events.slice(first):
		if ev.mana_before - ev.mana_after + ev.blood_debt > 0.0:
			paid.append(ev)
	if not t.check(is_instance_valid(c) and paid.size() == 1 and paid[0] == c.ev and c.ev.stroke != null
			and c.trial_id > 0 and d.projectiles.event_for(c.trial_id) == c.ev and c.ev.mana_before > c.ev.mana_after
			and c.spec.subject == GlyphBank.school_of(BOOK[id][0]) and c.spec.payload == GlyphBank.school_of(BOOK[id][1])
			and c.spec.form == "imbue" and c.coat > 0.0 and c.lasting, label + " exact paid coat"):
		await shut(d)
		return
	var cone := mode in ["cone", "reverse"]
	var axis := nearby.brain.gaze_axis().slide(UP).normalized()
	# Give the nearer toad clearance behind a cone's launch point.
	me.teleport(nearby.pos().slide(UP) + axis * (1.96 if cone else 1.24), true)
	await Kit.steps(self, 3)
	var forward := 2.48 if cone else 1.78
	var radius := float(c.cfg.coat_m)
	if mode == "outside":
		forward = radius + 2.1
	var distant := d.spawn("alchemy_toad", d.player().slide(UP) + UP * nearby.pos().y + axis * forward)
	if not t.check(is_instance_valid(distant) and distant != nearby and d.active.has(nearby)
			and nearby.alive and distant.alive and d.player().distance_to(nearby.pos()) < d.player().distance_to(distant.pos()),
			label + " two living toads with a closer neighbour"):
		await shut(d)
		return
	var near_w := _u_witness(c, nearby)
	var far_w := _u_witness(c, distant)
	var notes: Dictionary = c.told
	var struck: Dictionary = c.struck
	var blows := []
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, p: VoxelPart, _res: Dictionary) -> void:
		if body == me and h.school == "earth":
			blows.append({"receipt": ReplyForms.coat_hit(h, h.point), "from": p.global_position,
				"axis": (-h.velocity).slide(UP).normalized()}))
	me.untouchable = false
	var stray := mode in ["stray", "reverse"]
	if stray:
		t.check(d.strike_at(nearby.pos() if cone else distant.pos(), "earth", 0.4), label + " unowned blow")
	else:
		d.strike(distant, "earth", 0.4)
	d.yard.hits.drain()
	if not t.check(blows.size() == 1 and c.coat <= 0.0 and notes.has("shed")
			and struck.is_empty() and not notes.has("paid_off"), label + " consume once and wait until after the incoming hit"):
		await shut(d)
		return
	var hit: Dictionary = blows.front()
	t.check(ReplyForms.coat_from(distant, hit.receipt) == (not stray)
			and not ReplyForms.coat_from(nearby, hit.receipt), label + " real provenance")
	var origin: Vector3 = me.torso.global_position if id in ["pyre", "emberhold"] else hit.from
	var inside := []
	for row: Array in c.near(origin, radius):
		inside.append(row[0])
	t.check(nearby in inside and (distant in inside) == (mode != "outside"), label + " measured physical reach")
	if cone:
		var way: Vector3 = hit.axis
		var fwd := (distant.pos() - origin).slide(UP).normalized()
		var back := (nearby.pos() - origin).slide(UP).normalized()
		t.check(way.dot(fwd if not stray else back) > 0.72 and way.dot(back if not stray else fwd) < -0.5,
			label + " toads on opposite sides of the real incoming line")
	var want_near := mode in ["splash", "outside", "reverse"]
	var want_far := mode in ["target", "splash", "cone"]
	if mode == "stray":
		await Kit.steps(self, 20)
	else:
		var reaches := func() -> bool:
			var near_hit := _sweep_loss(near_w, nearby) if want_near else true
			var far_hit := _sweep_loss(far_w, distant) if want_far else true
			return near_hit and far_hit
		t.check(await until(HZ, reaches), "%s needs its own body effect and creature cells lost, near %s far %s" % [label, near_w.lost, far_w.lost])
		if cone:
			await Kit.steps(self, 20)
	t.check(near_w.contacts == int(want_near) and struck.has(near_w.target) == want_near,
		label + " nearer toad, reply count " + str(near_w.contacts))
	t.check(far_w.contacts == int(want_far) and struck.has(far_w.target) == want_far,
		label + " farther toad, reply count " + str(far_w.contacts))
	await shut(d)
