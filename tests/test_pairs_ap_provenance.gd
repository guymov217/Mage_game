extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_bone_porter_bolt_credit() -> void:
	await _bolt_credit("bone_porter")


func test_bone_porter_ward_credit() -> void:
	await _guarded_credit("bone_porter")


func test_bone_porter_farther_attacker() -> void:
	await _crowded("bone_porter", "returned")


func test_behemoth_bolt_credit() -> void:
	await _bolt_credit("behemoth")


func test_behemoth_ward_credit() -> void:
	await _guarded_credit("behemoth")


func test_behemoth_farther_attacker() -> void:
	await _crowded("behemoth", "returned")


func test_waxing_bolt_credit() -> void:
	await _bolt_credit("waxing")


func test_waxing_ward_credit() -> void:
	await _guarded_credit("waxing")


func test_waxing_farther_attacker() -> void:
	await _crowded("waxing", "returned")


func test_felled_tree_bolt_credit() -> void:
	await _bolt_credit("felled_tree")


func test_felled_tree_ward_credit() -> void:
	await _guarded_credit("felled_tree")


func test_felled_tree_farther_attacker() -> void:
	await _crowded("felled_tree", "returned")


func test_spark_fork_bolt_credit() -> void:
	await _bolt_credit("spark_fork")


func test_spark_fork_ward_credit() -> void:
	await _guarded_credit("spark_fork")


func test_spark_fork_farther_attacker() -> void:
	await _crowded("spark_fork", "returned")


func test_hanging_lens_bolt_credit() -> void:
	await _bolt_credit("hanging_lens")


func test_hanging_lens_ward_credit() -> void:
	await _guarded_credit("hanging_lens")


func test_hanging_lens_farther_attacker() -> void:
	await _crowded("hanging_lens", "returned")


func test_ap_delivers_once_to_the_real_receiver() -> void:
	for id: String in ["bone_porter","behemoth","waxing","felled_tree","spark_fork","hanging_lens"]:
		await _ap_receiver(id,false)


func test_ap_no_control_arc_or_summon_if_the_target_changes_sides() -> void:
	for id: String in ["bone_porter","behemoth","waxing","felled_tree","spark_fork","hanging_lens"]:
		await _ap_receiver(id,true)


func _ap_impacts(sd: SoundDirector, start: int, target: int) -> Array:
	var heard := []
	for event: Dictionary in sd.events_log.slice(start):
		var who := String(event.who)
		if who.begins_with("impact:") and who.ends_with(":" + str(target)) and String(event.ev).ends_with(".impact"):
			heard.append(who + "|" + String(event.ev))
	return heard


func _ap_receiver(id: String, claim: bool) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var home := pairs_in(d)
	var w := _watch_sweep(home,d.caster,a,id,"bolt")
	var sd := d.yard.sound
	if not t.check(is_instance_valid(sd), id + " needs sound for the receipt check"):
		await shut(d)
		return
	var first_sound := sd.events_log.size()
	var expected := ["impact:%d:%d|spell.%s.impact" % [d.caster.wizard.f.slot, a.get_instance_id(), GlyphBank.school_of(BOOK[id][1])]]
	var effects := []
	var observed := []
	var captured := {}
	var electric := id in ["felled_tree","spark_fork"]
	# The lightning-first order may already reach the toad on the first
	# physics step. Arm the witness before drawing, not after cast_at.
	home.child_entered_tree.connect(func(actor: Node) -> void:
		if actor.get_instance_id() == int(w.get("release",0)):
			captured["waiting"] = actor._receipts.waiting if id in ["bone_porter","behemoth"] else actor._measure_hits.waiting
			captured["notes"] = actor.told
			actor.body_affected.connect(func(f: Fighter): effects.append(f.get_instance_id())))
	home.said.connect(func(actor: Node, event: String) -> void:
		if actor.get_instance_id() == int(w.get("release",0)) and event == "pressure":
			observed.append(actor.told.pressure))
	d.impact_landed.connect(func(h: HitEvent, beast: Creature, part: VoxelPart, result: Dictionary, trial: int) -> void:
		if beast != a or trial != w.trial or result.is_empty() or not captured.has("waiting"):
			return
		for original: HitEvent in captured.waiting:
			var q: Dictionary = captured.waiting[original]
			var receipt: Dictionary = original.get_meta(&"forge_arrival",{})
			if q.f != a or receipt.get("trial") != trial or receipt.get("target") != w.target:
				continue
			captured["ticket"] = receipt
			captured["heard"] = _ap_impacts(sd,first_sound,a.get_instance_id())
			captured["limb"] = part
			captured["pending"] = receipt.status == 0 and effects.is_empty() and not captured.notes.has("pressure")
			if electric:
				captured["wire"] = original
				captured["charge"] = h.charge_e
				captured["before"] = float(Matter.current.read(part).charge)
			if claim:
				a.memory["summoner"] = d.caster.wizard.f.slot
			return)
	var c := await cast_at(d,a,BOOK[id])
	if not _paid_in_room(d,c,w,id,"bolt") or not t.check(await until(HZ*2,func(): return captured.has("ticket")), id + " real trial reaches the receiver"):
		await shut(d)
		return
	await Kit.steps(self,8)
	var notes: Dictionary = captured.notes
	var heard := _ap_impacts(sd,first_sound,a.get_instance_id())
	t.check(captured.heard == expected and heard == expected, id + " one payload sound on this body, before the rider and none added after it, heard " + str([captured.heard,heard]))
	t.check(captured.pending and captured.ticket.status == 1 and captured.ticket.get("receiver") == captured.limb, id + " one event, same section, paid after the director")
	t.check(w.struck.has(w.target) and a.last_spell_id == w.trial and a.visual.cell_count() < w.before, id + " real physical hit before the change")
	if electric:
		var delta := float(Matter.current.read(captured.limb).charge) - float(captured.before)
		t.check(is_zero_approx(float(captured.charge)),id + " no premature charge")
		t.check(absf(delta) < 0.01 and is_zero_approx(float(captured.wire.charge_e)) if claim else delta > 0.0 and delta <= float(captured.wire.charge_e) + 0.001,id + " a single confirmed deposit, observed " + str(delta))
	if claim:
		t.check(not w.affected and effects.is_empty() and observed.is_empty(),id + " no second recoil after a change of allegiance")
		for key: String in ["pressure","paid_off","bare","rose","sized","measured","depth","scale_hit","hop_m","limp","giant","link_limp","bone_size"]:
			t.check(not notes.has(key),id + " did not issue " + key + " for an ally")
		t.check(not a.has_meta(&"measure_owner"),id + " no residual mass change")
		a.memory.erase("summoner")
	else:
		t.check(w.affected and effects == [w.target] and observed == [w.target],id + " one and only one paid rider")
	await shut(d)


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev, label + " recognised and credited to this hand"):
		return false
	return t.check(_story_receipt(c, id, form), label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(2 * HZ, func(): return _sweep_loss(w, a))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String, signature: String) -> void:
	var d := await room("alchemy_toad")
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0, id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	await Kit.steps(self, 3)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + axis * 1.43)
	if not t.check(is_instance_valid(enemy) and enemy != near_ and enemy.alive and near_.alive and d.active.has(near_)
			and d.player().distance_to(near_.pos()) < d.player().distance_to(enemy.pos()), id + " bystander is closer"):
		await shut(d)
		return
	var reach := 1.84
	if not t.check(c.brushes(enemy, d.player(), reach) != null and c.brushes(near_, d.player(), reach) != null,
			id + " both within reach"):
		await shut(d)
		return
	var far_w := {"trial": w.trial, "before": enemy.visual.cell_count(), "target": enemy.get_instance_id(),
		"struck": w.struck, "affected": false, "lost": 0}
	var victims := []
	c.body_affected.connect(func(body: Fighter) -> void:
		victims.append(body.get_instance_id())
		if body.get_instance_id() == far_w.target:
			far_w.affected = true)
	enemy.died.connect(func(body: Fighter, _why: String) -> void:
		_sweep_loss(far_w, body as Creature))
	var direct := []
	var notes: Dictionary = c.told
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, _result: Dictionary) -> void:
		if body == f and h.school == "earth":
			direct.append(CoatOrigin.coat_hit(h, h.point)))
	f.untouchable = false
	d.strike(enemy, "earth", 0.4)
	d.yard.hits.drain()
	t.check(direct.size() == 1 and CoatOrigin.coat_from(enemy, direct[0]) and not CoatOrigin.coat_from(near_, direct[0])
			and w.struck.is_empty() and victims.is_empty(), id + " one real attacker before any reply")
	var removed := await until(HZ, func(): return _sweep_loss(far_w, enemy))
	t.check(removed and notes.get(signature, -1) == far_w.target and notes.get("pressure", -1) == far_w.target, "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1]):
			events.append(h))
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var sd := m.court.sound
	if not t.check(is_instance_valid(sd), id + " needs sound for the Ward check"):
		ci.unpress(1 - ci.wand_hand())
		await Kit.close(self,m)
		return
	var first_sound := sd.events_log.size()
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(_story_receipt(c, id, "bolt") and paid.size() == 1 and paid[0] == c.ev and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt"):
		var notes: Dictionary = c.told
		var strikes: Dictionary = c.struck
		var taps := []
		c.body_affected.connect(func(f: Fighter): taps.append(f.get_instance_id()))
		await Kit.steps(self, HZ)
		t.check(notes.has("ward") and not notes.has("paid_off") and not notes.has("pressure") and not strikes.has(own.get_instance_id()) and taps.is_empty() and events.is_empty(),
			id + " cannot land across a correctly facing Ward, seen " + str(notes.keys()))
		t.check(_ap_impacts(sd,first_sound,own.slot).is_empty(),id + " no body impact sound through a facing Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
