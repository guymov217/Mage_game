extends "res://tests/pair_robe_kit.gd"
## Verify the extra effect separately from the first strike.
## Only the starting injuries and the timing of Life or the bite are fixtures.


func _receipt(pen: Caster, c: Node, watch: Dictionary, id: String, form: String) -> bool:
	if not t.check(not watch.is_empty(), id + " in DIRECT_SWEEP") or not _paid_sweep(watch, pen, c, id):
		return false
	var paid := pen.events.slice(int(watch.first)).filter(func(e: CastEvent):
		return e.mana_before > e.mana_after or e.blood_debt > 0.0)
	if not t.check(_story_receipt(c, id, form) and paid.size() == 1 and paid[0] == c.ev
			and c.source == pen.wizard.f and c.ev.caster == pen.wizard and c.ev.spec == c.spec
			and c.spec.quality == RecognitionResult.Quality.CLEAN, id + " one clean paid release from this pen"):
		return false
	if int(watch.trial) > 0 and not t.check(c.trial_id == watch.trial and c.home.room.d.projectiles.event_for(c.trial_id) == c.ev, id + " belongs to this trial"):
		return false
	if c.ev.blood_debt > 0.0:
		return t.check(id == "wring" and c.ev.wound_bleed > 0.0, "only the tourniquet draws a casting cut")
	return t.check(id != "wring" and is_zero_approx(c.ev.blood_debt)
			and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost), id + " exact ordinary mana price")


func _volume(ledger: Node) -> float:
	var total := 0.0
	for pool: Dictionary in ledger.pool_marks:
		total += float(pool.v)
	for pending: Dictionary in ledger.pending.values():
		total += float(pending.v)
	return total


func test_only_external_loss_reaches_the_blood_ledger() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var foe := m.wizard(1).f
	var home := pairs_of(m)
	var ledger := home.get_node_or_null("PairedBlood")
	if not t.check(is_instance_valid(ledger) and foe.has_meta(&"paired_ledger") and foe.get_meta(&"paired_ledger") == ledger
			and is_zero_approx(_volume(ledger)), "the floor and collection queue start empty with a live ledger"):
		await Kit.close(self, m)
		return
	var w := _watch_sweep(home, m.casters[0], foe, "bruise_bleed", "bolt")
	var c := await cast_pair(m, BOOK.bruise_bleed, "bolt", foe.torso.global_position)
	if _receipt(m.casters[0], c, w, "bruise_bleed", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("swelling") and w.landed and w.affected), "closed injury on the struck body"):
			var limb: VoxelPart = marks.swelling
			var before := foe.blood
			await Kit.steps(self, HZ / 3)
			t.check(foe.blood < before and limb.artery + limb.bleed == 0.0
					and is_zero_approx(_volume(ledger)) and ledger.flows.is_empty(), "internal drain supplies neither a pool nor a pending claim")
			home.touch("life", "bolt", limb.global_position)
			t.check(marks.get("mended") == limb and not foe.has_meta(&"bruise_cast"), "Life closed the swelling")
			before = foe.blood
			foe.by_name.shinL.artery = 1.27
			await Kit.steps(self, HZ / 3)
			foe.by_name.shinL.artery = 0.0
			await Kit.steps(self, HZ / 4)
			t.check(not ledger.pool_marks.is_empty() and ledger.pending.is_empty() and _volume(ledger) > 0.0
					and absf(_volume(ledger) - (before - foe.blood)) < 0.002, "the same ledger receives exactly the external loss")
	await Kit.close(self, m)


func test_life_stops_the_delayed_creature_pulse_only() -> void:
	# An Earth hit can break the toad's jar on contact. Use a living
	# target with no matching one-hit solution to measure the later pulse.
	for healed: bool in [false, true]:
		var d := await room("root_lurker")
		var a: Creature = d.active[0]
		var home := pairs_in(d)
		var w := _watch_sweep(home, d.caster, a, "bruise_bleed", "bolt")
		var c := await cast_at(d, a, BOOK.bruise_bleed)
		if not _receipt(d.caster, c, w, "bruise_bleed", "bolt"):
			await shut(d)
			continue
		var marks: Dictionary = c.told
		var pulses := []
		home.said.connect(func(actor: Node, event: String):
			if event == "pulse" and actor == c:
				pulses.append(actor.age))
		var hit := await until(2 * HZ, func(): return _sweep_loss(w, a) and marks.has("swelling"))
		if t.check(hit and is_instance_valid(a) and a.alive and is_instance_valid(c),
				"the opening Earth hit must leave a living root lurker, cells %d, alive %s, marks %s" % [w.lost, is_instance_valid(a) and a.alive, marks.keys()]):
			var p: VoxelPart = marks.swelling
			var row: Dictionary = c.marks[p.get_instance_id()]
			var opening: SpellSpec = d._blow.spec
			var due := lerpf(float(row.born), float(row.end), 0.61)
			t.check(d._blow.id == w.target and opening.get_meta(&"pair_contact").school == "earth"
					and c.age < due and pulses.is_empty(), "the pulse cannot be the opening hit")
			if healed:
				home.touch("life", "bolt", p.to_global(row.local))
				t.check(marks.get("mended") == p and not p.has_meta(&"deep_bruise"), "the same limb was mended before the pulse")
			await Kit.steps(self, ceili((float(row.end) - float(c.age)) * HZ) + 6)
			t.check(is_instance_valid(a) and a.last_spell_id == w.trial and d._blow.id == w.target
					and not a.has_meta(&"bruise_cast"), "trial and target persist through cleanup")
			if healed:
				t.check(pulses.is_empty() and d._blow.spec == opening, "the surviving Earth strike received no follow-up")
			else:
				var second: SpellSpec = d._blow.spec
				var h: HitEvent = second.get_meta(&"pair_contact")
				t.check(pulses.size() == 1 and float(pulses[0]) >= due and float(pulses[0]) < float(row.end)
						and second != opening and h.school == "blood" and h.get_meta(&"closed_contact", false)
						and h.get_meta(&"pair", "") == "earth+blood" and h.momentum() > 0.0,
						"the director accepted one later Blood impact from the same pair")
		await shut(d)


func test_wring_holds_the_same_live_shin_after_a_bite() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var me := d.wizard.f
	var shin: VoxelPart = me.by_name.shinL
	shin.artery = 2.63
	var w := _watch_sweep(pairs_in(d), d.caster, a, "wring", "imbue")
	var c := await coat_in_room(d, a, BOOK.wring)
	if _receipt(d.caster, c, w, "wring", "imbue") and t.check(c.holds.size() == 1 and c.holds.has(shin.get_instance_id()), "one tourniquet grips the leaking shin"):
		var grip: Dictionary = c.holds[shin.get_instance_id()]
		var marks: Dictionary = c.told
		var debt := d.caster.pool.blood_debt_total
		me.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		await Kit.steps(self, 5)
		t.check(is_instance_valid(c) and marks.has("shed") and c.holds.size() == 1
				and is_same(c.holds.get(shin.get_instance_id()), grip) and grip.help and grip.p == shin
				and shin.has_meta(&"blood_finger") and shin.get_meta(&"blood_finger") == c and shin.artery > 0.0 and c.casting_arm().bleed > 0.0
				and shin.bleed_step(0.0, 0.0, 0.0, 0.0, 0.0) == 0.0, "the original hold still suppresses the leak after the strike")
		t.check(await until(3 * HZ, func(): return not shin.has_meta(&"blood_finger"))
				and marks.has("opened") and shin.bleed_step(0.0, 0.0, 0.0, 0.0, 0.0) > 0.0
				and w.struck.is_empty() and not w.affected and is_equal_approx(d.caster.pool.blood_debt_total, debt),
				"unhealed flow resumes with no second charge or retaliation")
	await shut(d)


func test_a_funded_mantle_spends_the_reserve_on_the_farther_attacker() -> void:
	var d := await room("alchemy_toad")
	var near_: Creature = d.active[0]
	var me := d.wizard.f
	var home := pairs_in(d)
	if not t.check(await until(HZ, func(): return home.has_node("PairedBlood")), "the actual book activates the ledger"):
		await shut(d)
		return
	var ledger := home.get_node("PairedBlood")
	me.torso.artery = 1.71
	await Kit.steps(self, HZ / 3)
	me.torso.artery = 0.0
	await Kit.steps(self, HZ / 4)
	var pool := _volume(ledger)
	var w := _watch_sweep(home, d.caster, near_, "blood_bank", "imbue")
	var c := await coat_in_room(d, near_, BOOK.blood_bank)
	if not _receipt(d.caster, c, w, "blood_bank", "imbue") or not t.check(pool > 0.0 and c.told.has("pool")
			and c.stored > 0.0 and is_equal_approx(pool, float(c.stored) + _volume(ledger)), "the real spill funded the mantle once"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	me.teleport(near_.pos().slide(UP) + axis * 1.08, true)
	await Kit.steps(self, 3)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + axis * 1.43)
	if not t.check(is_instance_valid(enemy) and enemy != near_ and enemy.alive and near_.alive
			and d.player().distance_to(near_.pos()) < d.player().distance_to(enemy.pos())
			and c.brushes(near_, d.player(), 1.84) != null and c.brushes(enemy, d.player(), 1.84) != null, "two distinct targets in range"):
		await shut(d)
		return
	var replies := []
	c.body_affected.connect(func(f: Fighter): replies.append(f.get_instance_id()))
	var before: int = enemy.visual.cell_count()
	var who := enemy.get_instance_id()
	me.untouchable = false
	d.strike(enemy, "earth", 0.4)
	d.yard.hits.drain()
	t.check(c.told.has("shed") and c.stored > 0.0 and replies.is_empty(), "no recursive return inside the strike")
	await Kit.steps(self, 12)
	t.check(is_instance_valid(c) and c.closed and is_zero_approx(float(c.stored)) and not c.can_spend(me)
			and c.told.get("red_mark") == enemy and not c.told.has("paid") and replies == [who]
			and w.struck.has(who) and not w.struck.has(w.target) and not w.affected
			and is_instance_valid(enemy) and enemy.last_spell_id == w.trial and enemy.visual.cell_count() < before,
			"one stain and a credited return on the attacker consume the reserve without paying a second spell")
	await shut(d)
