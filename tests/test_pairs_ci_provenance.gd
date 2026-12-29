extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_recall_bolt_credit() -> void:
	await _bolt_credit("recall")


func test_recall_ward_credit() -> void:
	await _guarded_credit("recall")


func test_recall_farther_attacker() -> void:
	await _crowded("recall")


func test_slow_chute_bolt_credit() -> void:
	await _bolt_credit("slow_chute")


func test_slow_chute_ward_credit() -> void:
	await _guarded_credit("slow_chute")


func test_slow_chute_farther_attacker() -> void:
	await _crowded("slow_chute")


func test_dilation_bolt_credit() -> void:
	await _bolt_credit("dilation")


func test_dilation_ward_credit() -> void:
	await _guarded_credit("dilation")


func test_dilation_farther_attacker() -> void:
	await _crowded("dilation")


func test_late_crush_bolt_credit() -> void:
	await _bolt_credit("late_crush")


func test_late_crush_ward_credit() -> void:
	await _guarded_credit("late_crush")


func test_late_crush_farther_attacker() -> void:
	await _crowded("late_crush")


func test_second_spring_bolt_credit() -> void:
	await _bolt_credit("second_spring")


func test_second_spring_ward_credit() -> void:
	await _guarded_credit("second_spring")


func test_second_spring_farther_attacker() -> void:
	await _crowded("second_spring")


func test_green_hour_bolt_credit() -> void:
	await _bolt_credit("green_hour")


func test_green_hour_ward_credit() -> void:
	await _guarded_credit("green_hour")


func test_green_hour_farther_attacker() -> void:
	await _crowded("green_hour")


func _returned(notes: Dictionary, _credit: Dictionary, uid: int) -> bool:
	return notes.has("shed") and notes.get("returned",-1)==uid


func _point_record(notes: Dictionary, tag: String) -> bool:
	var p: Vector3 = notes.get(tag,Vector3.INF)
	return p.is_finite()


func _mana(c: Node, id: String, form: String) -> bool:
	return _story_receipt(c, id, form) and c.ev.spec == c.spec and not c.ev.result.echo and c.ev.get_meta(&"unique_pair",-1)==c.cast_id and c.spec.quality == RecognitionResult.Quality.CLEAN \
		and c.spec.mana_cost > 0.0 and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost) \
		and is_zero_approx(c.ev.blood_debt) and not c.ev.has_meta(&"paid_from_bowl")


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["recalled","stood","refused","hit","landing","winding","gripped","coated","stitched","planted"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if not notes.has("paid_off") or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	match credit.id:
		"recall":
			return _point_record(notes,"opened") and not notes.has("sealed")
		"slow_chute":
			return String(notes.get("hit",""))!="" and _point_record(notes,"sinking")
		"dilation":
			return _point_record(notes,"landed") and _point_record(notes,"lens")
		"late_crush":
			return String(notes.get("hit",""))!="" and notes.get("winding")==uid
		"second_spring":
			return float(notes.get("scale_hit",0.0))>0.0 and _point_record(notes,"planted")
		"green_hour":
			return String(notes.get("hit",""))!="" and notes.get("coated")==uid and not notes.has("stitched")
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
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	await Kit.steps(self, 3)
	var enemy := d.spawn("alchemy_toad", d.player().slide(UP) + UP * near_.pos().y + axis * 1.43)
	await Kit.steps(self, 2)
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
	await lane(m, 6.0 if id=="dilation" else 5.86, 2.6 if id=="dilation" else 5.0)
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
		if id=="dilation":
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
			if t.check(events.size()==1 and surfaces.size()==1,"one direct impact from the falling field"):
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
				and _no_body_rider(notes)
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
