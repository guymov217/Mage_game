extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_twin_halves_bolt_credit() -> void:
	await _bolt_credit("twin_halves")


func test_twin_halves_ward_credit() -> void:
	await _guarded_credit("twin_halves")


func test_twin_halves_farther_attacker() -> void:
	await _crowded("twin_halves")


func test_lost_blade_bolt_credit() -> void:
	await _bolt_credit("lost_blade")


func test_lost_blade_ward_credit() -> void:
	await _guarded_credit("lost_blade")


func test_lost_blade_farther_attacker() -> void:
	await _crowded("lost_blade")


func test_junk_heap_bolt_credit() -> void:
	await _bolt_credit("junk_heap")


func test_junk_heap_ward_credit() -> void:
	await _guarded_credit("junk_heap")


func test_junk_heap_farther_attacker() -> void:
	await _crowded("junk_heap")


func test_steered_prop_bolt_credit() -> void:
	await _bolt_credit("steered_prop")


func test_steered_prop_ward_credit() -> void:
	await _guarded_credit("steered_prop")


func test_steered_prop_farther_attacker() -> void:
	await _crowded("steered_prop")


func test_barrel_skid_bolt_credit() -> void:
	await _bolt_credit("barrel_skid")


func test_barrel_skid_ward_credit() -> void:
	await _guarded_credit("barrel_skid")


func test_barrel_skid_farther_attacker() -> void:
	await _crowded("barrel_skid")


func test_puddle_drinker_bolt_credit() -> void:
	await _bolt_credit("puddle_drinker")


func test_puddle_drinker_ward_credit() -> void:
	await _guarded_credit("puddle_drinker")


func test_puddle_drinker_farther_attacker() -> void:
	await _crowded("puddle_drinker")


func _mana(c: Node, id: String, form: String) -> bool:
	return _story_receipt(c, id, form) and c.ev.spec == c.spec and not c.ev.result.echo and c.ev.get_meta(&"unique_pair",-1)==c.cast_id and c.spec.quality == RecognitionResult.Quality.CLEAN \
		and c.spec.mana_cost > 0.0 and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost) \
		and is_zero_approx(c.ev.blood_debt) and not c.ev.has_meta(&"paid_from_bowl")


func _limb(notes: Dictionary, tag: String, uid: int) -> bool:
	var p := notes.get(tag) as VoxelPart
	return is_instance_valid(p) and is_instance_valid(p.fighter) and p.fighter.get_instance_id()==uid


func _returned(notes: Dictionary, credit: Dictionary, uid: int) -> bool:
	match credit.id:
		"twin_halves":
			return notes.has("burst_coat") and notes.has("caught") and notes.get("pressure")==uid
		"lost_blade":
			return notes.has("burst_coat") and notes.get("pressure")==uid and notes.has("cut")
		"seed_ice":
			return _limb(notes,"shed",credit.owner) and _limb(notes,"hit",uid)
	return notes.get("returned",-1)==uid and notes.has("shed")


func _rider(notes: Dictionary, credit: Dictionary, uid: int, coat: bool) -> bool:
	if not notes.has("paid_off") or notes.get("pressure")!=uid or (coat and not _returned(notes,credit,uid)):
		return false
	return _native(notes,credit,uid)


const CARRIED := ["lost_blade","barrel_skid","puddle_drinker"]
const WALKERS := ["junk_heap","steered_prop"]
const STOCK := ["lost_blade","barrel_skid","puddle_drinker","junk_heap","steered_prop"]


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


func _held_stock(c: Node,id: String,stock: int) -> bool:
	if id in CARRIED:
		return t.check(stock>0 and c.prop.get("id",-1)==stock and c.told.has("lifted") and not c.told.has("no_prop"),
				id+" took the same physical wood")
	if id in WALKERS and c.spec.form=="bolt":
		return t.check(stock>0 and c.told.get("woke",-1)==stock and c.told.get("weight",0.0)>0.0
				and c.told.get("slots",0)==1 and not c.told.has("empty_palm"),id+" woke the supplied prop")
	return true


func _native(notes: Dictionary, credit: Dictionary, uid: int) -> bool:
	match credit.id:
		"twin_halves":
			return notes.get("pressure")==uid
		"lost_blade":
			return notes.has("cut") and notes.has("lifted") and notes.get("charges",0)==1
		"junk_heap","steered_prop":
			return credit.stock>0 and notes.get("woke")==credit.stock and notes.get("ram")==credit.stock \
					and notes.get("weight",0.0)>0.0 and not notes.has("empty_palm")
		"barrel_skid","puddle_drinker":
			return notes.has("lifted") and notes.get("drive",0.0)>0.0 and _limb(notes,"soaked",uid)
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
	var a: Creature = d.active[0]
	if id in STOCK:
		credit.stock = _supply(d.yard,d.player(),a.pos())
		await Kit.steps(self,2)
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt") and _held_stock(c,id,credit.stock):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, instance_from_id(int(w.target)) as Creature) and _rider(notes, credit, w.target, false))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var credit := {"id":id,"owner":d.wizard.f.get_instance_id(),"stock":0}
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	if id in CARRIED:
		credit.stock = _supply(d.yard,d.player(),near_.pos())
		await Kit.steps(self,2)
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not _held_stock(c,id,credit.stock):
		await shut(d)
		return
	# Lost Blade reserves its actual weapon. It is not a persistent world zone.
	var ready: bool = c.lasting
	if id=="lost_blade":
		ready = not c.lasting and c.is_inside_tree() and not c.retired and c.prop.id==credit.stock and c.prop.kg>0.0
	if not t.check(ready and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	f.teleport(near_.pos().slide(UP) + axis * 1.09, true)
	if id in WALKERS:
		# These mantles collect a real loose prop only after the blow.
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
	var m := await duel()
	await lane(m, 5.86, 5.93 if id in STOCK else 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	var events := []
	var paid_order: String = GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1])
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f == own and h.get_meta(&"pair", "") == paid_order:
			events.append(h))
	var stock := 0
	if id in STOCK:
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
		t.check(DuelWard.held(m.wizard(0)), id + " defender has a live frontal Ward")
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
