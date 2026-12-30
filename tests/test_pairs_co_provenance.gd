extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_hollow_cover_bolt_credit() -> void:
	await _bolt_credit("hollow_cover")


func test_hollow_cover_ward_credit() -> void:
	await _guarded_credit("hollow_cover")


func test_hollow_cover_farther_attacker() -> void:
	await _crowded("hollow_cover")


func test_material_swap_bolt_credit() -> void:
	await _bolt_credit("material_swap")


func test_material_swap_ward_credit() -> void:
	await _guarded_credit("material_swap")


func test_material_swap_farther_attacker() -> void:
	await _crowded("material_swap")


func test_furniture_door_bolt_credit() -> void:
	await _bolt_credit("furniture_door")


func test_furniture_door_ward_credit() -> void:
	await _guarded_credit("furniture_door")


func test_furniture_door_farther_attacker() -> void:
	await _crowded("furniture_door")


func test_freight_gate_bolt_credit() -> void:
	await _bolt_credit("freight_gate")


func test_freight_gate_ward_credit() -> void:
	await _guarded_credit("freight_gate")


func test_freight_gate_farther_attacker() -> void:
	await _crowded("freight_gate")


func test_overhead_slam_bolt_credit() -> void:
	await _bolt_credit("overhead_slam")


func test_overhead_slam_ward_credit() -> void:
	await _guarded_credit("overhead_slam")


func test_overhead_slam_farther_attacker() -> void:
	await _crowded("overhead_slam")


func test_implosion_bolt_credit() -> void:
	await _bolt_credit("implosion")


func test_implosion_ward_credit() -> void:
	await _guarded_credit("implosion")


func test_implosion_farther_attacker() -> void:
	await _crowded("implosion")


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
	if mana<=0.0 or not is_equal_approx(ev.mana_before-ev.mana_after,mana):
		return false
	if id!="blood_return":
		return is_zero_approx(charged) and is_zero_approx(ev.blood_debt) and is_zero_approx(c.spec.blood_debt)
	var ex := Grammar.extras(c.spec)
	var price := 1.0
	for factor: Variant in ex.cost_parts.values():
		price *= float(factor)
	var fraction := float(Grammar.school("blood").base_cost)/float(ex.cost_parts.base)
	var blood := price*fraction*Tuning.f("blood.debt_rate")
	return ex.get("return_price",false) and ex.paid_in_blood and blood>0.0 and is_equal_approx(charged,blood) \
		and is_equal_approx(ev.blood_debt,blood) and is_equal_approx(c.spec.blood_debt,blood) \
		and is_equal_approx(mana,price*(1.0-fraction)) and is_equal_approx(ev.wound_bleed,blood*Tuning.f("blood.debt_bleed_per_mana"))


# The original surface event carries pair metadata. The creature director
# rebuilds a separate hit event before it emits the accepted trial.
func _credit_contact(d: CreatureDirector, w: Dictionary, credit: Dictionary) -> void:
	if w.is_empty():
		return
	w.debt_before = d.caster.pool.blood_debt_total
	credit.target = w.target
	var owner: int = d.wizard.f.slot
	pairs_in(d).said.connect(func(actor: Node, tag: String):
		if actor.get_instance_id()!=w.release or actor.trial_id!=w.trial or tag!="paid_off":
			return
		var receiver := actor.told[tag] as Fighter
		if not is_instance_valid(receiver) or receiver.get_instance_id()!=credit.target:
			return
		credit.receiver=receiver.get_instance_id()
		credit.actor=actor.get_instance_id()
		if credit.id=="furniture_door":
			credit.entry=actor.prop.get("id",0)
		if credit.id=="material_swap" and is_instance_valid(actor.entry.get("body")):
			credit.entry=actor.entry.body.get_instance_id()
		for e: Dictionary in actor.home.room.waiting:
			if e.a!=receiver or e.cast!=actor or e.id!=w.trial or e.J<=0.0:
				continue
			var h: HitEvent = e.contact
			if h.caster_id==owner and h.momentum()>0.0 and h.get_meta(&"pair","")==actor.spec.subject+"+"+actor.spec.payload:
				credit.original=h)
	d.impact_landed.connect(func(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int):
		if trial>0 and trial==w.trial and f.get_instance_id()==credit.target and p.fighter==f and h.momentum()>0.0 and not result.is_empty():
			credit.landed=f.get_instance_id())


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["pressure","returned","paid_off","carried","swapped","ram","pull","push","connected","nick","drain","patch","exchanged","ejected","contact","door","down","skin","local_drop","returning","crushed","caved","brow"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if credit.get("receiver",0)!=uid or credit.get("landed",0)!=uid or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	var hit: HitEvent = credit.get("original")
	match credit.id:
		"hollow_cover":
			var part := notes.get("contact") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"material_swap":
			# A bare toad has no cloth or forged plate to trade. The real
			# aperture still lands its normal blow and consumes its budget.
			return hit!=null and hit.school=="space" and notes.get("donor")=="wood" and credit.get("entry")==credit.stock \
				and not notes.has("patch") and not notes.has("exchanged")
		"furniture_door":
			return credit.get("entry")==credit.stock and _point_record(notes,"lifted") and notes.get("door")==credit.outlet
		"freight_gate":
			# The reserved parcel hits before the optional walking ram.
			return hit!=null and hit.school=="animation" and notes.get("parcel")==credit.stock \
				and hit.get_meta(&"origin_piece",0)==credit.stock and (not notes.has("ram") or notes.ram==credit.stock)
		"overhead_slam":
			# The creature solver owns recoil. "overhead" denotes a block.
			return _point_record(notes,"opened") and not notes.has("overhead") and hit!=null and hit.school=="arcane" \
				and hit.get_meta(&"exit_point",Vector3.INF)==notes.opened and hit.velocity.y<0.0 and hit.velocity.slide(UP).is_zero_approx()
		"implosion":
			return _point_record(notes,"collapsed") and _point_record(notes,"pull") and _point_record(notes,"push") \
				and notes.pull.dot(notes.push)<0.0 and hit!=null and hit.get_meta(&"exit_point",Vector3.INF)==notes.collapsed
	return false


func _crate(court: Courtyard, at: Vector3) -> int:
	var shape := BoxShape3D.new()
	shape.size=Vector3(0.43,0.62,0.46)
	var b := Breakable.make(court,"hub_crate","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
	b.has_chunk_model=false
	t.check(b.is_inside_tree() and not b.broken and b.collision_layer!=0 and court.is_ancestor_of(b),"live wooden container")
	return b.get_instance_id()


func _fixture(court: Courtyard, hand: Fighter, target: Fighter, credit: Dictionary) -> void:
	if credit.id not in ["furniture_door","freight_gate","material_swap"]:
		return
	var axis := hand.torso.global_position.direction_to(target.torso.global_position).slide(UP).normalized()
	var side := axis.cross(UP)
	credit.stock=_crate(court,foot_of(hand)+axis*0.68+side*1.02)
	if credit.id=="furniture_door":
		credit.outlet=_crate(court,foot_of(target)-side*3.82)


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
	_fixture(d.yard, d.wizard.f, a, credit)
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
	_fixture(d.yard, d.wizard.f, near_, credit)
	var c := await coat_in_room(d, near_, BOOK[id], true)
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check((c.lasting or id=="swapped_eyes") and c.is_inside_tree() and not c.retired and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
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
	await lane(m, float({"lift_carry":5.37,"material_swap":5.9,"freight_gate":5.73}.get(id,5.86)), 5.0)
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
	var credit := {"id":id}
	_fixture(m.court, m.wizard(1).f, own, credit)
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
		if id=="lift_carry":
			# The aperture opens beneath the shins. A frontal Ward has
			# no contact with it and must neither pay nor erase the blow.
			var struck := await until(2*HZ,func():return watch.landed and watch.affected)
			t.check(struck and DuelWard.held(m.wizard(0)) and notes.get("pressure")==watch.target and notes.get("paid_off")==own
				and watch.struck.has(watch.target) and events.size()==1 and events[0].caster_id==cs.wizard.f.slot
				and events[0].momentum()>0.0 and events[0].velocity.y>0.0 and not notes.has("ward") and pane.strikes.size()==first,
				"floor ring hit the real defender below the live pane")
			ci.unpress(1-ci.wand_hand())
			await Kit.steps(self,3*HZ)
			t.check(events.size()==1 and pane.strikes.size()==first and not notes.has("ward"),"one floor hit and no late charge")
			await Kit.close(self,m)
			return
		var gate := {}
		if id in ["material_swap","freight_gate"]:
			if t.check(c.marks.size()==1,"one announced side aperture"):
				gate=c.marks[0].gate
				aim_at(m,c.marks[0].exit)
		var blocked := await until(2*HZ,func():return notes.has("ward"))
		t.check(blocked and DuelWard.held(m.wizard(0)),id+" actual contact on a held Ward")
		if id in ["material_swap","freight_gate"]:
			t.check(gate.get("passes",0)==1,id+" exactly one live aperture pass")
		if id=="freight_gate":
			t.check(notes.get("parcel")==credit.stock,"Ward caught the reserved real parcel")
		if id=="furniture_door":
			t.check(_point_record(notes,"lifted") and not notes.has("no_prop"),"Ward caught the paid container")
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
