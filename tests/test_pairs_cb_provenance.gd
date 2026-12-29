extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_blood_gift_bolt_credit() -> void:
	await _bolt_credit("blood_gift")


func test_blood_gift_ward_credit() -> void:
	await _guarded_credit("blood_gift")


func test_blood_gift_farther_attacker() -> void:
	await _crowded("blood_gift")


func test_false_gate_bolt_credit() -> void:
	await _bolt_credit("false_gate")


func test_false_gate_ward_credit() -> void:
	await _guarded_credit("false_gate")


func test_false_gate_farther_attacker() -> void:
	await _crowded("false_gate")


func test_glass_double_bolt_credit() -> void:
	await _bolt_credit("glass_double")


func test_glass_double_ward_credit() -> void:
	await _guarded_credit("glass_double")


func test_glass_double_farther_attacker() -> void:
	await _crowded("glass_double")


func test_perfect_quartet_bolt_credit() -> void:
	await _bolt_credit("perfect_quartet")


func test_perfect_quartet_ward_credit() -> void:
	await _guarded_credit("perfect_quartet")


func test_perfect_quartet_farther_attacker() -> void:
	await _crowded("perfect_quartet")


func test_dust_drop_bolt_credit() -> void:
	await _bolt_credit("dust_drop")


func test_dust_drop_ward_credit() -> void:
	await _guarded_credit("dust_drop")


func test_dust_drop_farther_attacker() -> void:
	await _crowded("dust_drop")


func test_false_wells_bolt_credit() -> void:
	await _bolt_credit("false_wells")


func test_false_wells_ward_credit() -> void:
	await _guarded_credit("false_wells")


func test_false_wells_farther_attacker() -> void:
	await _crowded("false_wells")


func _limb(notes: Dictionary, tag: String, uid: int) -> bool:
	var p := notes.get(tag) as VoxelPart
	return is_instance_valid(p) and is_instance_valid(p.fighter) and p.fighter.get_instance_id()==uid


func _mana(c: Node, id: String, form: String) -> bool:
	if not _story_receipt(c,id,form) or c.ev.spec!=c.spec or c.ev.result.echo or c.ev.has_meta(&"paid_from_bowl"):
		return false
	var ev: CastEvent = c.ev
	if ev.get_meta(&"unique_pair",-1)!=c.cast_id or c.spec.quality!=RecognitionResult.Quality.CLEAN:
		return false
	if float(c.spec.mana_cost)<=0.0 or not is_equal_approx(ev.mana_before-ev.mana_after,c.spec.mana_cost):
		return false
	if id!="blood_gift":
		return is_zero_approx(ev.blood_debt)
	var ex := Grammar.extras(c.spec)
	var price := 1.0
	for factor: Variant in ex.cost_parts.values():
		price *= float(factor)
	var fraction := float(Grammar.school("blood").base_cost)/float(ex.cost_parts.base)
	var blood := price*fraction*Tuning.f("blood.debt_rate")
	return ex.get("gift_price",false) and not ex.get("hound_price",false) and blood>0.0 \
		and is_equal_approx(ev.blood_debt,blood) and is_equal_approx(c.spec.mana_cost,price*(1.0-fraction)) \
		and c.allowance>0.0 and c.allowance<=ev.wound_bleed+0.0001 and is_equal_approx(c.told.supply,c.allowance)


func _ready_coat(c: Node, id: String) -> bool:
	# The paid wound is the reserve for Blood Gift. It creates no world zone.
	if id=="blood_gift":
		return not c.lasting and not c.retired and c.is_inside_tree() and not c.stopped and c.allowance>0.0 and is_zero_approx(c.sent)
	return c.lasting


func _returned(notes: Dictionary, credit: Dictionary, uid: int) -> bool:
	if credit.id=="blood_gift":
		return _limb(notes,"shed",credit.owner) and notes.get("pressure")==uid and notes.has("sealed_cut")
	return notes.has("shed") and notes.get("returned",-1)==uid


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if not notes.has("paid_off") or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	match credit.id:
		"blood_gift":
			return float(notes.get("supply",0.0))>0.0 and not str(notes.get("sealed_cut","")).is_empty() and not notes.has("mended")
		"false_gate":
			return int(notes.get("phantom",0))>0 and notes.has("opened") and not notes.has("blocked_exit")
		"glass_double":
			return _limb(notes,"hit",uid) and notes.has("shell") and notes.get("double")==int(credit.owner if coat else uid)
		"perfect_quartet":
			return _limb(notes,"hit",uid) and int(notes.get("silent_count",-1))==3
		"dust_drop":
			return notes.has("marker") and notes.get("landed")==notes.marker and int(notes.get("phantoms",-1))>0 and not notes.has("roof")
		"false_wells":
			if coat:
				return notes.get("mirrors")==3 and notes.has("well")
			return notes.get("images")==3 and not notes.has("passed")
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
	var credit := {"id":id,"owner":d.wizard.f.get_instance_id()}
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
	var credit := {"id":id,"owner":d.wizard.f.get_instance_id()}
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
	await lane(m, 6.0 if id=="dust_drop" else 5.86, 2.6 if id=="dust_drop" else 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var surfaces := []
	var paid_order: String = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == paid_order:
			events.append(h)
			surfaces.append({"part":_p,"result":_res}))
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
		if id=="dust_drop":
			# A horizontal Ward cannot intercept a vertical drop. Require its
			# one credited physical hit on the defender while the pane is up.
			var warned := notes.has("marker") and not notes.has("landed") and events.is_empty()
			t.check(warned,"one overhead warning before the drop")
			var landed := await until(2*HZ,func():return watch.landed and watch.affected and notes.has("landed"))
			t.check(landed and DuelWard.held(m.wizard(0)) and pane.strikes.size()==first,"the open ceiling leaves the pane intact")
			ci.unpress(1-ci.wand_hand())
			await Kit.steps(self,3*HZ)
			t.check(not notes.has("ward") and pane.strikes.size()==first and notes.get("paid_off")==own
					and watch.struck.size()==1 and watch.struck.has(watch.target)
					and _rider(notes,{"id":id},own.get_instance_id(),false),"one real footprint on the defender")
			if t.check(events.size()==1 and surfaces.size()==1,"no other impact from the silent discs"):
				var h: HitEvent = events[0]
				var part: VoxelPart = surfaces[0].part
				var result: Dictionary = surfaces[0].result
				t.check(is_instance_valid(part) and part.fighter==own and h.caster_id==m.wizard(1).f.slot
						and h.school=="gravity" and h.has_meta(&"school_trial") and h.momentum()>0.0
						and h.velocity.normalized().dot(Vector3.DOWN)>0.99 and h.point.is_finite(),"the paid falling blow reached a real limb")
				t.check(float(result.get("dmg",0.0))>0.0 or _voxels(own)<int(watch.before) or _open_cells(own)>int(watch.opened)
						or not (result.get("cloth",{}) as Dictionary).get("ops",[]).is_empty(),"the body or robe took the blow")
			await Kit.close(self,m)
			return
		t.check(await until(2 * HZ, func(): return notes.has("ward")), id + " actual frontal Ward contact")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ)
		t.check(pane.strikes.size()==first+1 and float(pane.strikes[first].cost)>0.0, id+" one real frontal Ward payment")
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and not notes.has("puppet") and not notes.has("risen") and not notes.has("overgrown") and not notes.has("planted")
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
