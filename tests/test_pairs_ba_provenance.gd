extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_twilight_lottery_bolt_credit() -> void:
	await _bolt_credit("twilight_lottery")


func test_twilight_lottery_ward_credit() -> void:
	await _guarded_credit("twilight_lottery")


func test_twilight_lottery_farther_attacker() -> void:
	await _crowded("twilight_lottery")


func test_dusk_draw_bolt_credit() -> void:
	await _bolt_credit("dusk_draw")


func test_dusk_draw_ward_credit() -> void:
	await _guarded_credit("dusk_draw")


func test_dusk_draw_farther_attacker() -> void:
	await _crowded("dusk_draw")


func test_blackout_bolt_credit() -> void:
	await _bolt_credit("blackout")


func test_blackout_ward_credit() -> void:
	await _guarded_credit("blackout")


func test_blackout_farther_attacker() -> void:
	await _crowded("blackout")


func test_dark_adapt_bolt_credit() -> void:
	await _bolt_credit("dark_adapt")


func test_dark_adapt_ward_credit() -> void:
	await _guarded_credit("dark_adapt")


func test_dark_adapt_farther_attacker() -> void:
	await _crowded("dark_adapt")


func test_charcoal_print_bolt_credit() -> void:
	await _bolt_credit("charcoal_print")


func test_charcoal_print_ward_credit() -> void:
	await _guarded_credit("charcoal_print")


func test_charcoal_print_farther_attacker() -> void:
	await _crowded("charcoal_print")


func test_charcoal_dust_bolt_credit() -> void:
	await _bolt_credit("charcoal_dust")


func test_charcoal_dust_ward_credit() -> void:
	await _guarded_credit("charcoal_dust")


func test_charcoal_dust_farther_attacker() -> void:
	await _crowded("charcoal_dust")


func _mana(c: Node, id: String, form: String) -> bool:
	return _story_receipt(c, id, form) and c.ev.spec == c.spec and c.spec.quality == RecognitionResult.Quality.CLEAN \
		and c.spec.mana_cost > 0.0 and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost) \
		and is_zero_approx(c.ev.blood_debt) and not c.ev.has_meta(&"paid_from_bowl")


func _rider(notes: Dictionary, id: String, uid: int) -> bool:
	if notes.get("pressure", -1) != uid:
		return false
	match id:
		"twilight_lottery":
			return notes.has("tell") and String(notes.get("rolled", "")).begins_with("shadow+")
		"dusk_draw":
			return notes.has("tell") and notes.has("sampled_lux") and notes.has("puff") and String(notes.get("rolled", "")).ends_with("+shadow")
		"blackout":
			return notes.has("warn")
		"dark_adapt":
			return notes.get("adapted", -1) == uid
		"charcoal_print":
			return notes.has("charred") and notes.get("patch", -1) == uid and not notes.has("whole")
		"charcoal_dust":
			return notes.has("charred") and notes.has("dust") and notes.get("whole", -1) == uid and not notes.has("patch")
	return false


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev, label + " recognised and credited to this hand"):
		return false
	var paid := d.caster.events.slice(int(w.first)).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	return t.check(_mana(c, id, form) and paid.size() == 1 and paid[0] == c.ev and c.ev.caster == d.wizard, label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, a) and _rider(notes, id, w.target))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	if id == "dusk_draw":
		t.check(not c.told.has("rolled") and not c.told.has("sampled_lux"), "the roll must wait for the bite")
	if id == "dark_adapt":
		t.check(f.has_meta(&"ord_iris_shield") and f.get_meta(&"ord_iris_shield") == c, "this coat owns the eye shield")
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
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, enemy) and _rider(notes, id, far_w.target))
	t.check(removed and notes.get("returned", -1) == far_w.target, "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and w.struck.size() == 1 and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var m := await duel()
	await lane(m, 5.86, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var paid_order: String = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == paid_order:
			events.append(h))
	var watch := _watch_sweep(pairs_of(m), cs, own, id, "bolt")
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(not watch.is_empty() and _mana(c, id, "bolt") and paid.size() == 1
			and paid[0] == c.ev and c.ev.caster == m.wizard(1) and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt") and _paid_sweep(watch, cs, c, id):
		var notes: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return notes.has("ward")), id + " actual frontal Ward contact")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ if id in ["twilight_lottery", "dusk_draw"] else HZ)
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
