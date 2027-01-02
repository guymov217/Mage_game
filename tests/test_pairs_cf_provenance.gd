extends "res://tests/mirror_draw_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_crooked_tell_bolt_credit() -> void:
	await _bolt_credit("crooked_tell")


func test_crooked_tell_ward_credit() -> void:
	await _guarded_credit("crooked_tell")


func test_crooked_tell_farther_attacker() -> void:
	await _crowded("crooked_tell")


func test_painted_draw_bolt_credit() -> void:
	await _bolt_credit("painted_draw")


func test_painted_draw_ward_credit() -> void:
	await _guarded_credit("painted_draw")


func test_painted_draw_farther_attacker() -> void:
	await _crowded("painted_draw")


func test_borrowed_coat_bolt_credit() -> void:
	await _bolt_credit("borrowed_coat")


func test_borrowed_coat_ward_credit() -> void:
	await _guarded_credit("borrowed_coat")


func test_borrowed_coat_farther_attacker() -> void:
	await _crowded("borrowed_coat")


func test_still_life_bolt_credit() -> void:
	await _bolt_credit("still_life")


func test_still_life_ward_credit() -> void:
	await _guarded_credit("still_life")


func test_still_life_farther_attacker() -> void:
	await _crowded("still_life")


func test_paper_kite_bolt_credit() -> void:
	await _bolt_credit("paper_kite")


func test_paper_kite_ward_credit() -> void:
	await _guarded_credit("paper_kite")


func test_paper_kite_farther_attacker() -> void:
	await _crowded("paper_kite")


func test_lane_spinner_bolt_credit() -> void:
	await _bolt_credit("lane_spinner")


func test_lane_spinner_ward_credit() -> void:
	await _guarded_credit("lane_spinner")


func test_lane_spinner_farther_attacker() -> void:
	await _crowded("lane_spinner")


func _limb(notes: Dictionary, tag: String, uid: int) -> bool:
	var p := notes.get(tag) as VoxelPart
	return is_instance_valid(p) and is_instance_valid(p.fighter) and p.fighter.get_instance_id()==uid


func _returned(notes: Dictionary, _credit: Dictionary, uid: int) -> bool:
	return notes.has("shed") and notes.get("returned",-1)==uid


func _point_record(notes: Dictionary, tag: String) -> bool:
	var p: Vector3 = notes.get(tag,Vector3.INF)
	return p.is_finite()


func _supply(yard: Node3D, from: Vector3, goal: Vector3, ward := false) -> int:
	# One real, reachable piece beside the line of fire. Keep its identity
	# through Stock.take, which retires the original collision body.
	var axis := (goal-from).slide(UP).normalized()
	var site := from.slide(UP)+axis*0.64+axis.cross(UP)*1.12
	if ward:
		# Leave just one reachable, real piece next to the attacking hand.
		const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
		for i in 120:
			var item := Stock.nearest(yard as Courtyard,from,false)
			if item.is_empty() or float(item.d)>2.6:
				break
			if not Stock.take(item):
				break
		site = from.slide(UP)+axis*0.85-axis.cross(UP)*0.64
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,0.62,0.46)
	var piece := Breakable.make(yard,"ac_low_wall","wood",site,0.0,shape,UP*0.36,[],{},false,0.31)
	piece.has_chunk_model = false
	t.check(not piece.broken and piece.collision_layer!=0 and piece.is_inside_tree(),"live wood before payment")
	return piece.get_instance_id()


const CARRIED := ["borrowed_coat"]
const LOTS := ["crooked_tell","painted_draw"]


func _observe_prop(d: CreatureDirector,credit: Dictionary) -> void:
	if credit.id!="still_life":
		return
	pairs_in(d).said.connect(func(c: Node,event: String) -> void:
		if event=="hidden" and c.source==d.wizard.f and c.spec.subject=="illusion" and c.spec.payload=="animation":
			credit.reserved=c.chair.body.get_instance_id()
			credit.live=c._real())


func _held_stock(c: Node,id: String,stock: int) -> bool:
	if id not in CARRIED:
		return true
	if id=="borrowed_coat" and c.spec.form=="imbue":
		t.eq(c.told.get("dressed"),"coat","the paid coat first dressed the wood")
	return t.check(stock>0 and c.prop.get("id",-1)==stock and c.told.has("lifted") and not c.told.has("no_prop"),id+" took the original wood")


func _mana(c: Node,id: String,form: String) -> bool:
	if not is_instance_valid(c) or c.ev.stroke==null or c.ev.spec!=c.spec or c.ev.result.echo or c.ev.has_meta(&"paid_from_bowl"):
		return false
	if c.ev.get_meta(&"unique_pair",-1)!=c.cast_id or c.spec.quality!=RecognitionResult.Quality.CLEAN:
		return false
	if id=="crooked_tell" and c.settled=="blood+illusion":
		return c.spec.subject=="chaos" and c.spec.payload=="illusion" and c.spec.form==form and c.home.room.spent(c.ev) and c.ev.blood_debt>0.0 and c.ev.wound_bleed>0.0 and is_zero_approx(c.spec.mana_cost) and is_equal_approx(c.ev.mana_after,c.ev.mana_before)
	return _story_receipt(c,id,form) and c.spec.mana_cost>0.0 and is_equal_approx(c.ev.mana_before-c.ev.mana_after,c.spec.mana_cost) and is_zero_approx(c.ev.blood_debt)


func _remember_card(c: Node,credit: Dictionary) -> void:
	if credit.id not in LOTS:
		return
	var key := "chaos+illusion" if credit.id=="crooked_tell" else "illusion+chaos"
	paid_mirror(c,key)
	var face: Dictionary = c.ticket.tickets[0]
	credit.card = face.id
	credit.native = face.order
	t.check(c.actor.ev==c.ev and c.actor.spec.form==c.spec.form and face.order==c.settled and face.id==c.card_id and c.spec.get_meta(MirrorPool.TICKET)==c.ticket,"one ticket, same paid event and exact native form")


func _no_body_rider(notes: Dictionary) -> bool:
	for tag: String in ["true_color","reveal","hidden","ambush","swept","driven","wrapped","hit"]:
		if notes.has(tag):
			return false
	return true


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if not notes.has("paid_off") or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	match credit.id:
		"crooked_tell","painted_draw":
			if notes.get("true_color")!=credit.card or notes.get("rolled")!=credit.native or notes.get("orders")!=[credit.native] or not notes.has("reveal"):
				return false
			if credit.id=="crooked_tell":
				return notes.has("mask") and notes.mask!=credit.card and is_equal_approx(float(notes.confidence),1.0)
			var inks: Array = notes.get("palette",[])
			return inks.size()==4 and inks[0]==credit.card and notes.mask in inks and _point_record(notes,"audible_lane")
		"borrowed_coat":
			return credit.stock>0 and notes.has("lifted") and notes.get("dressed")=="charge" and _point_record(notes,"popped") and (not coat or notes.has("burst_coat"))
		"still_life":
			return credit.stock>0 and credit.get("reserved",-1)==credit.stock and credit.get("live",false) and not str(notes.get("hit","")).is_empty() and _point_record(notes,"hidden") and not notes.has("no_prop")
		"paper_kite":
			if not _point_record(notes,"driven"):
				return false
			if coat:
				return notes.get("lifted")=="cloak"
			# A bare lane permits wind pressure but cannot invent a sheet.
			return (_point_record(notes,"bare") and not notes.has("lifted") and not notes.has("wrapped")) or notes.get("lifted") in ["rag","hanging","page"]
		"lane_spinner":
			var side: Vector3 = notes.get("sideways",Vector3.ZERO)
			return (notes.has("own") or notes.has("kicked")) and notes.get("swept")==uid and side.is_finite() and not side.is_zero_approx() and is_zero_approx(side.y)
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
	var credit := {"id":id,"owner":d.wizard.f.get_instance_id(),"stock":0}
	_observe_prop(d,credit)
	var a: Creature = d.active[0]
	if id in CARRIED:
		credit.stock = _supply(d.yard,d.player(),a.pos())
		await Kit.steps(self,2)
	elif id=="still_life":
		credit.stock = _supply(d.yard,a.pos(),d.player())
		await Kit.steps(self,2)
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt") and _held_stock(c,id,credit.stock):
		_remember_card(c, credit)
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, instance_from_id(int(w.target)) as Creature) and _rider(notes, credit, w.target, false))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id,"owner":d.wizard.f.get_instance_id(),"stock":0}
	_observe_prop(d,credit)
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	if id in CARRIED:
		credit.stock = _supply(d.yard,d.player(),near_.pos())
		await Kit.steps(self,2)
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id], true)
	if not _paid_in_room(d, c, w, id, "imbue") or not _held_stock(c,id,credit.stock):
		await shut(d)
		return
	# Borrowed Coat reserves its prop without a lasting field.
	_remember_card(c, credit)
	var ready: bool = c.lasting
	if id=="borrowed_coat":
		ready = not c.lasting and c.is_inside_tree() and not c.retired and c.prop.id==credit.stock and c.prop.kg>0.0
	if not t.check(ready and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	if id=="still_life":
		# Still Life reserves real furniture beside the attacker on impact.
		credit.stock = _supply(d.yard,d.player(),d.player()+axis)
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
	var m := await duel({"seed":mirror_seed("chaos+illusion" if id=="crooked_tell" else "illusion+chaos","arcane")} if id in LOTS else {})
	await lane(m, 5.86, 5.93 if id in CARRIED else 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var paid_order: String = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == paid_order:
			events.append(h))
	var stock := 0
	if id in CARRIED:
		stock = _supply(m.court,m.wizard(1).f.torso.global_position,own.torso.global_position,true)
		await Kit.steps(self,2)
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
			id + " exact opposing hand and a single paid Bolt") and _paid_sweep(watch, cs, c, id) and _held_stock(c,id,stock):
		var notes: Dictionary = c.told
		if id in LOTS:
			paid_mirror(c,paid_order)
			t.eq(c.card_id,"arcane","seeded frontal native")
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
