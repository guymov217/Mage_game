extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_springstep_bolt_credit() -> void:
	await _bolt_credit("springstep")


func test_springstep_ward_credit() -> void:
	await _guarded_credit("springstep")


func test_springstep_farther_attacker() -> void:
	await _crowded("springstep", "returned")


func test_hare_snare_bolt_credit() -> void:
	await _bolt_credit("hare_snare")


func test_hare_snare_ward_credit() -> void:
	await _guarded_credit("hare_snare")


func test_hare_snare_farther_attacker() -> void:
	await _crowded("hare_snare", "returned")


func test_heartwood_bolt_credit() -> void:
	await _bolt_credit("heartwood")


func test_heartwood_ward_credit() -> void:
	await _guarded_credit("heartwood")


func test_heartwood_farther_attacker() -> void:
	await _crowded("heartwood", "returned")


func test_giant_prop_bolt_credit() -> void:
	await _bolt_credit("giant_prop")


func test_giant_prop_ward_credit() -> void:
	await _guarded_credit("giant_prop")


func test_giant_prop_farther_attacker() -> void:
	await _crowded("giant_prop", "returned")


func test_marching_prop_bolt_credit() -> void:
	await _bolt_credit("marching_prop")


func test_marching_prop_ward_credit() -> void:
	await _guarded_credit("marching_prop")


func test_marching_prop_farther_attacker() -> void:
	await _crowded("marching_prop", "returned")


func test_blind_moon_bolt_credit() -> void:
	await _bolt_credit("blind_moon")


func test_blind_moon_ward_credit() -> void:
	await _guarded_credit("blind_moon")


func test_blind_moon_farther_attacker() -> void:
	await _crowded("blind_moon", "returned")


func _paid_in_room(d: CreatureDirector, c: Node, w: Dictionary, id: String, form: String) -> bool:
	var label := id + " " + form
	if not t.check(not w.is_empty(), label + " must be a DIRECT_SWEEP order") or not _paid_sweep(w, d.caster, c, label):
		return false
	if not t.check(c.ev.stroke != null and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
			and c.spec.payload == GlyphBank.school_of(BOOK[id][1]) and c.spec.form == form
			and c.home.room.spent(c.ev) and c.trial_id == w.trial and int(w.trial) > 0
			and d.projectiles.event_for(c.trial_id) == c.ev, label + " recognised and credited to this hand"):
		return false
	if id in ["giant_prop", "marching_prop"] and not t.check(c.told.has("lifted"),id + " took a real prop"):
		return false
	return t.check(_story_receipt(c, id, form), label + " exact payment")


func _bolt_credit(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	await _supply_bench(id,d.yard,d.wizard.f,a.pos())
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await _await_sweep_loss(w, 2 * HZ)
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String, signature: String) -> void:
	var d := await room("alchemy_toad")
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	await _supply_bench(id,d.yard,f,near_.pos())
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0, id + " ready for a blow"):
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
	var coat_id := f.get_instance_id()
	d.yard.hits.landed.connect(func(h: HitEvent, body: Fighter, _part: VoxelPart, _result: Dictionary) -> void:
		if body.get_instance_id() == coat_id and h.school == "earth":
			direct.append(CoatOrigin.coat_hit(h, h.point)))
	f.untouchable = false
	d.strike(enemy, "earth", 0.4)
	d.yard.hits.drain()
	t.check(direct.size() == 1 and CoatOrigin.coat_from(enemy, direct[0]) and not CoatOrigin.coat_from(near_, direct[0])
			and w.struck.is_empty() and victims.is_empty(), id + " one real attacker before any reply")
	var removed := await _await_sweep_loss(far_w, HZ)
	t.check(removed and notes.get(signature, -1) == far_w.target and notes.get("pressure", -1) == far_w.target, "%s needs its own reply to the attacker, trial %d, cells %d, marks %s" % [id, w.trial, far_w.lost, notes.keys()])
	await Kit.steps(self, 12)
	t.check(victims == [far_w.target] and not w.affected and not w.struck.has(w.target), id + " no attack on the nearer toad")
	await shut(d)


func _guarded_credit(id: String) -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	var cs: Caster = m.casters[1]
	var own := m.wizard(0).f
	await _supply_bench(id,m.court,m.wizard(1).f,own.torso.global_position)
	var events := []
	var own_id := own.get_instance_id()
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if f.get_instance_id() == own_id and h.get_meta(&"pair", "") == GlyphBank.school_of(BOOK[id][0]) + "+" + GlyphBank.school_of(BOOK[id][1]):
			events.append(h))
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var pane := DuelWard.of_fighter(own)
	if not t.check(pane!=null and pane.up,id+" actual Ward raised by the off hand"):
		ci.unpress(1 - ci.wand_hand())
		await Kit.close(self,m)
		return
	var hp := pane.hp
	var charges := pane.strikes.size()
	var before := cs.events.size()
	var c := await rival_casts(m, BOOK[id])
	var paid := cs.events.slice(before).filter(func(e: CastEvent): return e.blood_debt > 0.0 or e.mana_before > e.mana_after)
	if t.check(_story_receipt(c, id, "bolt") and paid.size() == 1 and paid[0] == c.ev and c.source == m.wizard(1).f,
			id + " exact opposing hand and a single paid Bolt"):
		var notes: Dictionary = c.told
		if id in ["giant_prop", "marching_prop"]:
			t.check(notes.has("lifted"), id + " must spend the prop even when blocked")
		var strikes: Dictionary = c.struck
		var taps := []
		c.body_affected.connect(func(f: Fighter): taps.append(f.get_instance_id()))
		await Kit.steps(self, HZ)
		if t.check(pane.hp<hp and pane.strikes.size()==charges+1,id+" one physical Ward impact"):
			var debit: Dictionary = pane.strikes[charges]
			t.check(debit.at.is_finite() and debit.cost>0.0 and is_equal_approx(debit.hp,maxf(0.0,hp-float(debit.cost))),
				id+" exact recorded Ward cost and contact")
		t.check(notes.has("ward") and not notes.has("paid_off") and not notes.has("pressure") and not strikes.has(own.get_instance_id()) and taps.is_empty() and events.is_empty(),
			id + " cannot land across a correctly facing Ward, seen " + str(notes.keys()))
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _supply_bench(id: String, yard: Courtyard, f: Fighter, target: Vector3) -> void:
	if id not in ["giant_prop", "marching_prop"]:
		return
	const Shelf := preload("res://scripts/duel/pairs/prop_stock.gd")
	var at := f.torso.global_position
	if Shelf.nearest(yard,at,false).is_empty():
		var slab := BoxShape3D.new()
		slab.size = Vector3(0.89,0.73,0.43)
		var base := foot_of(f) + at.direction_to(target).cross(UP).normalized() * 1.87
		Breakable.make(yard,"env_bench","wood",base,0.0,slab,UP*0.37,[],{},false)
		await Kit.steps(self,3)
	t.check(not Shelf.nearest(yard,f.torso.global_position,false).is_empty(),id + " has tangible, reachable stock")
