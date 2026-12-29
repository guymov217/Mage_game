extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_mirror_puff_bolt_credit() -> void:
	await _bolt_credit("mirror_puff")


func test_mirror_puff_ward_credit() -> void:
	await _guarded_credit("mirror_puff")


func test_mirror_puff_farther_attacker() -> void:
	await _crowded("mirror_puff", "returned")


func test_mute_bolt_credit() -> void:
	await _bolt_credit("mute")


func test_mute_ward_credit() -> void:
	await _guarded_credit("mute")


func test_mute_farther_attacker() -> void:
	await _crowded("mute", "returned")


func test_cloud_pipe_bolt_credit() -> void:
	await _bolt_credit("cloud_pipe")


func test_cloud_pipe_ward_credit() -> void:
	await _guarded_credit("cloud_pipe")


func test_cloud_pipe_farther_attacker() -> void:
	await _crowded("cloud_pipe", "returned")


func test_shade_step_bolt_credit() -> void:
	await _bolt_credit("shade_step")


func test_shade_step_ward_credit() -> void:
	await _guarded_credit("shade_step")


func test_shade_step_farther_attacker() -> void:
	await _crowded("shade_step", "returned")


func test_fog_troupe_bolt_credit() -> void:
	await _bolt_credit("fog_troupe")


func test_fog_troupe_ward_credit() -> void:
	await _guarded_credit("fog_troupe")


func test_fog_troupe_farther_attacker() -> void:
	await _crowded("fog_troupe", "returned")


func test_doppelganger_bolt_credit() -> void:
	await _bolt_credit("doppelganger")


func test_doppelganger_ward_credit() -> void:
	await _guarded_credit("doppelganger")


func test_doppelganger_farther_attacker() -> void:
	await _crowded("doppelganger", "returned")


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
	await _see_exit(id, false)
	if id=="cloud_pipe":
		await _see_exit(id, true)


func _see_exit(id: String, turn: bool) -> void:
	var m := await duel()
	await lane(m, 5.9 if id=="cloud_pipe" else 5.0, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1]):
			events.append(h))
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(_story_receipt(c, id, "bolt") and paid.size() == 1 and paid[0] == c.ev and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt"):
		var notes: Dictionary = c.told
		var strikes: Dictionary = c.struck
		var taps := []
		c.body_affected.connect(func(f: Fighter): taps.append(f.get_instance_id()))
		var gate := {}
		if id=="cloud_pipe" and t.check(c.gates.size()==1,"the exit must be visible before the pulse"):
			gate = c.gates[0]
			if turn:
				aim_at(m,gate.exit)
		await Kit.steps(self, HZ)
		if id=="cloud_pipe" and not turn:
			var uid := own.get_instance_id()
			t.check(not gate.is_empty() and gate.open and not notes.has("ward") and notes.has("paid_off")
					and notes.get("pressure",-1)==uid and strikes.has(uid) and taps==[uid] and events.size()==1,
				"the flank is exposed while guarding the original wand")
		else:
			t.check(notes.has("ward") and not notes.has("paid_off") and not notes.has("pressure") and not strikes.has(own.get_instance_id()) and taps.is_empty() and events.is_empty(),
			id + " cannot land across a correctly facing Ward, seen " + str(notes.keys()))
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
