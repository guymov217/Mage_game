extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const ASMark := preload("res://scripts/duel/pairs/payoff.gd")
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_battlement_bolt_credit() -> void:
	await _bolt_credit("battlement")


func test_battlement_ward_credit() -> void:
	await _guarded_credit("battlement")


func test_battlement_farther_attacker() -> void:
	await _crowded("battlement", "returned")


func test_moraine_bolt_credit() -> void:
	await _bolt_credit("moraine")


func test_moraine_ward_credit() -> void:
	await _guarded_credit("moraine")


func test_moraine_farther_attacker() -> void:
	await _crowded("moraine", "returned")


func test_inflate_bolt_credit() -> void:
	await _bolt_credit("inflate")
	for refuse in [false,true]:
		await _arcane_lens("inflate","bolt",refuse)
		await _arcane_lens("inflate","nova",refuse)


func test_inflate_ward_credit() -> void:
	await _guarded_credit("inflate")


func test_inflate_farther_attacker() -> void:
	await _crowded("inflate", "returned")


func test_amber_hem_bolt_credit() -> void:
	await _bolt_credit("amber_hem")


func test_amber_hem_ward_credit() -> void:
	await _guarded_credit("amber_hem")


func test_amber_hem_farther_attacker() -> void:
	await _crowded("amber_hem", "returned")


func test_echo_scale_bolt_credit() -> void:
	await _bolt_credit("echo_scale")


func test_echo_scale_ward_credit() -> void:
	await _guarded_credit("echo_scale")


func test_echo_scale_farther_attacker() -> void:
	await _crowded("echo_scale", "returned")


func test_plummet_bulk_bolt_credit() -> void:
	await _bolt_credit("plummet_bulk")


func test_plummet_bulk_ward_credit() -> void:
	await _guarded_credit("plummet_bulk")


func test_plummet_bulk_farther_attacker() -> void:
	await _crowded("plummet_bulk", "returned")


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
		var mark := child as ASMark
		if mark != null and is_instance_valid(mark.f) and mark.f.get_instance_id() == target_id:
			marks.append({"part": mark.origin_part.get_instance_id() if is_instance_valid(mark.origin_part) else 0,
				"point":mark.impact_at()}))
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(2 * HZ, func(): return _sweep_loss(w, a))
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
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, _result: Dictionary) -> void:
		if body == f and h.school == "earth":
			direct.append(CoatOrigin.coat_hit(h, h.point)))
	f.untouchable = false
	d.strike(enemy, "earth", 0.4)
	d.yard.hits.drain()
	t.check(direct.size() == 1 and CoatOrigin.coat_from(enemy, direct[0]) and not CoatOrigin.coat_from(near_, direct[0])
			and w.struck.is_empty() and victims.is_empty(), id + " one real attacker before any reply")
	var removed := await until(HZ, func(): return _sweep_loss(far_w, enemy))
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
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1]):
			events.append(h))
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 23)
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
			t.check(not notes.has("ward") and notes.get("paid_off") == own and strikes.has(own.get_instance_id()) and taps == [own.get_instance_id()] and not events.is_empty(),
				id + " reaches the open side of the real Ward, seen " + str(notes.keys()))
		else:
			t.check(notes.has("ward") and not notes.has("paid_off") and not strikes.has(own.get_instance_id()) and taps.is_empty() and events.is_empty(),
				id + " cannot land across a correctly facing Ward, seen " + str(notes.keys()))
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


# Observe only this wizard, paid order and actual event. SolidPieces
# runs at priority 5 and HitQueue at 10. Reject that one queued strike
# after collision, then restore vulnerability as soon as it is drained.
class LensWitness extends Node:
	var hits: HitQueue
	var target: Fighter
	var caster_slot: int
	var order: String
	var refuse: bool
	var replay := false
	var wound: HitEvent
	var section: VoxelPart
	var serial := -1
	var mass := 0.0
	var initial := Vector3.ZERO
	var landed := 0
	var blocked := false

	func _physics_process(_dt: float) -> void:
		if wound != null or not is_instance_valid(target) or not is_instance_valid(hits):
			return
		for row: Dictionary in hits._q:
			if row.f != target or row.ev.caster_id != caster_slot or row.ev.get_meta(&"pair","") != order:
				continue
			if row.ev.has_meta(&"time_echo") != replay:
				continue
			wound = row.ev
			section = row.part
			serial = int(row.cast)
			mass = section.mass
			initial = target.torso.global_position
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


func _arcane_lens(id: String, form: String, refuse: bool) -> void:
	var m := await lab_match(BOOK[id], {"foe":"still"})
	await lane(m, 2.54 if form == "nova" else 7.31, 5.0)
	var f := m.wizard(1).f
	var w := LensWitness.new()
	w.hits = m.court.hits
	w.target = f
	w.caster_slot = m.wizard(0).f.slot
	w.order = "size+arcane"
	w.refuse = refuse
	w.process_physics_priority = w.hits.process_physics_priority - 1
	m.court.add_child(w)
	w.hits.landed.connect(w.read)
	var c := await cast_pair(m, BOOK[id], form, f.torso.global_position)
	var label := id + " " + form + (" refused" if refuse else " accepted")
	if not t.check(_story_receipt(c,id,form), label + " paid drawing"):
		await Kit.close(self,m)
		return
	var key := f.get_instance_id()
	var actor_id := c.get_instance_id()
	var cast_no := int(c.cast_id)
	var notes: Dictionary = c.told
	var moved: Dictionary = c.displaced if id == "inflate" else {}
	var effects := []
	c.body_affected.connect(func(who: Fighter): effects.append(who.get_instance_id()))
	var seen := await until(2*HZ,func(): return w.landed == 1)
	f.untouchable = false
	if not t.check(seen and w.serial == cast_no and w.blocked == refuse and w.wound.get_meta(&"measured_cast",0) == actor_id,
			label + " same caster, projectile or front, limb and queue outcome"):
		await Kit.close(self,m)
		return
	if refuse:
		# The moving surface still crosses this now vulnerable wizard.
		await Kit.steps(self,HZ/2)
		t.check(effects.is_empty() and not notes.has("pressure") and not notes.has("paid_off")
				and not notes.has("bound_part") and not f.has_meta(&"measure_owner") and is_equal_approx(w.section.mass,w.mass)
				and not moved.has(key) and not notes.has("eased") and (form != "bolt" or not notes.has("sphere")),
				label + " no premature or delayed physical effect")
	else:
		t.check(effects == [key] and notes.get("pressure",0) == key, label + " one confirmed response")
		await Kit.steps(self,HZ/3)
		t.check(float(moved.get(key,0.0)) > 0.0 and f.torso.global_position.x > w.initial.x + 0.03
				and not f.has_meta(&"measure_owner"), label + " moves the body without weighing it down")
	t.eq(w.landed,1,label + " only one contact")
	await Kit.close(self,m)


func test_battlement_denied_limb_cannot_resize() -> void:
	await _denied_bolt("battlement", 7.0, "wearer")


func test_moraine_denied_hit_cannot_start_a_clearing_pass() -> void:
	await _denied_bolt("moraine", 8.9, "rolling")


func test_amber_denied_hit_cannot_start_a_clock() -> void:
	await _denied_bolt("amber_hem", 5.43, "snap")


func test_echo_denied_hit_cannot_schedule_a_replay() -> void:
	await _denied_bolt("echo_scale", 4.16, "recorded")


func test_echo_denied_second_hit_cannot_apply_another_impulse() -> void:
	await _denied_bolt("echo_scale", 4.16, "replay", true)


func test_plummet_denied_drop_cannot_weigh_down_a_wizard() -> void:
	await _denied_bolt("plummet_bulk", 6.0, "ballast")


func _denied_bolt(id: String, gap: float, mark: String, replay := false) -> void:
	var m := await lab_match(BOOK[id], {"foe":"still"})
	await lane(m, gap, 5.0)
	var f := m.wizard(1).f
	var probe := LensWitness.new()
	probe.hits = m.court.hits
	probe.target = f
	probe.caster_slot = m.wizard(0).f.slot
	probe.order = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	probe.refuse = true
	probe.replay = replay
	probe.process_physics_priority = probe.hits.process_physics_priority - 1
	m.court.add_child(probe)
	probe.hits.landed.connect(probe.read)
	var body_mass := Knockback.body_mass(f)
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if not t.check(_story_receipt(c, id, "bolt"), id + " released from this hand"):
		await Kit.close(self, m)
		return
	var serial := int(c.cast_id)
	var notes: Dictionary = c.told
	var responses := []
	c.body_affected.connect(func(target: Fighter): responses.append(target.get_instance_id()))
	if replay:
		if not t.check(await until(HZ, func(): return notes.has("recorded")), "first hit landed and recorded the point"):
			await Kit.close(self, m)
			return
		var centre: Vector3 = notes.recorded
		await Kit.steps(self, HZ/4)
		f.teleport(Vector3(centre.x, 0.0, centre.z), true)
	var attempted := await until(2*HZ, func(): return probe.landed > 0)
	f.untouchable = false
	if t.check(attempted and probe.serial == serial and probe.blocked, id + " refused the exact queued contact"):
		await Kit.steps(self, HZ)
		t.eq(probe.landed, 1, id + " one refusal")
		t.check(not notes.has(mark), id + " no physical consequence after a refused contact")
		if replay:
			t.check(notes.has("rang") and notes.has("paid_off"), "the accepted first hit still opens its delayed footprint")
		else:
			t.check(responses.is_empty() and not notes.has("paid_off") and not notes.has("pressure"),
				id + " no delayed response")
			t.check(is_equal_approx(Knockback.body_mass(f), body_mass) and not f.has_meta(&"measure_owner")
				and not f.has_meta(&"ord_drop_mass") and not f.has_meta(&"ord_heavy_drop")
				and not f.has_meta(&"hour_grip"), id + " no lingering load or local slow")
	await Kit.close(self, m)
