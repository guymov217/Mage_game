extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_poppet_bolt_credit() -> void:
	await _bolt_credit("poppet")


func test_poppet_ward_credit() -> void:
	await _guarded_credit("poppet")


func test_poppet_farther_attacker() -> void:
	await _crowded("poppet")


func test_false_wounds_bolt_credit() -> void:
	await _bolt_credit("false_wounds")


func test_false_wounds_ward_credit() -> void:
	await _guarded_credit("false_wounds")


func test_false_wounds_farther_attacker() -> void:
	await _crowded("false_wounds")


func test_delusion_bolt_credit() -> void:
	await _bolt_credit("delusion")


func test_delusion_ward_credit() -> void:
	await _guarded_credit("delusion")


func test_delusion_farther_attacker() -> void:
	await _crowded("delusion")


func test_four_eyes_bolt_credit() -> void:
	await _bolt_credit("four_eyes")


func test_four_eyes_ward_credit() -> void:
	await _guarded_credit("four_eyes")


func test_four_eyes_farther_attacker() -> void:
	await _crowded("four_eyes")


func test_afterglow_decoy_bolt_credit() -> void:
	await _bolt_credit("afterglow_decoy")


func test_afterglow_decoy_ward_credit() -> void:
	await _guarded_credit("afterglow_decoy")


func test_afterglow_decoy_farther_attacker() -> void:
	await _crowded("afterglow_decoy")


func test_last_flash_bolt_credit() -> void:
	await _bolt_credit("last_flash")


func test_last_flash_ward_credit() -> void:
	await _guarded_credit("last_flash")


func test_last_flash_farther_attacker() -> void:
	await _crowded("last_flash")


func _limb(notes: Dictionary, tag: String, uid: int) -> bool:
	var p := notes.get(tag) as VoxelPart
	return is_instance_valid(p) and is_instance_valid(p.fighter) and p.fighter.get_instance_id()==uid


func _mana(c: Node, id: String, form: String) -> bool:
	if not _story_receipt(c,id,form) or c.ev.spec!=c.spec or c.ev.result.echo or c.ev.has_meta(&"paid_from_bowl"):
		return false
	var ev: CastEvent = c.ev
	if ev.get_meta(&"unique_pair",-1)!=c.cast_id or c.spec.quality!=RecognitionResult.Quality.CLEAN:
		return false
	if id=="poppet":
		# _story_receipt independently recomputes the complete debt and wound.
		return ev.blood_debt>0.0 and ev.wound_bleed>0.0 and is_zero_approx(c.spec.mana_cost) and is_equal_approx(ev.mana_before,ev.mana_after)
	return c.spec.mana_cost>0.0 and is_equal_approx(ev.mana_before-ev.mana_after,c.spec.mana_cost) and is_zero_approx(ev.blood_debt)


func _ready_coat(c: Node, id: String) -> bool:
	if id=="delusion":
		# This gaze is armed on the wearer. Only a tower or a wall uses a zone.
		return not c.lasting and not c.retired and c.is_inside_tree() and c.viewers.is_empty() and c._answer.is_empty()
	return c.lasting


func _returned(notes: Dictionary, _credit: Dictionary, uid: int) -> bool:
	return notes.has("shed") and notes.get("returned",-1)==uid


func _point_record(notes: Dictionary, tag: String) -> bool:
	var p: Vector3 = notes.get(tag,Vector3.INF)
	return p.is_finite()


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["skin","double","painted","opened_vein","brow","private_view","confused","flared"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if not notes.has("paid_off") or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	match credit.id:
		"poppet":
			var skin := notes.get("skin") as Creature
			return is_instance_valid(skin) and skin.get_instance_id()==uid and notes.get("double")==uid and not notes.has("thread")
		"false_wounds":
			# A dry creature has no older cut to accelerate.
			return not str(notes.get("hit","")).is_empty() and notes.get("silent_count")==3 and notes.get("painted")==3 and not notes.has("opened_vein")
		"delusion":
			return _limb(notes,"brow",uid) and notes.get("private_view")==uid
		"four_eyes":
			return _limb(notes,"hit",uid) and notes.get("confused")==uid and not notes.has("averted") and not notes.has("resisted")
		"afterglow_decoy":
			return _point_record(notes,"decoy") and not notes.has("hit_copy")
		"last_flash":
			return _limb(notes,"hit",uid) and notes.get("flared")==uid and not notes.has("darkened")
	return false


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev and c.ev.get_meta(&"unique_pair", -1) == c.cast_id, label + " recognised and credited to this hand"):
		return false
	var paid := d.caster.events.slice(int(w.first)).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	return t.check(_mana(c, id, form) and paid.size() == 1 and paid[0] == c.ev and c.ev.caster == d.wizard, label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id}
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, instance_from_id(int(w.target)) as Creature) and _rider(notes, credit, w.target, false))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id}
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id], true)
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(_ready_coat(c,id) and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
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
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, instance_from_id(int(far_w.target)) as Creature) and _rider(notes, credit, far_w.target, true))
	t.check(removed and _returned(notes,credit,far_w.target), "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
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
	var pane := DuelWard.of(m.wizard(0))
	var first := pane.strikes.size()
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
		t.check(DuelWard.held(m.wizard(0)), id + " defender has a live frontal Ward")
		t.check(await until(2 * HZ, func(): return notes.has("ward")), id + " actual frontal Ward contact")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ)
		t.check(pane.strikes.size()==first+1 and float(pane.strikes[first].cost)>0.0, id+" one real frontal Ward payment")
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and _no_body_rider(notes)
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
