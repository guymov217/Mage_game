extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_limp_fall_bolt_credit() -> void:
	await _bolt_credit("limp_fall")


func test_limp_fall_ward_credit() -> void:
	await _guarded_credit("limp_fall")


func test_limp_fall_farther_attacker() -> void:
	await _crowded("limp_fall")


func test_ring_arc_bolt_credit() -> void:
	await _bolt_credit("ring_arc")


func test_ring_arc_ward_credit() -> void:
	await _guarded_credit("ring_arc")


func test_ring_arc_farther_attacker() -> void:
	await _crowded("ring_arc")


func test_iron_exit_bolt_credit() -> void:
	await _bolt_credit("iron_exit")


func test_iron_exit_ward_credit() -> void:
	await _guarded_credit("iron_exit")


func test_iron_exit_farther_attacker() -> void:
	await _crowded("iron_exit")


func test_plate_pass_bolt_credit() -> void:
	await _bolt_credit("plate_pass")


func test_plate_pass_ward_credit() -> void:
	await _guarded_credit("plate_pass")


func test_plate_pass_farther_attacker() -> void:
	await _crowded("plate_pass")


func test_briar_cradle_bolt_credit() -> void:
	await _bolt_credit("briar_cradle")


func test_briar_cradle_ward_credit() -> void:
	await _guarded_credit("briar_cradle")


func test_briar_cradle_farther_attacker() -> void:
	await _crowded("briar_cradle")


func test_pantry_thorns_bolt_credit() -> void:
	await _bolt_credit("pantry_thorns")


func test_pantry_thorns_ward_credit() -> void:
	await _guarded_credit("pantry_thorns")


func test_pantry_thorns_farther_attacker() -> void:
	await _crowded("pantry_thorns")


func _returned(notes: Dictionary, _credit: Dictionary, uid: int) -> bool:
	return notes.has("shed") and notes.get("returned",-1)==uid


func _point_record(notes: Dictionary, tag: String) -> bool:
	var p: Vector3 = notes.get(tag,Vector3.INF)
	return p.is_finite()


func _mana(c: Node, id: String, form: String, pen: Caster, observed: Dictionary) -> bool:
	if not is_instance_valid(c) or not _story_receipt(c,id,form) or c.spec!=c.ev.spec or c.ev.result.echo or c.ev.has_meta(&"paid_from_bowl"):
		return false
	var ev: CastEvent = c.ev
	if ev.get_meta(&"unique_pair",-1)!=c.cast_id or c.spec.quality!=RecognitionResult.Quality.CLEAN:
		return false
	var mana := float(c.spec.mana_cost)
	var charged := float(pen.pool.blood_debt_total)-float(observed.debt_before)
	if not is_equal_approx(ev.mana_before-ev.mana_after,mana):
		return false
	if id in ["through_the_hat","lucky_exit"]:
		if not c._valid_ticket() or c.ticket.tickets.size()!=1 or c.ticket.serial!=c.cast_id:
			return false
		var price: Dictionary = Grammar.extras(c.spec).cost_parts
		if not is_equal_approx(float(c.ticket.price.total),float(price.base)*float(price.tier)):
			return false
		if c.ticket.blood:
			return mana==0.0 and charged>0.0 and is_equal_approx(charged,ev.blood_debt) and is_equal_approx(charged,c.spec.blood_debt) \
				and is_equal_approx(ev.wound_bleed,charged*Tuning.f("blood.debt_bleed_per_mana"))
	return mana>0.0 and is_zero_approx(charged) and is_zero_approx(ev.blood_debt) and is_zero_approx(c.spec.blood_debt)


# The original surface event carries pair metadata. The creature director
# rebuilds a separate hit event before it emits the accepted trial.
func _credit_contact(d: CreatureDirector, w: Dictionary, credit: Dictionary) -> void:
	if w.is_empty():
		return
	w.debt_before = d.caster.pool.blood_debt_total
	credit.target = w.target
	var owner: int = d.wizard.f.slot
	pairs_in(d).said.connect(func(actor: Node, tag: String):
		if tag!="paid_off" or actor.trial_id!=w.trial or actor.source!=d.wizard.f:
			return
		var paid := instance_from_id(int(w.release)) as Node
		if not is_instance_valid(paid) or actor.cast_id!=paid.cast_id:
			return
		var order: String = paid.spec.subject+"+"+paid.spec.payload
		if credit.id in ["through_the_hat","lucky_exit"]:
			if actor.get_parent()!=paid or actor not in paid.plays or actor.get_meta(&"rolled_receipt","")!=order:
				return
			var native: String = actor.spec.subject+"+"+actor.spec.payload
			if native!=paid.ticket.tickets[0].order or actor.ev.spec!=actor.spec or actor.ev.caster!=paid.ev.caster:
				return
			credit.native=native
			credit.side=paid.ticket.tickets[0].side
		elif actor!=paid:
			return
		var receiver := actor.told[tag] as Fighter
		if not is_instance_valid(receiver) or receiver.get_instance_id()!=credit.target:
			return
		credit.receiver=receiver.get_instance_id()
		credit.actor=actor.get_instance_id()
		for e: Dictionary in actor.home.room.waiting:
			if e.a!=receiver or e.cast!=actor or e.id!=w.trial or e.J<=0.0:
				continue
			var h: HitEvent = e.contact
			if h.caster_id==owner and h.momentum()>0.0 and h.get_meta(&"pair","")==order:
				credit.original=h)
	d.impact_landed.connect(func(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int):
		if trial>0 and trial==w.trial and f.get_instance_id()==credit.target and p.fighter==f and h.momentum()>0.0 and result.has("removed") and not result.get("blocked",false):
			credit.school=h.school
			credit.landed=f.get_instance_id())


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","returned","paid_off","linked","pin","anchor","pass","limp","basket","limb","bare","stripped","laced","heard","step_at","step_to","folded","scale_hit","stitch","staggered","lifted"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if credit.get("receiver",0)!=uid or credit.get("landed",0)!=uid or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	var hit: HitEvent = credit.get("original")
	match credit.id:
		"limp_fall":
			var part := notes.get("entry") as VoxelPart
			return credit.school=="lightning" and is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid \
				and not notes.has("linked")
		"ring_arc":
			return _point_record(notes,"opened") and hit!=null and hit.school=="lightning" and hit.kind=="burn" \
				and hit.get_meta(&"exit_point",Vector3.INF)==notes.opened and (notes.get("fed")==uid or notes.get("dry")==uid)
		"iron_exit":
			return credit.school=="metal" and notes.has("scale_hit") and (notes.get("no_iron")==uid \
				or notes.has("anchor") and _point_record(notes,"mouth") or notes.has("iron_target"))
		"plate_pass":
			return _point_record(notes,"opened") and hit!=null and hit.school=="metal" and notes.get("bare")==uid \
				and hit.get_meta(&"exit_point",Vector3.INF)==notes.opened and not notes.has("stripped")
		"briar_cradle":
			var thorn := notes.get("thorn") as VoxelPart
			return credit.school=="nature" and (notes.get("basket")==uid or is_instance_valid(thorn) and is_instance_valid(thorn.fighter) and thorn.fighter.get_instance_id()==uid)
		"pantry_thorns":
			var limb := notes.get("limb") as VoxelPart
			return credit.school=="nature" and is_instance_valid(limb) and is_instance_valid(limb.fighter) and limb.fighter.get_instance_id()==uid \
				and (_point_record(notes,"socket") or _point_record(notes,"open_floor"))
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
	return t.check(_mana(c, id, form, d.caster, w) and paid.size() == 1 and paid[0] == c.ev and c.ev.caster == d.wizard, label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id}
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	_credit_contact(d, w, credit)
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
	_credit_contact(d, w, credit)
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
	credit.target = far_w.target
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
			and w.struck.is_empty() and victims.is_empty() and c.told.has("shed") and is_zero_approx(c.coat), id + " one real attacker before any reply")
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
	watch.debt_before = cs.pool.blood_debt_total
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(not watch.is_empty() and _mana(c, id, "bolt", cs, watch) and paid.size() == 1
			and paid[0] == c.ev and c.ev.caster == m.wizard(1) and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt") and _paid_sweep(watch, cs, c, id):
		var notes: Dictionary = c.told
		t.check(DuelWard.held(m.wizard(0)), id + " defender has a live frontal Ward")
		var gate := {}
		# The court's iron lantern is a conductor in reach: Ring Arc's announced mouth opens beside it. Meet the mouth with the Ward.
		if id in ["pantry_thorns","ring_arc"] and t.check(c.marks.size()==1,"one live ring"):
			gate=c.marks[0].gate
			aim_at(m,c.marks[0].exit)
		t.check(await until(2*HZ,func():return notes.has("ward")) and DuelWard.held(m.wizard(0)),id+" real Ward contact")
		if id in ["pantry_thorns","ring_arc"]:
			t.check(gate.get("passes",0)==1,"one passage to the turned Ward")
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
