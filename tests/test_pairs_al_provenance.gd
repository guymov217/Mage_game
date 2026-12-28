extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_bronze_face_bolt_credit() -> void:
	await _bolt_credit("bronze_face")


func test_bronze_face_ward_credit() -> void:
	await _guarded_credit("bronze_face")


func test_bronze_face_farther_attacker() -> void:
	await _crowded("bronze_face", "returned")


func test_bronze_rill_bolt_credit() -> void:
	await _bolt_credit("bronze_rill")


func test_bronze_rill_ward_credit() -> void:
	await _guarded_credit("bronze_rill")


func test_bronze_rill_farther_attacker() -> void:
	await _crowded("bronze_rill", "returned")


func test_clay_bolt_credit() -> void:
	await _bolt_credit("clay")


func test_clay_ward_credit() -> void:
	await _guarded_credit("clay")


func test_clay_farther_attacker() -> void:
	await _crowded("clay", "returned")


func test_daub_bolt_credit() -> void:
	await _bolt_credit("daub")


func test_daub_ward_credit() -> void:
	await _guarded_credit("daub")


func test_daub_farther_attacker() -> void:
	await _crowded("daub", "returned")


func test_fossil_bolt_credit() -> void:
	await _bolt_credit("fossil")


func test_fossil_ward_credit() -> void:
	await _guarded_credit("fossil")


func test_fossil_farther_attacker() -> void:
	await _crowded("fossil", "returned")


func test_petrify_bolt_credit() -> void:
	await _bolt_credit("petrify")


func test_petrify_ward_credit() -> void:
	await _guarded_credit("petrify")


func test_petrify_farther_attacker() -> void:
	await _crowded("petrify", "returned")


func test_bronze_keeps_its_own_wound_during_a_later_room_impact() -> void:
	const Forge := preload("res://scripts/duel/pairs/forge_contact.gd")
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, "bronze_face", "bolt")
	var c := await cast_at(d, a, BOOK.bronze_face)
	if not _paid_in_room(d, c, w, "bronze_face", "bolt"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	# A second event under the same trial is never submitted. It must
	# stay unresolved even while the paid contact is the most recent one.
	var unused := HitEvent.new()
	unused.caster_id = c.source.slot
	var stray := Forge.ticket(c, unused, a, a.torso)
	var landed := await until(2 * HZ, func(): return a.last_spell_id == w.trial and a.visual.cell_count() < int(w.before))
	if t.check(landed and is_instance_valid(c) and c.pending.size() == 1 and not notes.has("pressure"), "first wound precedes the hot plate"):
		var actual: Dictionary = c.pending.front()
		t.check(actual.h != unused and Forge.outcome(c, stray) == 0, "same target and trial cannot pay an unsubmitted contact")
		var first := a.last_spell_id
		# A separate room collision updates the director's public most recent
		# spell. Never write the last ID, the wound, or the receipt in the test.
		d.impact(a, "air", "bolt", 0.08, a.pos(), Vector3.RIGHT)
		t.check(a.alive and a.last_spell_id != first and Forge.outcome(c, actual) == 1, "exact first receipt survives the next contact")
		t.check(await until(HZ / 2, func(): return notes.has("weighted")), "the surviving bronze wound weights its own part")
		t.check(notes.get("weighted") == actual.p and notes.get("pressure") == w.target and w.affected, "one paid response on the recorded limb")
	await shut(d)


func test_fossil_cannot_hit_a_summon_claimed_before_the_queue_drains() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, "fossil", "bolt")
	var c := await cast_at(d, a, BOOK.fossil)
	if not _paid_in_room(d, c, w, "fossil", "bolt"):
		await shut(d)
		return
	var notes: Dictionary = c.told
	var snapshot := {}
	var paid_id := int(c.cast_id)
	# SolidPieces emits this after the actual on_contact callback, while
	# the story room still has to answer the queued impact.
	d.yard.solid.contacted.connect(func(piece: SolidPieces.Piece, info: Dictionary) -> void:
		if piece.cast != paid_id or info.get("fighter") != a or not info.get("first", false) or not is_instance_valid(c):
			return
		for row: Dictionary in c.home.room.waiting:
			if row.cast == c and row.a == a and row.id == w.trial:
				snapshot["before"] = a.visual.cell_count()
				a.memory["summoner"] = c.source.slot
				break)
	if t.check(await until(2 * HZ, func(): return snapshot.has("before")), "real hostile rock is queued on the named body"):
		await Kit.steps(self, 8)
		t.check(w.struck.has(w.target) and a.last_spell_id != w.trial and a.visual.cell_count() == snapshot.before, "a later allegiance check saves the base cells too")
		t.check(not w.affected and not notes.has("stained") and not notes.has("marker") and not notes.has("pressure"), "no deposit, weld, floor or recoil survives")
		a.memory.erase("summoner")
	await shut(d)


func test_alchemical_bead_clears_a_stale_boulder_flag() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, "petrify", "bolt")
	var c := await cast_at(d, a, BOOK.petrify)
	if _paid_in_room(d, c, w, "petrify", "bolt"):
		# The story director consults this memory for a folded box's
		# rebound. An Earth payload by itself is not a large Earth Bolt.
		a.memory["chunk_hit"] = true
		t.check(await until(2 * HZ, func(): return _sweep_loss(w, a)), "paid bead took its own cells")
		t.check(not a.memory.get("chunk_hit", true), "the new arrival recalculated the physical projectile class")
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


func test_al_live_allies_and_summons_are_validated_on_every_order() -> void:
	for id: String in ["bronze_face", "bronze_rill", "clay", "daub", "fossil", "petrify"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var c := await coat_in_room(d, a, BOOK[id])
		if t.check(_story_receipt(c, id, "imbue") and c.source == d.wizard.f and c.source.slot == 0 and c.home.can_hit(a), id + " paid sleeve in a living room"):
			c.source.set_meta(&"duel_players", 4)
			c.source.set_meta(&"duel_side", 0)
			var skin: Dictionary = c.told
			for owner: int in [-1, 0, 1, 2, 3, -1]:
				a.memory["summoner"] = owner
				t.eq(c.eligible(a), owner < 0 or owner >= 2, id + " checks current ownership and team")
			a.memory["summoner"] = 1
			c.source.teleport(a.pos().slide(UP) + a.brain.gaze_axis().slide(UP).normalized() * 1.41, true)
			await Kit.steps(self, 3)
			c.source.untouchable = false
			var left: int = a.visual.cell_count()
			d.strike(a, "earth", 0.4)
			d.yard.hits.drain()
			await Kit.steps(self, HZ / 3)
			t.check(a.visual.cell_count() == left and not skin.has("pressure") and not skin.has("returned"), id + " never harms the allied summon")
			a.memory.erase("summoner")
		await shut(d)


func test_al_skin_and_heat_let_go_on_a_change_of_summoner() -> void:
	for id: String in ["bronze_face", "bronze_rill", "clay", "daub", "fossil", "petrify"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var key := a.get_instance_id()
		var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
		var c := await cast_at(d, a, BOOK[id])
		if _paid_in_room(d, c, w, id, "bolt"):
			var hot := id.begins_with("bronze")
			var notes: Dictionary = c.told
			var tag := "weighted" if hot else "stained"
			if t.check(await until(2 * HZ, func(): return notes.has(tag)), id + " hostile strike actually took hold"):
				var p: VoxelPart = notes[tag]
				var after := p.mass
				var cost := float(c._given.get(key, 0.0))
				t.check(_sweep_loss(w, a) and p.fighter == a and cost > 0.0, id + " real paid impact before allegiance changes")
				c.source.set_meta(&"duel_players", 4)
				c.source.set_meta(&"duel_side", 0)
				a.memory["summoner"] = 1
				var pending: Array = c.hot if hot else []
				var stains: Dictionary = {} if hot else c.stains
				var spent: Dictionary = c._given
				await Kit.steps(self, 4)
				t.check(p.mass < after and not p.has_meta(&"kiln_skin") and not stains.has(key) and pending.is_empty(), id + " no borrowed weight or bond on our side")
				await Kit.steps(self, HZ / 3)
				t.check(is_equal_approx(float(spent.get(key, 0.0)), cost) and not notes.has("seam"), id + " no deferred allied burn")
				if is_instance_valid(a):
					a.memory.erase("summoner")
		await shut(d)


func test_captured_fossil_keeps_the_same_rock_after_the_old_zone_retires() -> void:
	var m := await lab_match(BOOK.catcher, {"foe":"still", "pairs_both_seats":true})
	await lane(m, 8.0, 5.0)
	var me := m.wizard(0).f
	var target := m.wizard(1).f
	var hand := await cast_pair(m, BOOK.catcher, "raise", foot_of(me).lerp(foot_of(target), 0.23))
	if t.check(_story_receipt(hand, "catcher", "raise") and not hand.mitts.is_empty(), "a paid Catcher guards the lane"):
		var signals: Dictionary = hand.told
		var c := await rival_casts(m, BOOK.fossil, "bolt")
		if t.check(_story_receipt(c, "fossil", "bolt") and c.thrown.size() == 1, "a paid full-mass rock"):
			var p: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			var serial := p.id
			if t.check(await until(HZ, func(): return p.has_meta(&"catcher_hold")), "the same rock reaches the mitt"):
				var v := p.vel
				c.gust(p.pos, 0.72)
				t.check(p.vel == v and not p.has_meta(&"mixed_off"), "the old counter cannot turn an occupied rock")
				c.retire()
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"), "retirement cannot cancel another cast's catch")
				t.check(await until(HZ, func(): return signals.get("sent_back", -1) == serial), "the original rock goes back")
				t.check(p.caster == me and not notes.has("paid_off") and not notes.has("marker"), "no second hit or stale material")
	await Kit.close(self, m)


func test_absorbed_fossil_bolt_cannot_stain_slow_or_shove() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at + Vector3.FORWARD * 4.4, true)
	var cuff := await cast_pair(m, BOOK.clot, "rune", at)
	if not t.check(_story_receipt(cuff, "clot", "rune") and not cuff.trap.is_empty(), "paid blood cuff"):
		await Kit.close(self, m)
		return
	var locked: Dictionary = cuff.told
	at = cuff.trap.at
	await Kit.steps(self, HZ)
	var caster: Caster = m.casters[0]
	await draw_until(m.court, caster, BOOK.fossil, "bolt", func(first: int) -> Stroke:
		return pair_stroke(m, BOOK.fossil, "bolt", 0.23, first))
	if not t.check(caster.charge != null, "paid fossil ready at the wand"):
		await Kit.close(self, m)
		return
	var ev: CastEvent = caster.charge.ev
	f.teleport(at, true)
	if not t.check(await until(HZ / 2, func(): return locked.has("locked")), "a real step locks one shin"):
		await Kit.close(self, m)
	var shin: VoxelPart = locked.locked
	await Kit.steps(self, 42)
	var impacts := []
	m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, limb: VoxelPart, result: Dictionary) -> void:
		if target == f and h.get_meta(&"pair", "") == "earth+alchemy":
			impacts.append({"p":limb, "absorbed":result.get("clot", false)}))
	if t.check(shin.has_meta(&"clot_cuff") and caster.fire({"point":shin.global_position.lerp(shin.to_global(shin.ca), 0.85)}), "release against that same cuff"):
		var c: Node = pairs_of(m).last
		if t.check(_story_receipt(c, "fossil", "bolt") and c.ev == ev, "a single paid fossil shot"):
			var notes: Dictionary = c.told
			t.check(await until(2 * HZ, func(): return not impacts.is_empty()), "fossil reaches the guarded part")
			await Kit.steps(self, HZ / 3)
			t.check(impacts.size() == 1 and impacts[0].p == shin and impacts[0].absorbed and locked.has("knocked"), "the cuff took the only contact")
			t.check(not notes.has("pressure") and not notes.has("paid_off") and not notes.has("stained") and not notes.has("fused") and not notes.has("marker"), "no rider survives a rejected event")
	await Kit.close(self, m)
