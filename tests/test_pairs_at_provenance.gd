extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const ATMark := preload("res://scripts/duel/pairs/payoff.gd")
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_drawing_well_bolt_credit() -> void:
	await _bolt_credit("drawing_well")


func test_drawing_well_ward_credit() -> void:
	await _guarded_credit("drawing_well")


func test_drawing_well_farther_attacker() -> void:
	await _crowded("drawing_well", "returned")


func test_downbeat_bolt_credit() -> void:
	await _bolt_credit("downbeat")


func test_downbeat_ward_credit() -> void:
	await _guarded_credit("downbeat")


func test_downbeat_farther_attacker() -> void:
	await _crowded("downbeat", "returned")


func test_pitchglass_bolt_credit() -> void:
	await _bolt_credit("pitchglass")


func test_pitchglass_ward_credit() -> void:
	await _guarded_credit("pitchglass")


func test_pitchglass_farther_attacker() -> void:
	await _crowded("pitchglass", "returned")


func test_warp_weft_bolt_credit() -> void:
	await _bolt_credit("warp_weft")


func test_warp_weft_ward_credit() -> void:
	await _guarded_credit("warp_weft")


func test_warp_weft_farther_attacker() -> void:
	await _crowded("warp_weft", "returned")


func test_sleeve_gate_bolt_credit() -> void:
	await _bolt_credit("sleeve_gate")


func test_sleeve_gate_ward_credit() -> void:
	await _guarded_credit("sleeve_gate")


func test_sleeve_gate_farther_attacker() -> void:
	await _crowded("sleeve_gate", "returned")


func test_lens_parade_bolt_credit() -> void:
	await _bolt_credit("lens_parade")


func test_lens_parade_ward_credit() -> void:
	await _guarded_credit("lens_parade")


func test_lens_parade_farther_attacker() -> void:
	await _crowded("lens_parade", "returned")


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
	var home := pairs_in(d)
	var w := _watch_sweep(home, d.caster, a, id, "bolt")
	# Story may deliver to a different section than the flying proxy.
	# Compare the first visible residue with the director's exact hit.
	var target_id := a.get_instance_id()
	var paid_hit := {}
	var marks := []
	d.impact_landed.connect(func(hit: HitEvent, victim: Creature, part: VoxelPart, _res: Dictionary, trial: int):
		if trial > 0 and trial == w.trial and victim.get_instance_id() == target_id and paid_hit.is_empty():
			paid_hit["part"] = part.get_instance_id()
			paid_hit["point"] = hit.point)
	home.child_entered_tree.connect(func(child: Node):
		var mark := child as ATMark
		if mark != null and is_instance_valid(mark.f) and mark.f.get_instance_id() == target_id:
			marks.append({"part": mark.origin_part.get_instance_id() if is_instance_valid(mark.origin_part) else 0,
				"point":mark.impact_at()}))
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await _await_sweep_loss(w, 2 * HZ)
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
		t.check(not paid_hit.is_empty() and not marks.is_empty() and marks[0].part == paid_hit.part
			and marks[0].point.is_finite() and marks[0].point.distance_to(paid_hit.point) < 0.001,
			"%s starts on its own delivered section and point, hit %s, marks %s" % [id, paid_hit, marks])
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
	var coat_id := f.get_instance_id()
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, _result: Dictionary) -> void:
		if body.get_instance_id() == coat_id and h.school == "earth":
			direct.append(CoatOrigin.coat_hit(h, h.point)))
	f.untouchable = false
	d.strike(enemy, "earth", 0.4)
	d.yard.hits.drain()
	t.check(direct.size() == 1 and CoatOrigin.coat_from(enemy, direct[0]) and not CoatOrigin.coat_from(near_, direct[0])
			and w.struck.is_empty() and victims.is_empty(), id + " one real attacker before any reply")
	var removed := await _await_sweep_loss(far_w, HZ)
	t.check(removed and (notes.get("rim") == enemy and notes.get("sender") == enemy if signature == "rim" else notes.get(signature, -1) == far_w.target and notes.get("pressure", -1) == far_w.target), "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var turn_exit := id in ["warp_weft"]
	for turn: bool in ([false, true] if turn_exit else [false]):
		await _one_ward(id, turn_exit, turn)


func _one_ward(id: String, turn_exit: bool, turn: bool) -> void:
	var above := id in ["plummet_bulk"]
	var m := await plain({"book":wide()}) if above else await duel()
	await lane(m, 6.0 if above else 5.9, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var own_id := own.get_instance_id()
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f.get_instance_id() == own_id and h.get_meta(&"pair", "") == GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1]):
			events.append(h))
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 23)
	var pane := DuelWard.of_fighter(own)
	if not t.check(pane != null and pane.up, id+" genuine raised Ward"):
		ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)
		return
	var hp := pane.hp
	var charges := pane.strikes.size()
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
		if turn_exit and t.check(c.marks.size() == 1, "one fixed outlet"):
			gate = c.marks[0].gate
			if turn:
				aim_at(m, c.marks[0].exit)
		await Kit.steps(self, 2 * HZ if above else HZ)
		if turn_exit:
			t.check(gate.get("passes", 0) == 1, "one physical passage")
		if above or (turn_exit and not turn):
			t.check(pane.up and is_equal_approx(pane.hp,hp) and pane.strikes.size()==charges, id+" exposed side does not debit the front pane")
			t.check(not notes.has("ward") and notes.get("paid_off") == own and strikes.has(own.get_instance_id()) and taps == [own.get_instance_id()] and not events.is_empty(),
				id + " reaches the open side of the real Ward, seen " + str(notes.keys()))
		else:
			if t.check(pane.hp < hp and pane.strikes.size()==charges+1, id+" one real pane debit"):
				var debit: Dictionary = pane.strikes[charges]
				t.check(debit.cost>0.0 and debit.at.is_finite() and is_equal_approx(debit.hp,maxf(0.0,hp-float(debit.cost))),
					id+" recorded the physical Ward impact and exact debit")
			t.check(notes.has("ward") and not notes.has("paid_off") and not strikes.has(own.get_instance_id()) and taps.is_empty() and events.is_empty(),
				id + " cannot land across a correctly facing Ward, seen " + str(notes.keys()))
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


# Observe only this wizard, paid order and actual event. SolidPieces
# runs at priority 5 and HitQueue at 10. Reject that one queued strike
# after collision, then restore vulnerability as soon as it is drained.
class ATRefusal extends Node:
	var hits: HitQueue
	var target: Fighter
	var caster_slot: int
	var order: String
	var refuse: bool
	var wound: HitEvent
	var section: VoxelPart
	var serial := -1
	var landed := 0
	var blocked := false

	func _physics_process(_dt: float) -> void:
		if wound != null or not is_instance_valid(target) or not is_instance_valid(hits):
			return
		for row: Dictionary in hits._q:
			if row.f != target or row.ev.caster_id != caster_slot or row.ev.get_meta(&"pair","") != order:
				continue
			wound = row.ev
			section = row.part
			serial = int(row.cast)
			if refuse:
				target.untouchable = true
			break

	func read(h: HitEvent, f: Fighter, limb: VoxelPart, result: Dictionary) -> void:
		if h != wound or f != target or limb != section:
			return
		landed += 1
		blocked = result.is_empty() or result.get("blocked",false)
		if refuse:
			f.untouchable = false


func test_drawing_well_denied_contact() -> void:
	await _denied("drawing_well", 6.47)


func test_downbeat_denied_contact() -> void:
	await _denied("downbeat", 5.1)


func test_pitchglass_denied_contact() -> void:
	await _denied("pitchglass", 8.43)


func test_warp_weft_denied_contact() -> void:
	await _denied("warp_weft", 5.8)


func test_sleeve_gate_denied_contact() -> void:
	await _denied("sleeve_gate", 3.19)


func test_lens_parade_denied_contact() -> void:
	await _denied("lens_parade", 6.12)


func test_well_rejected_field_has_no_late_pull() -> void:
	await _denied("drawing_well", 1.5, "nova")


func test_pitchglass_rejected_nova_cannot_silence() -> void:
	await _denied("pitchglass", 1.5, "nova")


func _denied(id: String, gap: float, form := "bolt") -> void:
	var m := await lab_match(BOOK[id], {"foe":"still"})
	await lane(m, gap, 5.0)
	var f := m.wizard(1).f
	var probe := ATRefusal.new()
	probe.hits = m.court.hits
	probe.target = f
	probe.caster_slot = m.wizard(0).f.slot
	probe.order = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	probe.refuse = true
	probe.process_physics_priority = probe.hits.process_physics_priority - 1
	m.court.add_child(probe)
	probe.hits.landed.connect(probe.read)
	var witness := _watch_sweep(pairs_of(m), m.casters[0], f, id, form)
	var before := Knockback.body_mass(f)
	var c := await cast_pair(m, BOOK[id], form, f.torso.global_position)
	if not _paid_sweep(witness, m.casters[0], c, id) or not t.check(_story_receipt(c,id,form), id+" paid cast"):
		await Kit.close(self,m)
		return
	var serial := int(c.cast_id)
	var notes: Dictionary = c.told
	var attempted := await until(2*HZ, func(): return probe.landed > 0)
	f.untouchable = false
	if t.check(attempted and probe.serial==serial and probe.blocked and witness.struck.has(witness.target),
			id+" same queued strike was refused"):
		await Kit.steps(self,HZ)
		t.eq(probe.landed,1,id+" one controlled refusal")
		t.check(not witness.affected and not notes.has("paid_off") and not notes.has("pressure"),
			id+" no body reply after a refused contact")
		t.check(is_equal_approx(Knockback.body_mass(f),before) and not f.has_meta(&"measure_owner")
			and not f.has_meta(&"ord_sleeve") and not f.has_meta(&"ord_warp_weft"),
			id+" no size, sleeve or movement lease")
		for mark: String in ["pull","hush","staggered","scaled_lane","threaded","announced","scale_hit"]:
			t.check(not notes.has(mark),id+" refusal cannot produce "+mark)
	await Kit.close(self,m)
