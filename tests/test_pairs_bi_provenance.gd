extends "res://tests/pair_robe_kit.gd"
## Supplementary exact credit checks. The ordinary Bolt and the
## reply originate from the room's actual paid hand. An attacking
## creature shares the lane with a closer, uninvolved one.
const CoatOrigin := preload("res://scripts/duel/pairs/pair_forms.gd")


func test_remote_raise_bolt_credit() -> void:
	await _bolt_credit("remote_raise")


func test_remote_raise_ward_credit() -> void:
	await _guarded_credit("remote_raise")


func test_remote_raise_farther_attacker() -> void:
	await _crowded("remote_raise")


func test_pickpocket_bolt_credit() -> void:
	await _bolt_credit("pickpocket")


func test_pickpocket_ward_credit() -> void:
	await _guarded_credit("pickpocket")


func test_pickpocket_farther_attacker() -> void:
	await _crowded("pickpocket")


func test_wyrm_bolt_credit() -> void:
	await _bolt_credit("wyrm")


func test_wyrm_ward_credit() -> void:
	await _guarded_credit("wyrm")


func test_wyrm_farther_attacker() -> void:
	await _crowded("wyrm")


func test_size_thief_bolt_credit() -> void:
	await _bolt_credit("size_thief")


func test_size_thief_ward_credit() -> void:
	await _guarded_credit("size_thief")


func test_size_thief_farther_attacker() -> void:
	await _crowded("size_thief")


func test_gull_bolt_credit() -> void:
	await _bolt_credit("gull")


func test_gull_ward_credit() -> void:
	await _guarded_credit("gull")


func test_gull_farther_attacker() -> void:
	await _crowded("gull")


func test_stoop_bolt_credit() -> void:
	await _bolt_credit("stoop")


func test_stoop_ward_credit() -> void:
	await _guarded_credit("stoop")


func test_stoop_farther_attacker() -> void:
	await _crowded("stoop")


func _mana(c: Node, id: String, form: String) -> bool:
	return _story_receipt(c, id, form) and c.ev.spec == c.spec and c.spec.quality == RecognitionResult.Quality.CLEAN \
		and c.spec.mana_cost > 0.0 and is_equal_approx(c.ev.mana_before - c.ev.mana_after, c.spec.mana_cost) \
		and is_zero_approx(c.ev.blood_debt) and not c.ev.has_meta(&"paid_from_bowl")


func _rider(notes: Dictionary, id: String, uid: int, coat: bool, _owner_id: int) -> bool:
	if notes.get("pressure", -1) != uid or (coat and not notes.has("shed")):
		return false
	match id:
		"remote_raise":
			var part := notes.get("arrival") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"pickpocket":
			var paid := notes.get("paid_off") as Fighter
			return is_instance_valid(paid) and paid.get_instance_id()==uid
		"wyrm":
			var part := notes.get("bite") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"size_thief":
			var part := notes.get("bite") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"gull":
			# The mantle pays with the wind front. The following gull
			# can carry an object, but cannot bite this body again.
			if coat:
				return notes.get("front",-1)==uid and not notes.has("beak")
			var part := notes.get("beak") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
		"stoop":
			var part := notes.get("beak") as VoxelPart
			return is_instance_valid(part) and is_instance_valid(part.fighter) and part.fighter.get_instance_id()==uid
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
	var owner_id := d.wizard.f.get_instance_id()
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, id, "bolt")
	var c := await cast_at(d, a, BOOK[id])
	if _paid_in_room(d, c, w, id, "bolt"):
		var notes: Dictionary = c.told
		var removed := await until(4 * HZ, func(): return _sweep_loss(w, a) and _rider(notes, id, w.target, false, owner_id))
		t.check(removed and notes.has("paid_off"), "%s Bolt trial %d must remove its own cells and affect the walking target, lost %d, %s" % [id, w.trial, w.lost, notes.keys()])
	await shut(d)


func _crowded(id: String) -> void:
	var d := await room("alchemy_toad")
	var owner_id := d.wizard.f.get_instance_id()
	var near_: Creature = d.active[0]
	var f := d.wizard.f
	var w := _watch_sweep(pairs_in(d), d.caster, near_, id, "imbue")
	var c := await coat_in_room(d, near_, BOOK[id])
	if not _paid_in_room(d, c, w, id, "imbue") or not t.check(c.lasting and c.coat > 0.0 and not w.affected and w.struck.is_empty(), id + " ready for a blow"):
		await shut(d)
		return
	var axis := near_.brain.gaze_axis().slide(UP).normalized()
	var approach := near_.pos().slide(UP) + axis * 1.09
	if id in ["wyrm","size_thief"]:
		# Keep the occupied shoulder clear on the approach, before
		# the farther attacker spawns and deals the actual blow.
		var start := foot_of(f)
		var steps := maxi(1,ceili(start.distance_to(approach)/0.72))
		for i: int in steps:
			f.teleport(start.lerp(approach,float(i+1)/steps),true)
			await Kit.steps(self,2)
		if not t.check(is_instance_valid(c) and c.coat>0.0 and c.pets.size()==1 and c.pets[0].waiting and not c.told.has("blocked"), "the shoulder rider is ready"):
			await shut(d)
			return
	else:
		f.teleport(approach,true)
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
			if id=="gull":
				var hit: Array = c._last_surface.get(body.get_instance_id(),[])
				t.check(hit.size()>=2 and is_instance_valid(hit[0]) and hit[0].fighter==enemy and hit[1].is_finite(),"wind touches the sender's actual limb")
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
	var removed := await until(4 * HZ, func(): return _sweep_loss(far_w, enemy) and _rider(notes, id, far_w.target, true, owner_id))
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
		t.check(DuelWard.held(m.wizard(0)), id + " defender has a live frontal Ward")
		if id=="remote_raise" and t.check(c.marks.size()==1,"one announced exit"):
			aim_at(m,c.marks[0].exit)
		t.check(await until(2 * HZ, func(): return notes.has("ward")), id + " actual frontal Ward contact")
		ci.unpress(1 - ci.wand_hand())
		await Kit.steps(self, 3 * HZ)
		t.check(not notes.has("paid_off") and not notes.has("pressure") and not notes.has("returned")
				and not notes.has("puppet") and not notes.has("risen") and not notes.has("overgrown") and not notes.has("planted")
				and not watch.struck.has(watch.target) and not watch.landed and not watch.affected and events.is_empty(),
				id + " no strike after lowering the Ward, seen " + str(notes.keys()))
	else:
		ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
