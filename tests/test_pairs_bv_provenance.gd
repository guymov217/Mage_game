extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_prism_fire_bolt_credit() -> void:
	await _bolt_credit("prism_fire")


func test_prism_fire_ward_credit() -> void:
	await _guarded_credit("prism_fire")


func test_prism_fire_farther_attacker() -> void:
	await _crowded("prism_fire")


func test_fuel_roll_bolt_credit() -> void:
	await _bolt_credit("fuel_roll")


func test_fuel_roll_ward_credit() -> void:
	await _guarded_credit("fuel_roll")


func test_fuel_roll_farther_attacker() -> void:
	await _crowded("fuel_roll")


func test_prism_core_bolt_credit() -> void:
	await _bolt_credit("prism_core")


func test_prism_core_ward_credit() -> void:
	await _guarded_credit("prism_core")


func test_prism_core_farther_attacker() -> void:
	await _crowded("prism_core")


func test_frost_draw_bolt_credit() -> void:
	await _bolt_credit("frost_draw")


func test_frost_draw_ward_credit() -> void:
	await _guarded_credit("frost_draw")


func test_frost_draw_farther_attacker() -> void:
	await _crowded("frost_draw")


func test_tide_dice_bolt_credit() -> void:
	await _bolt_credit("tide_dice")


func test_tide_dice_ward_credit() -> void:
	await _guarded_credit("tide_dice")


func test_tide_dice_farther_attacker() -> void:
	await _crowded("tide_dice")


func test_pool_reading_bolt_credit() -> void:
	await _bolt_credit("pool_reading")


func test_pool_reading_ward_credit() -> void:
	await _guarded_credit("pool_reading")


func test_pool_reading_farther_attacker() -> void:
	await _crowded("pool_reading")


const PAID_DRAWS := {
	"prism_fire": &"ord_fire_roll",
	"fuel_roll": &"ord_fire_roll",
	"prism_core": &"ord_frozen_lots",
	"frost_draw": &"ord_frozen_lots",
	"tide_dice": &"ord_tide",
	"pool_reading": &"ord_tide",
}


func _mana(c: Node, id: String, form: String) -> bool:
	if not is_instance_valid(c) or c.ev.stroke==null or c.ev.spec!=c.spec or c.spec.form!=form \
			or c.spec.subject!=GlyphBank.school_of(BOOK[id][0]) or c.spec.payload!=GlyphBank.school_of(BOOK[id][1]) \
			or c.ev.get_meta(&"unique_pair",-1)!=c.cast_id or c.spec.quality!=RecognitionResult.Quality.CLEAN \
			or c.ev.has_meta(&"paid_from_bowl") or c.ev.result.echo or not c.home.room.spent(c.ev):
		return false
	var bill: Dictionary = c.spec.get_meta(PAID_DRAWS[id],{})
	if bill.is_empty() or bill!=c.ticket or bill.origin!=c.spec.subject+"+"+c.spec.payload \
			or bill.form!=form or bill.tickets.size()!=1 or bill.serial!=c.cast_id:
		return false
	var card: Dictionary = bill.tickets[0]
	var price: Dictionary = bill.price
	var extra := Grammar.extras(c.spec)
	var parts: Dictionary = extra.cost_parts
	if card.id=="chaos" or card.order!=String(bill.origin).replace("chaos",card.id) \
			or not is_equal_approx(price.base,parts.base) or not is_equal_approx(price.tier,parts.tier) \
			or not is_equal_approx(price.total,float(parts.base)*float(parts.tier)):
		return false
	var mana: float = c.ev.mana_before-c.ev.mana_after
	if not is_equal_approx(mana,c.spec.mana_cost):
		return false
	if card.order in ["blood+air","blood+telekinesis"]:
		var cost := 1.0
		for part: Variant in parts.values():
			cost *= float(part)
		var vein := cost*minf(1.0,float(Grammar.school("blood").base_cost)/maxf(1.0,float(price.base)))
		var debt := vein*Tuning.f("blood.debt_rate")
		return extra.get("paid_in_blood",false) and debt>0.0 and is_equal_approx(mana,cost-vein) \
			and is_equal_approx(c.ev.blood_debt,debt) and is_equal_approx(c.spec.blood_debt,debt) \
			and is_equal_approx(c.ev.wound_bleed,debt*Tuning.f("blood.debt_bleed_per_mana"))
	return mana>0.0 and is_zero_approx(c.ev.blood_debt) and is_zero_approx(c.spec.blood_debt)


# Watch before drawing. Some paid actors wait for a windup, while others
# retire immediately after a contact. Preserve their identity at creation.
func _trace_roll(home: Node, shooter: Fighter, id: String) -> Dictionary:
	var roll := {"id":id,"orders":[],"bodies":[],"native":false,"key":"","card":""}
	home.child_entered_tree.connect(func(node: Node) -> void:
		var paid := node as SweepCast
		if paid==null or paid.source!=shooter or paid.spec.subject!=GlyphBank.school_of(BOOK[id][0]) \
				or paid.spec.payload!=GlyphBank.school_of(BOOK[id][1]):
			return
		var bill: Dictionary = paid.spec.get_meta(PAID_DRAWS[id],{})
		if bill.is_empty() or bill.tickets.size()!=1:
			return
		roll.key = bill.tickets[0].order
		roll.card = bill.tickets[0].id
		if id=="hem_draw":
			# This carrier delivers the rolled material itself.
			roll.orders.append(paid.get("settled"))
			roll.native = paid.get("body_id")==roll.card and paid.ev.caster.f==shooter
			paid.body_affected.connect(func(body: Fighter) -> void: roll.bodies.append(body.get_instance_id()))
			return
		paid.child_entered_tree.connect(func(item: Node) -> void:
			var native := item as SweepCast
			if native==null:
				return
			roll.orders.append(native.spec.subject+"+"+native.spec.payload)
			roll.native = native.source==shooter and native.ev.caster==paid.ev.caster and native.ev.stroke==paid.ev.stroke \
				and native.get_meta(&"rolled_receipt","")==bill.origin and native.spec.form==paid.spec.form \
				and native.trial_id==paid.trial_id and native.cast_id==paid.cast_id \
				and native.budget>0.0 and native.budget<=paid.budget+0.001 \
				and native.budget<=float(home.room.limits().max_J)+0.001
			native.body_affected.connect(func(body: Fighter) -> void: roll.bodies.append(body.get_instance_id()))))
	return roll


func _settled(roll: Dictionary, notes: Dictionary) -> bool:
	return roll.native and roll.orders==[roll.key] and notes.get("rolled","")==roll.key


func _armed(c: Node, id: String) -> bool:
	var native: Node = c if id=="hem_draw" else c.actor
	if not is_instance_valid(native) or not "coat" in native:
		return false
	var coat: Variant = native.coat
	return float(coat.get("left",0.0))>0.0 if coat is Dictionary else float(coat)>0.0


func _rider(notes: Dictionary, roll: Dictionary, uid: int, coat: bool) -> bool:
	if not _settled(roll,notes) or not uid in roll.bodies or notes.get("pressure",-1)!=uid or not notes.has("paid_off"):
		return false
	if roll.id=="hem_draw" and notes.get("body","")!=roll.card:
		return false
	return not coat or (notes.get("returned",-1)==uid and roll.bodies==[uid])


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
	var roll := _trace_roll(pairs_in(d), d.wizard.f, id)
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, instance_from_id(int(w.target)) as Creature) and _rider(notes, roll, w.target, false))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var roll := _trace_roll(pairs_in(d), d.wizard.f, id)
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and _armed(c, id) and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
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
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, instance_from_id(int(far_w.target)) as Creature) and _rider(notes, roll, far_w.target, true))
	t.check(removed and notes.get("returned", -1) == far_w.target, "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and w.struck.size() == 1 and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _pool_front_seed() -> int:
	# A portal has a rear exit. Exercise the actual frontal Ward with
	# a dealt slug. No paid casts or partial rerolls during selection.
	const TideRoll := preload("res://scripts/duel/pairs/tide_lots.gd")
	var weights := TideRoll.choices(Pairs.table(),"bolt",true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_ in range(1,5000):
		var card: Dictionary = TideRoll.draw(weights,serial,seed_,true,"bolt").tickets[0]
		if card.id=="metal":
			return seed_
	t.check(false,"no frontal metal carrier")
	return -1


func _guarded_credit(id: String) -> void:
	var pool_front := id=="pool_reading"
	var m: DuelMatch = await duel({"seed":_pool_front_seed()}) if pool_front else await duel()
	await lane(m,5.0 if pool_front else 5.86,5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var paid_order: String = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == paid_order:
			events.append(h))
	var roll := _trace_roll(pairs_of(m), m.wizard(1).f, id)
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
		if pool_front:
			t.check(c.settled=="metal+water" and roll.key==c.settled and c.actor.thrown.size()==1,"one frontal metal carrier")
		t.check(DuelWard.held(m.wizard(0)), id + " defender has a live frontal Ward")
		t.check(await until(2 * HZ, func(): return notes.has("ward")), id + " actual frontal Ward contact")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ)
		t.check(_settled(roll, notes) and pane.strikes.size()==first+1 and float(pane.strikes[first].cost)>0.0
				and roll.bodies.is_empty(), id+" a single real Ward debit from the resolved order")
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and not notes.has("puppet") and not notes.has("risen") and not notes.has("overgrown") and not notes.has("planted")
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
