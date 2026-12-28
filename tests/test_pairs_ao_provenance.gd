extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_ao_floor_traps_wait_for_a_real_step() -> void:
	for id: String in ["rime_puck", "palm_press", "giant_palm", "tailoring"]:
		await _step_from_air(id)


func test_ao_wind_runes_need_a_step_to_launch() -> void:
	for id: String in ["crate_wake", "broad_front"]:
		await _step_from_air(id)


# The paid Rune supplied the actual shell. Deliver two identical
# controlled Earth contacts before the ordinary control timeout.
func _puck_counter(d: CreatureDirector, a: Creature, c: Node) -> void:
	var id := a.get_instance_id()
	if not t.check(a.get_meta(&"ord_puck_skin", null) == c and c.changes.has(id) and c.changes[id].puck, "the real Rune sealed the toad"):
		return
	var cells := int(a.visual.cell_count())
	var receipts := []
	var at := a.torso.global_position
	var axis := d.hand().direction_to(at)
	d.impact_landed.connect(func(h: HitEvent, body: Creature, _p: VoxelPart, result: Dictionary, trial: int) -> void:
		if body == a and trial in [98001, 98002] and h.school == "earth":
			receipts.append(result))
	var stone := SpellSpec.new()
	stone.subject = "earth"
	stone.form = "bolt"
	stone.damage_kind = "blunt"
	stone.size_class = RecognitionResult.Size.MEDIUM
	var load_before := float(a.memory.get("load_kg", 0.0))
	d.projectiles._contact(a, stone, 0.72, at, axis, 98001, {"part":a.part_at(at)})
	if not t.check(receipts.size() == 1, "the first ordinary Earth impact reached the toad"):
		return
	var first: Dictionary = receipts[0]
	t.check(first.get("blocked", false) and first.get("armor_mat") == "ice" and first.get("removed", []).is_empty() and is_zero_approx(float(first.dmg)), "the shell paid for the blunt strike")
	t.check(c.told.has("shell_cracked") and not c.changes.has(id) and not a.has_meta(&"ord_puck_skin") and not a.has_meta(&"measure_owner"), "impact ends the actual slide immediately")
	t.check(a.visual.cell_count() == cells and a.last_cells.is_empty() and a.pending_hit.is_empty(), "no fresh wound or stale crater after the crack")
	t.check(is_equal_approx(float(a.memory.get("load_kg", 0.0)), load_before), "no stone lodged in the uninjured joint")
	d.projectiles._contact(a, stone, 0.72, at, axis, 98002, {"part":a.part_at(at)})
	t.check(float(a.memory.get("load_kg", 0.0)) > load_before, "the next stone lodges now the shell is gone")
	t.check(receipts.size() == 2 and not receipts[1].get("blocked", false) and a.visual.cell_count() < cells, "the identical next strike reaches the body")


func _step_from_air(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "rune")
	var c := await cast_at(d, a, BOOK[id], "rune")
	if not _paid_in_room(d, c, w, id, "rune"):
		await shut(d)
		return
	# Keep the first landing friendly while the real hand's seal arms.
	a.memory["summoner"] = c.source.slot
	var armed := await until(2 * HZ, func(): return is_instance_valid(c) and not c.trap.is_empty() and c.age >= float(c.trap.arm))
	if not t.check(armed and not w.affected and not c.told.has("sprung"), id + " ally left the floor rune armed"):
		await shut(d)
		return
	a.memory.erase("summoner")
	var floor_at: Vector3 = c.trap.at
	var delta := (floor_at - a.torso.global_position).slide(Vector3.UP)
	var low := INF
	for p: VoxelPart in a.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			low = minf(low, p.global_position.y - p.half_ext.y)
	delta.y = floor_at.y + 0.04 - low
	var feet := {}
	for p: VoxelPart in a.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			feet[p] = p.global_position + delta
			p.global_position = feet[p] + Vector3.UP * 1.49
	t.check(not a.in_air() and not c.afloat(a).is_empty() and c.flat_gap(a, floor_at) <= c.trap.r, id + " physically above the rune with no player jump timer")
	# Pass both landing observations, then restore the same body to
	# standing height inside the very same horizontal disk.
	await Kit.steps(self, 4)
	var held: bool = is_instance_valid(c) and not c.trap.is_empty() and not c.trap.has("landing") and not c.told.has("sprung")
	if not t.check(held and not c.afloat(a).is_empty() and not w.affected and not w.struck.has(w.target), id + " no expenditure or attack through empty air"):
		await shut(d)
		return
	for p: VoxelPart in feet:
		p.global_position = feet[p]
	t.check(c.afloat(a).is_empty(), id + " real underside on the floor")
	var notes: Dictionary = c.told
	var hit := await until(3 * HZ, func(): return _sweep_loss(w, a))
	t.check(hit and notes.get("sprung") == a and notes.get("pressure") == w.target, id + " landing spent the same rune and removed this creature's own cells")
	if id == "rime_puck" and hit and t.check(is_instance_valid(a) and a.alive and is_instance_valid(c), "both shell and wearer remain for a real counter"):
		_puck_counter(d, a, c)
	await shut(d)


func test_crate_wake_bolt_credit() -> void:
	await _bolt_credit("crate_wake")


func test_crate_wake_ward_credit() -> void:
	await _guarded_credit("crate_wake")


func test_crate_wake_farther_attacker() -> void:
	await _crowded("crate_wake", "returned")


func test_broad_front_bolt_credit() -> void:
	await _bolt_credit("broad_front")


func test_broad_front_ward_credit() -> void:
	await _guarded_credit("broad_front")


func test_broad_front_farther_attacker() -> void:
	await _crowded("broad_front", "returned")


func test_rime_puck_bolt_credit() -> void:
	await _bolt_credit("rime_puck")


func test_rime_puck_ward_credit() -> void:
	await _guarded_credit("rime_puck")


func test_rime_puck_farther_attacker() -> void:
	await _crowded("rime_puck", "returned")


func test_palm_press_bolt_credit() -> void:
	await _bolt_credit("palm_press")


func test_palm_press_ward_credit() -> void:
	await _guarded_credit("palm_press")


func test_palm_press_farther_attacker() -> void:
	await _crowded("palm_press", "returned")


func test_giant_palm_bolt_credit() -> void:
	await _bolt_credit("giant_palm")


func test_giant_palm_ward_credit() -> void:
	await _guarded_credit("giant_palm")


func test_giant_palm_farther_attacker() -> void:
	await _crowded("giant_palm", "returned")


func test_tailoring_bolt_credit() -> void:
	await _bolt_credit("tailoring")


func test_tailoring_ward_credit() -> void:
	await _guarded_credit("tailoring")


func test_tailoring_farther_attacker() -> void:
	await _crowded("tailoring", "returned")


func test_ao_measures_the_resolved_story_receiver_after_its_contact() -> void:
	for id: String in ["crate_wake", "broad_front", "rime_puck", "palm_press", "giant_palm", "tailoring"]:
		await _scale_receiver(id, false)


func test_ao_cannot_spend_a_hit_after_the_receiver_changes_allegiance() -> void:
	for id: String in ["crate_wake", "broad_front", "rime_puck", "palm_press", "giant_palm", "tailoring"]:
		await _scale_receiver(id, true)


func _scale_receiver(id: String, claim: bool) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if not _paid_in_room(d, c, w, id, "bolt"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var effects := []
	var captured := {}
	var observed := []
	var paid := int(c.cast_id)
	var pending: Dictionary = c._cuts.waiting if id == "tailoring" else c._measure_hits.waiting
	c.body_affected.connect(func(who: Fighter): effects.append(who.get_instance_id()))
	c.home.said.connect(func(actor: Node, tag: String) -> void:
		if actor.cast_id == paid and tag == "pressure":
			observed.append(actor.told.pressure))
	d.impact_landed.connect(func(h: HitEvent, beast: Creature, part: VoxelPart, result: Dictionary, trial: int) -> void:
		if beast != a or trial != w.trial or result.is_empty():
			return
		for original: HitEvent in pending:
			var q: Dictionary = pending[original]
			if q.f != a:
				continue
			var receipt: Dictionary = original.get_meta(&"forge_arrival", {})
			if receipt.get("trial") != trial or receipt.get("target") != w.target:
				continue
			captured["ticket"] = receipt
			captured["limb"] = part
			captured["pending"] = receipt.status == 0 and effects.is_empty() and not notes.has("fitted") and not notes.has("pressure")
			if id == "tailoring":
				captured["matched"] = h.has_meta(&"tailor_contact") and h.get_meta(&"tailor_contact") == original and q.get("measured_limb") == part
			elif id != "giant_palm":
				captured["matched"] = receipt.get("receiver") == part
			if id == "palm_press":
				var material := SpellHits.hit_dict(h, part)
				captured["press"] = h.get_meta(&"pair", "") == "telekinesis+size" and h.get_meta(&"depth_k", -1.0) == original.get_meta(&"depth_k") \
					and h.get_meta(&"crush", -1.0) == original.get_meta(&"crush") and float(material.get("palm_axis_k", 1.0)) < 1.0 and not a.last_cells.is_empty()
			if id == "giant_palm":
				captured["press"] = SpellHits.hit_dict(h, part).has("palm_axis_k")
			if id in ["giant_palm", "palm_press"]:
				captured["pushed"] = h.school == "telekinesis" and h.has_meta(&"mark_motion") \
					and not a.last_knock.get("tk", true) and a.reactor().grip_state.is_empty()
			if id == "rime_puck":
				captured["heat"] = h.heat
				captured["cold"] = float(Matter.current.read(part).cold)
			if claim:
				# The physical hit already happened. Only the later
				# resize, recoil, cargo and frost are still undecided.
				a.memory["summoner"] = c.source.slot
			return)
	if not t.check(await until(2 * HZ, func(): return captured.has("ticket")), id + " paid queue reached the exact room contact"):
		await shut(d)
		return
	await Kit.steps(self, 8)
	t.check(captured.pending and captured.ticket.status == 1 and captured.limb.fighter == a, id + " the hit was accepted after the director returned")
	t.check(w.struck.has(w.target) and a.last_spell_id == w.trial and a.visual.cell_count() < w.before, id + " original real cell loss is preserved")
	if id != "giant_palm":
		t.check(captured.matched, id + " the receiver matches the director’s original part")
	if id in ["giant_palm", "palm_press"]:
		t.check(captured.pushed and a.reactor().grip_state.is_empty(), id + " a physical impact without an automatic victim grab")
		t.check(captured.has("press") and bool(captured.get("press", false)) == (id == "palm_press"), id + " only the actual pellet carries the paid crater into Story")
	if id == "rime_puck":
		var delta := float(Matter.current.read(captured.limb).cold) - float(captured.cold)
		t.check(is_zero_approx(float(captured.heat)), "no frost deposited before confirmation")
		t.check(absf(delta) < 0.04 if claim else delta > 0.86 and delta <= 1.001, "only one accepted layer of cold, observed " + str(delta))
	if claim:
		t.check(not w.affected and effects.is_empty() and observed.is_empty(), id + " the new ally receives no secondary recoil")
		for key: String in ["pressure", "paid_off", "puck", "creak", "measured", "scale_hit", "pellet", "slab", "hoisted", "unbuckled", "fitted"]:
			t.check(not notes.has(key), id + " did not grant " + key + " after the change")
		t.check(not a.has_meta(&"measure_owner") and not a.has_meta(&"tailor_coat"), id + " no stale weight lease")
		a.memory.erase("summoner")
	else:
		t.check(effects == [w.target] and observed == [w.target], id + " one accepted response")
		if id == "tailoring":
			t.check(notes.has("fitted") and a.has_meta(&"tailor_coat"), "the actual edge can now fit the living toad")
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
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
